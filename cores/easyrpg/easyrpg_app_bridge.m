// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

// The launcher interface for the RPG Maker 2000 and 2003 core. The core,
// easyrpg_core.h from easyrpg-apple-mobile, runs the game on its own
// thread and gives each picture as pixels. This file shows the pictures
// in a layer, in its own window and in the launcher's region, and
// answers the launcher calls with the core's calls. On macOS the layer
// is in a view that the launcher puts in its own window.
//
// The launcher calls every function here from the main actor. The core
// calls back on its own threads, so each callback except the log moves
// to the main thread.

#import <TargetConditionals.h>
#if TARGET_OS_OSX
#import <AppKit/AppKit.h>
#import <Carbon/Carbon.h>
typedef NSView PlatformView;
#else
#import <UIKit/UIKit.h>
typedef UIView PlatformView;
#endif
#import <QuartzCore/QuartzCore.h>

#include <fcntl.h>
#include <os/lock.h>
#include <unistd.h>

#include "GameCore.h"
#include "easyrpg_core.h"
#include "picture_rect.h"

typedef struct {
    void *fn;
    void *userdata;
} Callback;

typedef struct {
    int width;
    int height;
    size_t bytesPerRow;
} PictureFormat;

static Callback gFrameRendered;
static Callback gEngineTerminated;
static Callback gErrorMessage;
static Callback gGameRectChanged;
static Callback gPaused;
static Callback gResumed;

static NSString *gGamePath;
static NSString *gMidiSoundFont;
static NSString *gRtpFolders;
// The core also logs from its own threads.
static os_unfair_lock gLogLock = OS_UNFAIR_LOCK_INIT;
static int gLog = -1;
#if TARGET_OS_OSX
static NSView *gHostView;
#else
static UIWindow *gWindow;
#endif
static PlatformView *gPictureView;

// A block that a callback sent to the main thread can run after its game
// stopped. It compares this number and then does nothing.
static uintptr_t gSession;

static BOOL gGameReady;
static BOOL gReportNextFrame;
static BOOL gTerminated;
static BOOL gExitedCleanly;
// The number that easyrpg_pause gave, or 0 while the game is not paused.
static int gPauseRequest;
// The Mac keyboard and the launcher's own inputs can hold the same key.
// The game sees its release when both let go.
typedef NS_OPTIONS(uint8_t, KeyHolders) { KeyHeldByLauncher = 1, KeyHeldByKeyboard = 2 };
static KeyHolders gKeyHolders[256];
static BOOL gCheatsEnabled;
static BOOL gSmooth;
// The launcher sets this only where a touch can stand in for a mouse.
static BOOL gTouchMouse = TARGET_OS_OSX;
static BOOL gMousePressed;
static int gFastForward = 1;
static PictureLayout gLayout = {.verticalAlignment = GAMECORE_VALIGN_TOP_CENTER};
static CGSize gGameSize;

// The newest picture. The game thread writes it, and the main thread
// shows it.
static os_unfair_lock gPictureLock = OS_UNFAIR_LOCK_INIT;
static NSData *gPicture;
static PictureFormat gPictureFormat;
static BOOL gShowIsQueued;

static NSData *gSnapshotRGBA;
static int gSnapshotW;
static int gSnapshotH;

static void logLine(NSString *line) {
    // Not the system log, for the reason in cores/mvmz/mvmz_app_bridge.m.
    // The app writes to the same file at the same time, so each write
    // must append.
    NSData *data = [[line stringByAppendingString:@"\n"] dataUsingEncoding:NSUTF8StringEncoding];
    os_unfair_lock_lock(&gLogLock);
    if (gLog >= 0) {
        write(gLog, data.bytes, data.length);
    }
    os_unfair_lock_unlock(&gLogLock);
}

// The host view is the size of the launcher's window once
// GameViewEmbedder moves it there, so this places in points.
static void placePicture(void) {
    PlatformView *host = gPictureView.superview;
    const CGRect bounds = host.bounds;
    if (!host || CGRectIsEmpty(bounds)) {
        return;
    }
    const CGRect picture = pictureRect(bounds, gGameSize, &gLayout);
    if (CGRectIsNull(picture) || CGRectEqualToRect(gPictureView.frame, picture)) {
        return;
    }
    gPictureView.frame = picture;
    if (gGameRectChanged.fn) {
        ((gamecore_GameRectChangedCallback)gGameRectChanged.fn)(picture.origin.x, picture.origin.y,
                                                                picture.size.width, picture.size.height,
                                                                gGameRectChanged.userdata);
    }
}

