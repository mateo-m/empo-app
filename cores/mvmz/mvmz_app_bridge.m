// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

// The launcher interface for the RPG Maker MV and MZ core. The core,
// mvmz_core.h from mvmz-apple-mobile, runs the game in a web view. This
// file puts the web view in its own window and in the launcher's
// region, and answers the launcher calls with the core's calls. On
// macOS it puts the web view in a view that the launcher puts in its
// own window.
//
// Every function here runs on the main thread. The launcher calls them
// from the main actor, and the core calls back on the main thread.

#import <TargetConditionals.h>
#if TARGET_OS_OSX
#import <AppKit/AppKit.h>
typedef NSView PlatformView;
typedef NSImage PlatformImage;
typedef NSEdgeInsets PlatformInsets;
#else
#import <UIKit/UIKit.h>
typedef UIView PlatformView;
typedef UIImage PlatformImage;
typedef UIEdgeInsets PlatformInsets;
#endif
#import <WebKit/WebKit.h>

#include <fcntl.h>
#include <os/lock.h>
#include <unistd.h>

#include "GameCore.h"
#include "mvmz_core.h"

typedef struct {
    void *fn;
    void *userdata;
} Callback;

static Callback gFrameRendered;
static Callback gEngineTerminated;
static Callback gErrorMessage;
static Callback gGameRectChanged;
static Callback gInfoMessage;
static Callback gPaused;
static Callback gResumed;
static Callback gSaveEvent;

static NSString *gGamePath;
static int gLog = -1;
#if TARGET_OS_OSX
static NSView *gHostView;
#else
static UIWindow *gWindow;
#endif
static WKWebView *gWebView;

static BOOL gGameReady;
static BOOL gTerminated;
static BOOL gExitedCleanly;
static BOOL gPausedFlag;
static BOOL gCheatsEnabled;
static int gFastForward = 1;
static GameCoreVerticalAlignment gVerticalAlignment = GAMECORE_VALIGN_TOP_CENTER;
static PlatformInsets gSafeArea;
static BOOL gHasHostRegion;
static BOOL gHostRegionPortrait;
static CGRect gHostRegion;
static CGSize gGameSize;

static os_unfair_lock gSnapshotLock = OS_UNFAIR_LOCK_INIT;
static NSData *gSnapshotRGBA;
static int gSnapshotW;
static int gSnapshotH;

static void logLine(NSString *line) {
    // Not the system log: NSLog, and os_log under Xcode, also write to stderr.
    // Under LiveContainer, stderr can be a pipe or a terminal that nothing
    // reads, and a write then stops the main thread until iOS ends the app
    // (EMPO-APP-78). The app writes to the same file at the same time, so
    // each write must append.
    if (gLog < 0) {
        return;
    }
    NSData *data = [[line stringByAppendingString:@"\n"] dataUsingEncoding:NSUTF8StringEncoding];
    write(gLog, data.bytes, data.length);
}