static void sendKey(int scancode, BOOL pressed, KeyHolders holder) {
    // The core keeps the keys of a pause and plays them after it.
    if (scancode <= 0 || scancode >= (int)sizeof gKeyHolders || (pressed && gPauseRequest)) {
        return;
    }
    const KeyHolders before = gKeyHolders[scancode];
    const KeyHolders after = pressed ? before | holder : before & ~holder;
    gKeyHolders[scancode] = after;
    if (!before != !after) {
        easyrpg_inject_key(scancode, pressed);
    }
}

static void sendMouse(CGPoint point, BOOL pressed) {
    // A press that the game got also needs its release, in a pause and
    // after a change of the setting too.
    const BOOL isRelease = gMousePressed && !pressed;
    const BOOL drop = !isRelease && (!gTouchMouse || gPauseRequest);
    const CGSize size = gPictureView.bounds.size;
    if (drop || size.width <= 0 || size.height <= 0) {
        return;
    }
    gMousePressed = pressed;
    easyrpg_inject_mouse((int)(point.x * gGameSize.width / size.width),
                         (int)(point.y * gGameSize.height / size.height), pressed);
}

#if TARGET_OS_OSX
__attribute__((visibility("hidden")))
@interface EasyRpgPictureView : NSView
@end

@implementation EasyRpgPictureView
- (BOOL)isFlipped {
    return YES;
}
- (void)updateTrackingAreas {
    [super updateTrackingAreas];
    if (self.trackingAreas.count == 0) {
        [self addTrackingArea:[[NSTrackingArea alloc]
                                  initWithRect:NSZeroRect
                                       options:NSTrackingMouseMoved | NSTrackingActiveInKeyWindow |
                                               NSTrackingInVisibleRect
                                         owner:self
                                      userInfo:nil]];
    }
}
- (void)mouseMoved:(NSEvent *)event {
    sendMouse([self convertPoint:event.locationInWindow fromView:nil], NO);
}
- (void)mouseDown:(NSEvent *)event {
    sendMouse([self convertPoint:event.locationInWindow fromView:nil], YES);
}
- (void)mouseDragged:(NSEvent *)event {
    sendMouse([self convertPoint:event.locationInWindow fromView:nil], YES);
}
- (void)mouseUp:(NSEvent *)event {
    sendMouse([self convertPoint:event.locationInWindow fromView:nil], NO);
}
@end