// The host view is the size of the launcher's window once
// GameViewEmbedder moves it there, so this places in points.
//
// The game scales its canvas to the page and centres it, so the web
// view gets the picture rect itself and the page has no margin.
static void placeWebView(void) {
    PlatformView *host = gWebView.superview;
    const CGRect bounds = host.bounds;
    if (!host || CGRectIsEmpty(bounds)) {
        return;
    }
    const BOOL portrait = bounds.size.height > bounds.size.width;
    const BOOL hostRegionApplies = gHasHostRegion && gHostRegionPortrait == portrait;

    CGRect box;
    if (hostRegionApplies) {
        box = CGRectMake(gHostRegion.origin.x * bounds.size.width, gHostRegion.origin.y * bounds.size.height,
                         gHostRegion.size.width * bounds.size.width,
                         gHostRegion.size.height * bounds.size.height);
    } else {
        // Landscape keeps the full height.
        PlatformInsets insets = gSafeArea;
        if (!portrait) {
            insets.top = 0;
            insets.bottom = 0;
        }
        box = CGRectMake(bounds.origin.x + insets.left, bounds.origin.y + insets.top,
                         bounds.size.width - insets.left - insets.right,
                         bounds.size.height - insets.top - insets.bottom);
    }
    box = CGRectIntersection(box, bounds);
    if (CGRectIsEmpty(box)) {
        return;
    }

    CGRect picture = box;
    // ponytail: always fits. A stretched picture also needs MV and MZ
    // to map touches through the stretch.
    if (gGameSize.width > 0 && gGameSize.height > 0) {
        const CGFloat scale = MIN(box.size.width / gGameSize.width, box.size.height / gGameSize.height);
        picture.size = CGSizeMake(gGameSize.width * scale, gGameSize.height * scale);
        picture.origin.x = CGRectGetMidX(box) - picture.size.width / 2;
        picture.origin.y = CGRectGetMidY(box) - picture.size.height / 2;
    }
    if (!hostRegionApplies && portrait) {
        const CGFloat top = box.origin.y;
        const CGFloat centre = picture.origin.y;
        switch (gVerticalAlignment) {
        case GAMECORE_VALIGN_TOP:
            picture.origin.y = top;
            break;
        case GAMECORE_VALIGN_CENTER:
            break;
        default:
            picture.origin.y = (top + centre) / 2;
            break;
        }
    }

    if (CGRectEqualToRect(gWebView.frame, picture)) {
        return;
    }
    gWebView.frame = picture;
    if (gGameRectChanged.fn) {
        ((gamecore_GameRectChangedCallback)gGameRectChanged.fn)(picture.origin.x, picture.origin.y,
                                                                picture.size.width, picture.size.height,
                                                                gGameRectChanged.userdata);
    }
}

#if TARGET_OS_OSX
__attribute__((visibility("hidden")))
@interface MvmzHostView : NSView
@end

// Flipped, so that the picture rect has the top-left origin of the
// other platforms.
@implementation MvmzHostView
- (BOOL)isFlipped {
    return YES;
}
- (void)resizeSubviewsWithOldSize:(NSSize)oldSize {
    placeWebView();
}
@end
#else
__attribute__((visibility("hidden")))
@interface MvmzHostView : UIView
@end

@implementation MvmzHostView
- (void)layoutSubviews {
    [super layoutSubviews];
    placeWebView();
}
@end

__attribute__((visibility("hidden")))
@interface MvmzViewController : UIViewController
@end

@implementation MvmzViewController
- (void)loadView {
    self.view = [[MvmzHostView alloc] init];
    self.view.backgroundColor = UIColor.blackColor;
}
@end
#endif

static void fire(Callback cb) {
    if (cb.fn) {
        ((void (*)(void *))cb.fn)(cb.userdata);
    }
}

static void terminate(BOOL clean) {
    if (gTerminated) {
        return;
    }
    gTerminated = YES;
    gExitedCleanly = clean;
    fire(gEngineTerminated);
}

static void storeSnapshotAndReportPause(PlatformImage *image, NSError *error) {
#if TARGET_OS_OSX
    CGImageRef cg = [image CGImageForProposedRect:NULL context:nil hints:nil];
#else
    CGImageRef cg = image.CGImage;
#endif
    if (!cg) {
        logLine([NSString stringWithFormat:@"paused with no picture: %@", error.localizedDescription]);
    } else {
        const size_t w = CGImageGetWidth(cg);
        const size_t h = CGImageGetHeight(cg);
        NSMutableData *rgba = [NSMutableData dataWithLength:w * h * 4];
        CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
        CGContextRef ctx = CGBitmapContextCreate(rgba.mutableBytes, w, h, 8, w * 4, space,
                                                 (CGBitmapInfo)kCGImageAlphaPremultipliedLast);
        CGContextDrawImage(ctx, CGRectMake(0, 0, w, h), cg);
        CGContextRelease(ctx);
        CGColorSpaceRelease(space);
        os_unfair_lock_lock(&gSnapshotLock);
        gSnapshotRGBA = rgba;
        gSnapshotW = (int)w;
        gSnapshotH = (int)h;
        os_unfair_lock_unlock(&gSnapshotLock);
    }
    fire(gPaused);
}

static void frameRendered(void *userdata) {
    if (!gGameReady) {
        gGameReady = YES;
        logLine(@"first frame");
    }
    fire(gFrameRendered);
}

static void gameSizeChanged(int width, int height, void *userdata) {
    gGameSize = CGSizeMake(width, height);
    placeWebView();
}

static void gameExited(int clean, void *userdata) {
    terminate(clean);
}

static void gameError(const char *message, void *userdata) {
    if (gErrorMessage.fn) {
        ((gamecore_ErrorMessageCallback)gErrorMessage.fn)(message, gErrorMessage.userdata);
    }
}

static void gameAlert(const char *message, void *userdata) {
    if (gInfoMessage.fn) {
        ((gamecore_InfoMessageCallback)gInfoMessage.fn)(message, gInfoMessage.userdata);
    }
}

static void gameRestarted(int atResumePoint, const char *stop, void *userdata) {
    if (gSaveEvent.fn) {
        ((gamecore_SaveEventCallback)gSaveEvent.fn)(atResumePoint ? GAMECORE_SAVE_RESUMED_AFTER_STOP
                                                                  : GAMECORE_SAVE_TITLE_AFTER_STOP,
                                                    stop, gSaveEvent.userdata);
    }
}

static void coreLog(const char *line, void *userdata) {
    logLine(@(line));
}

static void takeSnapshot(void *userdata) {
    [gWebView takeSnapshotWithConfiguration:nil
                          completionHandler:^(PlatformImage *image, NSError *error) {
                              storeSnapshotAndReportPause(image, error);
                          }];
}

// Makes the window, starts the game in the core's web view, then
// returns. The launcher keeps the main thread in its run loop, and
// WebKit needs it there. On macOS the launcher puts the view of
// gamecore_getGameWindow in its window.
int gamecore_run_app(int argc, char **argv) {
    NSString *root = gGamePath;
    if (root.length == 0) {
        logLine(@"no game path");
        return -1;
    }

    gamecore_killSession();

#if TARGET_OS_OSX
    gHostView = [[MvmzHostView alloc] init];
    gHostView.wantsLayer = YES;
    gHostView.layer.backgroundColor = NSColor.blackColor.CGColor;
#else
    UIWindowScene *scene = nil;
    for (UIScene *candidate in UIApplication.sharedApplication.connectedScenes) {
        if ([candidate isKindOfClass:UIWindowScene.class]) {
            scene = (UIWindowScene *)candidate;
            break;
        }
    }
    gWindow = [[UIWindow alloc] initWithWindowScene:scene];
    gWindow.rootViewController = [[MvmzViewController alloc] init];
#endif

    mvmz_set_frame_callback(frameRendered, NULL);
    mvmz_set_size_callback(gameSizeChanged, NULL);
    mvmz_set_exit_callback(gameExited, NULL);
    mvmz_set_error_callback(gameError, NULL);
    mvmz_set_alert_callback(gameAlert, NULL);
    mvmz_set_restart_callback(gameRestarted, NULL);
    mvmz_set_log_callback(coreLog, NULL);
    // The launcher passes Games/<name>/Game, and <name> is the game's identity.
    NSString *gameId = root.stringByDeletingLastPathComponent.lastPathComponent;
    gWebView = (__bridge WKWebView *)mvmz_start(root.UTF8String, gameId.UTF8String);
#if DEBUG
    gWebView.inspectable = YES;
#endif
#if TARGET_OS_OSX
    gWebView.frame = gHostView.bounds;
    [gHostView addSubview:gWebView];
#else
    gWebView.frame = gWindow.rootViewController.view.bounds;
    [gWindow.rootViewController.view addSubview:gWebView];
    // WebKit suspends the page of a web view that is in no visible
    // window. The app window stays above this one until the first frame.
    gWindow.hidden = NO;
#endif
    return 0;
}