// The USB HID usage of each Mac key, which is what a GAMECORE_SCANCODE_*
// value is. A plain number is a usage that GameCore.h does not name.
static const uint8_t kUsages[128] = {
    [kVK_ANSI_A] = GAMECORE_SCANCODE_A,
    [kVK_ANSI_B] = GAMECORE_SCANCODE_B,
    [kVK_ANSI_C] = GAMECORE_SCANCODE_C,
    [kVK_ANSI_D] = GAMECORE_SCANCODE_D,
    [kVK_ANSI_E] = GAMECORE_SCANCODE_E,
    [kVK_ANSI_F] = GAMECORE_SCANCODE_F,
    [kVK_ANSI_G] = GAMECORE_SCANCODE_G,
    [kVK_ANSI_H] = GAMECORE_SCANCODE_H,
    [kVK_ANSI_I] = GAMECORE_SCANCODE_I,
    [kVK_ANSI_J] = GAMECORE_SCANCODE_J,
    [kVK_ANSI_K] = GAMECORE_SCANCODE_K,
    [kVK_ANSI_L] = GAMECORE_SCANCODE_L,
    [kVK_ANSI_M] = GAMECORE_SCANCODE_M,
    [kVK_ANSI_N] = GAMECORE_SCANCODE_N,
    [kVK_ANSI_O] = GAMECORE_SCANCODE_O,
    [kVK_ANSI_P] = GAMECORE_SCANCODE_P,
    [kVK_ANSI_Q] = GAMECORE_SCANCODE_Q,
    [kVK_ANSI_R] = GAMECORE_SCANCODE_R,
    [kVK_ANSI_S] = GAMECORE_SCANCODE_S,
    [kVK_ANSI_T] = GAMECORE_SCANCODE_T,
    [kVK_ANSI_U] = GAMECORE_SCANCODE_U,
    [kVK_ANSI_V] = GAMECORE_SCANCODE_V,
    [kVK_ANSI_W] = GAMECORE_SCANCODE_W,
    [kVK_ANSI_X] = GAMECORE_SCANCODE_X,
    [kVK_ANSI_Y] = GAMECORE_SCANCODE_Y,
    [kVK_ANSI_Z] = GAMECORE_SCANCODE_Z,
    [kVK_ANSI_1] = GAMECORE_SCANCODE_1,
    [kVK_ANSI_2] = GAMECORE_SCANCODE_2,
    [kVK_ANSI_3] = GAMECORE_SCANCODE_3,
    [kVK_ANSI_4] = GAMECORE_SCANCODE_4,
    [kVK_ANSI_5] = GAMECORE_SCANCODE_5,
    [kVK_ANSI_6] = GAMECORE_SCANCODE_6,
    [kVK_ANSI_7] = GAMECORE_SCANCODE_7,
    [kVK_ANSI_8] = GAMECORE_SCANCODE_8,
    [kVK_ANSI_9] = GAMECORE_SCANCODE_9,
    [kVK_ANSI_0] = GAMECORE_SCANCODE_0,
    [kVK_Return] = GAMECORE_SCANCODE_RETURN,
    [kVK_Escape] = GAMECORE_SCANCODE_ESCAPE,
    [kVK_Delete] = GAMECORE_SCANCODE_BACKSPACE,
    [kVK_Tab] = GAMECORE_SCANCODE_TAB,
    [kVK_Space] = GAMECORE_SCANCODE_SPACE,
    [kVK_ANSI_LeftBracket] = GAMECORE_SCANCODE_LEFTBRACKET,
    [kVK_ANSI_RightBracket] = GAMECORE_SCANCODE_RIGHTBRACKET,
    [kVK_ANSI_Backslash] = GAMECORE_SCANCODE_BACKSLASH,
    [kVK_ANSI_Semicolon] = GAMECORE_SCANCODE_SEMICOLON,
    [kVK_ANSI_Quote] = GAMECORE_SCANCODE_APOSTROPHE,
    [kVK_ANSI_Comma] = GAMECORE_SCANCODE_COMMA,
    [kVK_ANSI_Period] = GAMECORE_SCANCODE_PERIOD,
    [kVK_ANSI_Slash] = GAMECORE_SCANCODE_SLASH,
    [kVK_F1] = GAMECORE_SCANCODE_F1,
    [kVK_F2] = GAMECORE_SCANCODE_F2,
    [kVK_F3] = GAMECORE_SCANCODE_F3,
    [kVK_F4] = GAMECORE_SCANCODE_F4,
    [kVK_F5] = GAMECORE_SCANCODE_F5,
    [kVK_F6] = GAMECORE_SCANCODE_F6,
    [kVK_F7] = GAMECORE_SCANCODE_F7,
    [kVK_F8] = GAMECORE_SCANCODE_F8,
    [kVK_F9] = GAMECORE_SCANCODE_F9,
    [kVK_F10] = GAMECORE_SCANCODE_F10,
    [kVK_F11] = GAMECORE_SCANCODE_F11,
    [kVK_F12] = GAMECORE_SCANCODE_F12,
    [kVK_Home] = GAMECORE_SCANCODE_HOME,
    [kVK_PageUp] = 75,
    [kVK_ForwardDelete] = 76,
    [kVK_End] = 77,
    [kVK_PageDown] = 78,
    [kVK_RightArrow] = GAMECORE_SCANCODE_RIGHT,
    [kVK_LeftArrow] = GAMECORE_SCANCODE_LEFT,
    [kVK_DownArrow] = GAMECORE_SCANCODE_DOWN,
    [kVK_UpArrow] = GAMECORE_SCANCODE_UP,
    [kVK_ANSI_KeypadDivide] = 84,
    [kVK_ANSI_KeypadMultiply] = 85,
    [kVK_ANSI_KeypadMinus] = 86,
    [kVK_ANSI_KeypadPlus] = 87,
    [kVK_ANSI_KeypadEnter] = GAMECORE_SCANCODE_RETURN,
    [kVK_ANSI_Keypad1] = 89,
    [kVK_ANSI_Keypad2] = 90,
    [kVK_ANSI_Keypad3] = 91,
    [kVK_ANSI_Keypad4] = 92,
    [kVK_ANSI_Keypad5] = 93,
    [kVK_ANSI_Keypad6] = 94,
    [kVK_ANSI_Keypad7] = 95,
    [kVK_ANSI_Keypad8] = 96,
    [kVK_ANSI_Keypad9] = 97,
    [kVK_ANSI_Keypad0] = 98,
    [kVK_ANSI_KeypadDecimal] = 99,
};

static int usageOfEvent(NSEvent *event) {
    return event.keyCode < sizeof kUsages ? kUsages[event.keyCode] : 0;
}

__attribute__((visibility("hidden")))
@interface EasyRpgHostView : NSView
@end

// Flipped, so that the picture rect has the top-left origin of the
// other platforms.
@implementation EasyRpgHostView
- (BOOL)isFlipped {
    return YES;
}
- (void)resizeSubviewsWithOldSize:(NSSize)oldSize {
    placePicture();
}
- (BOOL)acceptsFirstResponder {
    return YES;
}
- (void)releaseKeys {
    for (int usage = 1; usage < (int)sizeof gKeyHolders; usage++) {
        sendKey(usage, NO, KeyHeldByKeyboard);
    }
}
- (void)keyDown:(NSEvent *)event {
    if (!(event.modifierFlags & NSEventModifierFlagCommand)) {
        sendKey(usageOfEvent(event), YES, KeyHeldByKeyboard);
    }
}
- (void)keyUp:(NSEvent *)event {
    sendKey(usageOfEvent(event), NO, KeyHeldByKeyboard);
}
- (void)flagsChanged:(NSEvent *)event {
    const NSEventModifierFlags flags = event.modifierFlags;
    // AppKit sends no keyUp for a key let go while Command is down.
    if (flags & NSEventModifierFlagCommand) {
        [self releaseKeys];
        return;
    }
    sendKey(GAMECORE_SCANCODE_LCTRL, (flags & NSEventModifierFlagControl) != 0, KeyHeldByKeyboard);
    sendKey(GAMECORE_SCANCODE_LSHIFT, (flags & NSEventModifierFlagShift) != 0, KeyHeldByKeyboard);
    sendKey(GAMECORE_SCANCODE_LALT, (flags & NSEventModifierFlagOption) != 0, KeyHeldByKeyboard);
}
- (void)viewWillMoveToWindow:(NSWindow *)window {
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    [center removeObserver:self name:NSWindowDidResignKeyNotification object:self.window];
    if (window) {
        [center addObserver:self
                   selector:@selector(releaseKeys)
                       name:NSWindowDidResignKeyNotification
                     object:window];
    }
}
@end
#else
__attribute__((visibility("hidden")))
@interface EasyRpgPictureView : UIView
@end

@implementation EasyRpgPictureView
- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    sendMouse([touches.anyObject locationInView:self], YES);
}
- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    sendMouse([touches.anyObject locationInView:self], YES);
}
- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    sendMouse([touches.anyObject locationInView:self], NO);
}
- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    sendMouse([touches.anyObject locationInView:self], NO);
}
@end

__attribute__((visibility("hidden")))
@interface EasyRpgHostView : UIView
@end

@implementation EasyRpgHostView
- (void)layoutSubviews {
    [super layoutSubviews];
    placePicture();
}
@end

__attribute__((visibility("hidden")))
@interface EasyRpgViewController : UIViewController
@end

@implementation EasyRpgViewController
- (void)loadView {
    self.view = [[EasyRpgHostView alloc] init];
    self.view.backgroundColor = UIColor.blackColor;
}
@end
#endif

static void fire(Callback cb) {
    if (cb.fn) {
        ((void (*)(void *))cb.fn)(cb.userdata);
    }
}

static void onMain(void *session, dispatch_block_t block) {
    dispatch_async(dispatch_get_main_queue(), ^{
        if ((uintptr_t)session == gSession) {
            block();
        }
    });
}

static void applyScalingFilter(void) {
    gPictureView.layer.magnificationFilter = gSmooth ? kCAFilterLinear : kCAFilterNearest;
}