void gamecore_killSession(void) {
    mvmz_stop();
    gWebView = nil;
#if TARGET_OS_OSX
    [gHostView removeFromSuperview];
    gHostView = nil;
#else
    gWindow.hidden = YES;
    gWindow = nil;
#endif
    gamecore_resetSessionState();
}

void gamecore_setGamePath(const char *path) {
    gGamePath = path ? @(path) : nil;
}

void gamecore_injectKeyEvent(int scancode, int pressed) {
    mvmz_inject_key(scancode, pressed);
}

void *gamecore_getGameWindow(void) {
#if TARGET_OS_OSX
    return (__bridge void *)gHostView;
#else
    return (__bridge void *)gWindow;
#endif
}

void gamecore_setFrameRenderedCallback(gamecore_FrameRenderedCallback cb, void *userdata) {
    gFrameRendered = (Callback){(void *)cb, userdata};
}

void gamecore_setEngineTerminatedCallback(gamecore_EngineTerminatedCallback cb, void *userdata) {
    gEngineTerminated = (Callback){(void *)cb, userdata};
}

void gamecore_setGameRectChangedCallback(gamecore_GameRectChangedCallback cb, void *userdata) {
    gGameRectChanged = (Callback){(void *)cb, userdata};
}

void gamecore_setErrorMessageCallback(gamecore_ErrorMessageCallback cb, void *userdata) {
    gErrorMessage = (Callback){(void *)cb, userdata};
}

void gamecore_setInfoMessageCallback(gamecore_InfoMessageCallback cb, void *userdata) {
    gInfoMessage = (Callback){(void *)cb, userdata};
}

void gamecore_setSaveEventCallback(gamecore_SaveEventCallback cb, void *userdata) {
    gSaveEvent = (Callback){(void *)cb, userdata};
}

void gamecore_setPausedCallback(gamecore_PausedCallback cb, void *userdata) {
    gPaused = (Callback){(void *)cb, userdata};
}

void gamecore_setResumedCallback(gamecore_ResumedCallback cb, void *userdata) {
    gResumed = (Callback){(void *)cb, userdata};
}

// A web game has no text input mode to report.
void gamecore_setTextInputModeCallback(gamecore_TextInputModeCallback cb, void *userdata) {
}

int gamecore_isGameReady(void) {
    return gGameReady;
}
int gamecore_isEngineTerminated(void) {
    return gTerminated;
}
int gamecore_didEngineExitCleanly(void) {
    return gExitedCleanly;
}

// A hung game still leaves WebKit's main thread free, and the launcher
// alert for a hang says to close the app, which a web page never needs.
int gamecore_isEngineHung(void) {
    return 0;
}

void gamecore_resetSessionState(void) {
    gGameReady = NO;
    gTerminated = NO;
    gExitedCleanly = NO;
    gPausedFlag = NO;
    gHasHostRegion = NO;
    gGameSize = CGSizeZero;
    gFastForward = 1;
    gCheatsEnabled = NO;
    os_unfair_lock_lock(&gSnapshotLock);
    gSnapshotRGBA = nil;
    os_unfair_lock_unlock(&gSnapshotLock);
}

void gamecore_requestPause(void) {
    if (gPausedFlag) {
        return;
    }
    gPausedFlag = YES;
    mvmz_pause(takeSnapshot, NULL);
}

void gamecore_requestResume(void) {
    gPausedFlag = NO;
    mvmz_resume();
    os_unfair_lock_lock(&gSnapshotLock);
    gSnapshotRGBA = nil;
    os_unfair_lock_unlock(&gSnapshotLock);
    fire(gResumed);
}

// The web view plays its sound in a WebKit process, which this core
// does not control.
void gamecore_restartAudio(void) {
}