static void showPicture(void) {
    os_unfair_lock_lock(&gPictureLock);
    NSData *picture = gPicture;
    const PictureFormat format = gPictureFormat;
    gShowIsQueued = NO;
    os_unfair_lock_unlock(&gPictureLock);

    CGDataProviderRef provider = CGDataProviderCreateWithCFData((__bridge CFDataRef)picture);
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGImageRef image = CGImageCreate(format.width, format.height, 8, 32, format.bytesPerRow, space,
                                     kCGBitmapByteOrder32Little | (CGBitmapInfo)kCGImageAlphaNoneSkipFirst,
                                     provider, NULL, false, kCGRenderingIntentDefault);
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    gPictureView.layer.contents = (__bridge id)image;
    [CATransaction commit];
    CGImageRelease(image);
    CGColorSpaceRelease(space);
    CGDataProviderRelease(provider);

    const CGSize size = CGSizeMake(format.width, format.height);
    if (!CGSizeEqualToSize(size, gGameSize)) {
        gGameSize = size;
        placePicture();
    }
    if (!gGameReady) {
        gGameReady = YES;
        logLine(@"first frame");
    }
    if (gReportNextFrame) {
        gReportNextFrame = NO;
        fire(gFrameRendered);
    }
}

static void gameFrame(const void *pixels, int width, int height, size_t bytesPerRow, void *session) {
    @autoreleasepool {
        NSData *picture = [NSData dataWithBytes:pixels length:bytesPerRow * height];
        os_unfair_lock_lock(&gPictureLock);
        gPicture = picture;
        gPictureFormat = (PictureFormat){width, height, bytesPerRow};
        const BOOL queued = gShowIsQueued;
        gShowIsQueued = YES;
        os_unfair_lock_unlock(&gPictureLock);
        if (!queued) {
            onMain(session, ^{ showPicture(); });
        }
    }
}

static void storeSnapshot(void) {
    os_unfair_lock_lock(&gPictureLock);
    NSData *picture = gPicture;
    const PictureFormat format = gPictureFormat;
    os_unfair_lock_unlock(&gPictureLock);
    if (!picture) {
        return;
    }
    NSMutableData *rgba = [NSMutableData dataWithLength:(NSUInteger)format.width * format.height * 4];
    unsigned char *to = rgba.mutableBytes;
    for (int y = 0; y < format.height; y++) {
        const unsigned char *from = (const unsigned char *)picture.bytes + y * format.bytesPerRow;
        for (int x = 0; x < format.width; x++, from += 4, to += 4) {
            to[0] = from[2];
            to[1] = from[1];
            to[2] = from[0];
            to[3] = 255;
        }
    }
    gSnapshotRGBA = rgba;
    gSnapshotW = format.width;
    gSnapshotH = format.height;
}

static void gamePaused(int request, void *session) {
    onMain(session, ^{
        if (request != gPauseRequest) {
            return;
        }
        storeSnapshot();
        fire(gPaused);
    });
}

static void gameEnded(const char *error, void *session) {
    @autoreleasepool {
        const BOOL clean = error == NULL;
        // nil also when the text is not UTF-8.
        NSString *message = error ? @(error) : nil;
        onMain(session, ^{
            if (message && gErrorMessage.fn) {
                ((gamecore_ErrorMessageCallback)gErrorMessage.fn)(message.UTF8String, gErrorMessage.userdata);
            }
            gTerminated = YES;
            gExitedCleanly = clean;
            fire(gEngineTerminated);
        });
    }
}

static void gameLog(const char *line, void *session) {
    @autoreleasepool {
        logLine(@(line));
    }
}

// EasyRPG Player keeps its settings here, for all games together. The
// saves are in the game's own folder.
static NSString *configFolder(void) {
    NSURL *support = [NSFileManager.defaultManager URLForDirectory:NSApplicationSupportDirectory
                                                          inDomain:NSUserDomainMask
                                                 appropriateForURL:nil
                                                            create:YES
                                                             error:nil];
    NSURL *folder = [[support URLByAppendingPathComponent:NSBundle.mainBundle.bundleIdentifier]
        URLByAppendingPathComponent:@"EasyRpgCore"];
    [NSFileManager.defaultManager createDirectoryAtURL:folder
                           withIntermediateDirectories:YES
                                            attributes:nil
                                                 error:nil];
    return folder.path;
}