bool gamecore_getSnapshotSize(int *width, int *height) {
    os_unfair_lock_lock(&gSnapshotLock);
    const bool has = gSnapshotRGBA != nil;
    if (has && width)
        *width = gSnapshotW;
    if (has && height)
        *height = gSnapshotH;
    os_unfair_lock_unlock(&gSnapshotLock);
    return has;
}

bool gamecore_copySnapshotRGBA(unsigned char *dest, int destSize, int *width, int *height) {
    os_unfair_lock_lock(&gSnapshotLock);
    const bool fits = dest && gSnapshotRGBA && destSize >= 0 && (NSUInteger)destSize >= gSnapshotRGBA.length;
    if (fits) {
        memcpy(dest, gSnapshotRGBA.bytes, gSnapshotRGBA.length);
        if (width)
            *width = gSnapshotW;
        if (height)
            *height = gSnapshotH;
    }
    os_unfair_lock_unlock(&gSnapshotLock);
    return fits;
}

// An MV or MZ game reads no typed text through the launcher. A plugin
// that wants text puts a text field in the page, and WebKit brings up
// the keyboard for it.
int gamecore_isTextInputActive(void) {
    return 0;
}
void gamecore_pushTextInput(const char *utf8) {
}

void gamecore_signalErrorDismissed(void) {
}
void gamecore_signalInfoDismissed(void) {
}

void gamecore_setDebugLogPath(const char *path) {
    if (gLog >= 0) {
        close(gLog);
        gLog = -1;
    }
    if (!path || !path[0]) {
        return;
    }
    gLog = open(path, O_WRONLY | O_APPEND | O_CLOEXEC);
    logLine(@"log is attached");
}

void gamecore_setFastForwardMultiplier(int multiplier) {
    gFastForward = multiplier;
    mvmz_set_speed(multiplier);
}

int gamecore_getFastForwardMultiplier(void) {
    return gFastForward;
}

void gamecore_setHostViewportRegion(float x, float y, float w, float h, bool isPortrait) {
    gHostRegion = CGRectMake(x, y, w, h);
    gHostRegionPortrait = isPortrait;
    gHasHostRegion = YES;
    placeWebView();
}

void gamecore_clearHostViewportRegion(void) {
    gHasHostRegion = NO;
    placeWebView();
}

void gamecore_setSafeAreaInsets(float top, float bottom, float left, float right) {
    gSafeArea = (PlatformInsets){top, left, bottom, right};
    placeWebView();
}

void gamecore_applySessionConfig(const GameCoreSessionConfig *config) {
    if (!config) {
        return;
    }
    gVerticalAlignment = config->verticalAlignment;
    placeWebView();
}

GameCoreVerticalAlignment gamecore_getVerticalAlignment(void) {
    return gVerticalAlignment;
}

void gamecore_setCheatsEnabled(bool enabled) {
    gCheatsEnabled = enabled;
}
bool gamecore_getCheatsEnabled(void) {
    return gCheatsEnabled;
}

void gamecore_setSetting(const char *key, const char *value) {
    if (key && strcmp(key, GAMECORE_SETTING_SMOOTH_SCALING) == 0) {
        mvmz_set_smooth(value && strcmp(value, "1") == 0);
        return;
    }
    logLine([NSString stringWithFormat:@"unknown setting %s", key ?: "(null)"]);
}

// An MV or MZ game has nothing these could reach.
void gamecore_setLauncherIdentity(const char *name, const char *version) {
}
void gamecore_setCABundlePath(const char *path) {
}
void gamecore_setShowViewportBounds(bool enabled) {
}
void gamecore_setViewportBoundsColor(float r, float g, float b, float a) {
}
void gamecore_setGameControllerCaptureEnabled(bool enabled) {
}
void gamecore_setTouchMouseEnabled(bool enabled) {
}

const char *gamecore_getGameTitle(void) {
    return "";
}
const char *gamecore_getDetails(void) {
    return mvmz_details();
}
int gamecore_getTargetFPS(void) {
    return 60;
}

double gamecore_getAverageFPS(void) {
    return mvmz_fps();
}