static void stopGame(void) {
    easyrpg_stop();
    gSession++;
    gPicture = nil;
    gShowIsQueued = NO;
    gPictureView = nil;
#if TARGET_OS_OSX
    [gHostView removeFromSuperview];
    gHostView = nil;
#else
    gWindow.hidden = YES;
    gWindow = nil;
#endif
}

int gamecore_run_app(int argc, char **argv) {
    NSString *root = gGamePath;
    if (root.length == 0) {
        logLine(@"no game path");
        return -1;
    }

    stopGame();

    gPictureView = [[EasyRpgPictureView alloc] init];
#if TARGET_OS_OSX
    gPictureView.wantsLayer = YES;
    gPictureView.layerContentsRedrawPolicy = NSViewLayerContentsRedrawNever;
    gHostView = [[EasyRpgHostView alloc] init];
    gHostView.wantsLayer = YES;
    gHostView.layer.backgroundColor = NSColor.blackColor.CGColor;
    [gHostView addSubview:gPictureView];
#else
    UIWindowScene *scene = nil;
    for (UIScene *candidate in UIApplication.sharedApplication.connectedScenes) {
        if ([candidate isKindOfClass:UIWindowScene.class]) {
            scene = (UIWindowScene *)candidate;
            break;
        }
    }
    gWindow = [[UIWindow alloc] initWithWindowScene:scene];
    gWindow.rootViewController = [[EasyRpgViewController alloc] init];
    [gWindow.rootViewController.view addSubview:gPictureView];
    gWindow.hidden = NO;
#endif
    applyScalingFilter();
    gReportNextFrame = YES;

    // The class is in this framework, and so is the RTP folder.
    NSString *freeRtp = [[NSBundle bundleForClass:EasyRpgHostView.class] pathForResource:@"RTP" ofType:nil];
    NSString *rtp = gRtpFolders.length ? [NSString stringWithFormat:@"%@:%@", gRtpFolders, freeRtp] : freeRtp;
    const EasyrpgGame game = {
        .gameDir = root.fileSystemRepresentation,
        .configDir = configFolder().fileSystemRepresentation,
        .rtpDir = rtp.fileSystemRepresentation,
        .soundFont = gMidiSoundFont.length ? gMidiSoundFont.fileSystemRepresentation : NULL,
    };
    const EasyrpgCallbacks callbacks = {
        .frame = gameFrame,
        .paused = gamePaused,
        .ended = gameEnded,
        .log = gameLog,
        .userdata = (void *)gSession,
    };
    const int failed = easyrpg_start(&game, &callbacks);
    if (failed) {
        gameEnded("The system did not start a thread for the game.", callbacks.userdata);
        return failed;
    }
    // The launcher can set these before the game starts, and the start
    // clears them in the core.
    easyrpg_set_speed(gFastForward);
    for (int scancode = 1; scancode < (int)sizeof gKeyHolders; scancode++) {
        if (gKeyHolders[scancode]) {
            easyrpg_inject_key(scancode, 1);
        }
    }
    if (gPauseRequest) {
        gPauseRequest = easyrpg_pause();
    }
    return 0;
}

void gamecore_killSession(void) {
    stopGame();
    gamecore_resetSessionState();
}

void gamecore_setGamePath(const char *path) {
    gGamePath = path ? @(path) : nil;
}

void gamecore_injectKeyEvent(int scancode, int pressed) {
    sendKey(scancode, pressed != 0, KeyHeldByLauncher);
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

// The core sends no notices and does not report saves.
void gamecore_setInfoMessageCallback(gamecore_InfoMessageCallback cb, void *userdata) {
}
void gamecore_setSaveEventCallback(gamecore_SaveEventCallback cb, void *userdata) {
}

void gamecore_setPausedCallback(gamecore_PausedCallback cb, void *userdata) {
    gPaused = (Callback){(void *)cb, userdata};
}

void gamecore_setResumedCallback(gamecore_ResumedCallback cb, void *userdata) {
    gResumed = (Callback){(void *)cb, userdata};
}

// A game asks for a name with its own letter grid.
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

// The core waits for its game thread to stop, so it never leaves one
// behind.
int gamecore_isEngineHung(void) {
    return 0;
}

void gamecore_resetSessionState(void) {
    gGameReady = NO;
    gTerminated = NO;
    gExitedCleanly = NO;
    gPauseRequest = 0;
    gMousePressed = NO;
    memset(gKeyHolders, 0, sizeof gKeyHolders);
    gLayout.hasHostRegion = NO;
    gGameSize = CGSizeZero;
    gFastForward = 1;
    gCheatsEnabled = NO;
    gSnapshotRGBA = nil;
}

void gamecore_requestPause(void) {
    if (!gPauseRequest) {
        gPauseRequest = easyrpg_pause();
    }
}

void gamecore_requestResume(void) {
    gPauseRequest = 0;
    gReportNextFrame = YES;
    easyrpg_resume();
    gSnapshotRGBA = nil;
    fire(gResumed);
}

void gamecore_restartAudio(void) {
    easyrpg_restart_audio();
}

bool gamecore_getSnapshotSize(int *width, int *height) {
    const bool has = gSnapshotRGBA != nil;
    if (has && width)
        *width = gSnapshotW;
    if (has && height)
        *height = gSnapshotH;
    return has;
}

bool gamecore_copySnapshotRGBA(unsigned char *dest, int destSize, int *width, int *height) {
    const bool fits = dest && gSnapshotRGBA && destSize >= 0 && (NSUInteger)destSize >= gSnapshotRGBA.length;
    if (fits) {
        memcpy(dest, gSnapshotRGBA.bytes, gSnapshotRGBA.length);
        if (width)
            *width = gSnapshotW;
        if (height)
            *height = gSnapshotH;
    }
    return fits;
}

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
    os_unfair_lock_lock(&gLogLock);
    if (gLog >= 0) {
        close(gLog);
    }
    gLog = path && path[0] ? open(path, O_WRONLY | O_APPEND | O_CLOEXEC) : -1;
    os_unfair_lock_unlock(&gLogLock);
    logLine(@"log is attached");
}

void gamecore_setFastForwardMultiplier(int multiplier) {
    gFastForward = multiplier;
    easyrpg_set_speed(multiplier);
}

int gamecore_getFastForwardMultiplier(void) {
    return gFastForward;
}

void gamecore_setHostViewportRegion(float x, float y, float w, float h, bool isPortrait) {
    gLayout.hostRegion = CGRectMake(x, y, w, h);
    gLayout.hostRegionPortrait = isPortrait;
    gLayout.hasHostRegion = YES;
    placePicture();
}

void gamecore_clearHostViewportRegion(void) {
    gLayout.hasHostRegion = NO;
    placePicture();
}

void gamecore_setSafeAreaInsets(float top, float bottom, float left, float right) {
    gLayout.safeArea = (PlatformInsets){top, left, bottom, right};
    placePicture();
}

void gamecore_applySessionConfig(const GameCoreSessionConfig *config) {
    if (!config) {
        return;
    }
    gLayout.verticalAlignment = config->verticalAlignment;
    placePicture();
}

GameCoreVerticalAlignment gamecore_getVerticalAlignment(void) {
    return gLayout.verticalAlignment;
}

void gamecore_setCheatsEnabled(bool enabled) {
    gCheatsEnabled = enabled;
}
bool gamecore_getCheatsEnabled(void) {
    return gCheatsEnabled;
}

void gamecore_setSetting(const char *key, const char *value) {
    if (key && strcmp(key, GAMECORE_SETTING_SMOOTH_SCALING) == 0) {
        gSmooth = value && strcmp(value, "1") == 0;
        applyScalingFilter();
        return;
    }
    if (key && strcmp(key, GAMECORE_SETTING_MIDI_SOUND_FONT) == 0) {
        gMidiSoundFont = @(value ?: "");
        return;
    }
    if (key && strcmp(key, GAMECORE_SETTING_RTP_FOLDERS) == 0) {
        gRtpFolders = @(value ?: "");
        return;
    }
    logLine([NSString stringWithFormat:@"unknown setting %s", key ?: "(null)"]);
}

// The core has nothing these could reach.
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
    gTouchMouse = enabled;
}

const char *gamecore_getGameTitle(void) {
    return "";
}
const char *gamecore_getDetails(void) {
    return "";
}
int gamecore_getTargetFPS(void) {
    return 60;
}

double gamecore_getAverageFPS(void) {
    return easyrpg_fps();
}
