// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

// The launcher interface for the Ren'Py cores. A core is one Ren'Py from
// renpy.org, with its Python and its SDL: the static libraries of the
// iOS port (renios) on iOS, and librenpython.dylib on macOS. This file
// runs a game in them and answers the launcher calls. On iOS it also
// puts SDL's view in the launcher's region. On macOS the game keeps the
// window that SDL makes for it.
//
// build-framework-ios.sh compiles this file once for each core. It sets
// RENPY_MAJOR to 7 (Python 2.7, SDL 2) or to 8 (Python 3.12, SDL 3).
//
// Ren'Py holds the main thread until the game ends. SDL pumps the run
// loop of the main thread between two frames, and the launcher runs in
// there. So every function here runs on the main thread.

#define GL_SILENCE_DEPRECATION
#import <Foundation/Foundation.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>

#if TARGET_OS_OSX
#import <AppKit/AppKit.h>
#else
#import <AVFoundation/AVFoundation.h>
#import <UIKit/UIKit.h>
#endif

#include <dlfcn.h>
#include <fcntl.h>
#include <unistd.h>

#include "GameCore.h"

// Finds main.py and lib, runs main.py, and returns the exit code of
// Python. It looks in the folder of argv[0] on macOS, and in the base
// folder beside argv[0] on iOS.
int launcher_main(int argc, char **argv);

typedef struct _object PyObject;
int PyGILState_Ensure(void);
void PyGILState_Release(int state);
int PyRun_SimpleStringFlags(const char *command, void *flags);
PyObject *PyImport_ImportModule(const char *name);
PyObject *PyObject_GetAttrString(PyObject *object, const char *name);
int PyObject_IsTrue(PyObject *object);
long PyLong_AsLong(PyObject *object);
void PyErr_Clear(void);
void Py_DecRef(PyObject *object);

void SDL_SetMainReady(void);

#if !TARGET_OS_OSX
@interface SDL_uikitopenglview : UIView
@property (nonatomic, readonly) int backingWidth;
@property (nonatomic, readonly) int backingHeight;
@end

// SDL makes one for each sound device that it opens.
@interface SDLInterruptionListener : NSObject
- (void)audioSessionInterruption:(NSNotification *)note;
@end
#endif

// MARK: - What differs between Ren'Py 7 and Ren'Py 8

// SDL has the functions with "Send" and "OnApplication" in their names
// for its own use, so they are not in its public headers.
#if RENPY_MAJOR == 7
int SDL_SetHint(const char *name, const char *value);
int SDL_IsTextInputActive(void);
const char *PyString_AsString(PyObject *string);

// PyString_AsString also reads a unicode string, because Ren'Py makes
// UTF-8 the default encoding of Python 2.
static const char *utf8FromPython(PyObject *string) {
    return PyString_AsString(string);
}

static BOOL readsText(void) {
    return SDL_IsTextInputActive();
}

#if TARGET_OS_OSX
static const char *const kContextClass = "SDLOpenGLContext";

typedef union {
    struct {
        uint32_t type, timestamp, windowID;
        uint8_t state, repeat, padding[2];
        int scancode, sym;
        uint16_t mod;
    } key;
    uint8_t size[56];
} SDL_Event;
int SDL_PushEvent(SDL_Event *event);
int SDL_GetKeyFromScancode(int scancode);

// librenpython.dylib does not export SDL_SendKeyboardKey.
static void sendKey(int scancode, BOOL pressed) {
    static const uint32_t kKeyDown = 0x300, kKeyUp = 0x301;
    SDL_Event event = {.key = {.type = pressed ? kKeyDown : kKeyUp,
                               .state = pressed,
                               .scancode = scancode,
                               .sym = SDL_GetKeyFromScancode(scancode)}};
    SDL_PushEvent(&event);
}

// The launcher has its text field only on iOS.
static void sendText(const char *utf8) {
}
#else
int SDL_SendKeyboardKey(uint8_t state, int scancode);
int SDL_SendKeyboardText(const char *text);
void SDL_OnApplicationWillResignActive(void);
void SDL_OnApplicationDidEnterBackground(void);
void SDL_OnApplicationWillEnterForeground(void);
void SDL_OnApplicationDidBecomeActive(void);

static void sendKey(int scancode, BOOL pressed) {
    SDL_SendKeyboardKey(pressed, scancode);
}

static void sendText(const char *utf8) {
    SDL_SendKeyboardText(utf8);
}

static void enterBackground(void) {
    SDL_OnApplicationWillResignActive();
    SDL_OnApplicationDidEnterBackground();
}

static void enterForeground(void) {
    SDL_OnApplicationWillEnterForeground();
    SDL_OnApplicationDidBecomeActive();
}
#endif

#else
typedef struct SDL_Window SDL_Window;
bool SDL_SetHint(const char *name, const char *value);
void SDL_free(void *memory);
SDL_Window **SDL_GetWindows(int *count);
bool SDL_TextInputActive(SDL_Window *window);
bool SDL_SendKeyboardKey(uint64_t timestamp, uint32_t keyboard, int rawcode, int scancode, bool down);
void SDL_SendKeyboardText(const char *text);
const char *PyUnicode_AsUTF8AndSize(PyObject *object, ssize_t *size);

static const char *utf8FromPython(PyObject *string) {
    return PyUnicode_AsUTF8AndSize(string, NULL);
}

static BOOL readsText(void) {
    int count = 0;
    SDL_Window **windows = SDL_GetWindows(&count);
    const BOOL active = count > 0 && SDL_TextInputActive(windows[0]);
    SDL_free(windows);
    return active;
}

static void sendKey(int scancode, BOOL pressed) {
    SDL_SendKeyboardKey(0, 0, 0, scancode, pressed);
}

static void sendText(const char *utf8) {
    SDL_SendKeyboardText(utf8);
}

#if TARGET_OS_OSX
static const char *const kContextClass = "SDL3OpenGLContext";
#else
void SDL_OnApplicationWillEnterBackground(void);
void SDL_OnApplicationDidEnterBackground(void);
void SDL_OnApplicationWillEnterForeground(void);
void SDL_OnApplicationDidEnterForeground(void);

static void enterBackground(void) {
    SDL_OnApplicationWillEnterBackground();
    SDL_OnApplicationDidEnterBackground();
}

static void enterForeground(void) {
    SDL_OnApplicationWillEnterForeground();
    SDL_OnApplicationDidEnterForeground();
}
#endif
#endif

// MARK: - State

typedef struct {
    void *fn;
    void *userdata;
} Callback;

static Callback gFrameRendered;
static Callback gEngineTerminated;
static Callback gGameRectChanged;
static Callback gPaused;
static Callback gResumed;
static Callback gTextInputMode;

static NSString *gGamePath;
static void (*gSwapBuffers)(id, SEL);

static BOOL gGameReady;
static BOOL gTerminated;
static BOOL gExitedCleanly;
static BOOL gPauseRequested;
static BOOL gPausedFlag;
static BOOL gTextInputActive;
static BOOL gControllerCapture = YES;
static BOOL gCheatsEnabled;
static int gFastForward = 1;

static GameCoreVerticalAlignment gVerticalAlignment = GAMECORE_VALIGN_TOP_CENTER;
static CGSize gGameSize;
static char gTitle[256];
static char gDetails[64];

#if TARGET_OS_OSX
static NSWindow *gWindow;
#else
static UIWindow *gWindow;
static UIView *gGameView;
static BOOL gResumePending;
static UIEdgeInsets gSafeArea;
static BOOL gHasHostRegion;
static BOOL gHostRegionPortrait;
static CGRect gHostRegion;

static NSData *gSnapshotRGBA;
static int gSnapshotW;
static int gSnapshotH;

static __weak SDLInterruptionListener *gSoundListener;
static void (*gSetSoundDevice)(id, SEL, void *);
#endif

static const CFTimeInterval kFpsWindowSeconds = 0.5;
static CFTimeInterval gFpsMark;
static int gFpsFrames;
static double gAverageFps;

static void fire(Callback cb) {
    if (cb.fn) {
        ((void (*)(void *))cb.fn)(cb.userdata);
    }
}

static void reportGameRect(CGRect rect) {
    if (gGameRectChanged.fn) {
        ((gamecore_GameRectChangedCallback)gGameRectChanged.fn)(rect.origin.x, rect.origin.y, rect.size.width,
                                                                rect.size.height, gGameRectChanged.userdata);
    }
}

#if !TARGET_OS_OSX
// SDL looks the OpenGL functions up with dlsym(RTLD_DEFAULT), and in an
// app that finds Apple's OpenGLES first. The context is MetalANGLE's, so
// build-framework-ios.sh points that one call of SDL here.
void *glsym(void *image, const char *name) {
    static void *angle;
    if (!angle) {
        angle = dlopen("@rpath/MetalANGLE.framework/MetalANGLE", RTLD_NOW | RTLD_NOLOAD);
    }
    return angle ? dlsym(angle, name) : NULL;
}

// Ren'Py asks for this class of the renios project when a game starts.
// The original one contacts the App Store.
__attribute__((visibility("hidden")))
@interface IAPHelper : NSObject
@property (strong) NSMutableArray *productIdentifiers;
@property (strong) NSString *dialogTitle;
@property int finished;
@end

@implementation IAPHelper
- (instancetype)init {
    self = [super init];
    _finished = 1;
    return self;
}
- (BOOL)canMakePayments {
    return NO;
}
- (void)validateProductIdentifiers {
}
- (void)validateProductIdentifiersInBackground {
}
- (void)beginPurchase:(NSString *)identifier {
}
- (void)restorePurchases {
}
- (BOOL)hasPurchased:(NSString *)identifier {
    return NO;
}
- (BOOL)hasPurchasedConsumable:(NSString *)identifier {
    return NO;
}
- (BOOL)isDeferred:(NSString *)identifier {
    return NO;
}
- (NSString *)formatPrice:(NSString *)identifier {
    return nil;
}
- (void)requestReview {
}
@end

// MARK: - Placement

// The host view is the size of the launcher's window once
// GameViewEmbedder moves it there, so this places in points.
//
// Ren'Py scales its picture to SDL's view and centres it, so the view
// gets the picture rect itself and has no margin.
static void placeGameView(void) {
    UIView *host = gGameView.superview;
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
        UIEdgeInsets insets = gSafeArea;
        if (!portrait) {
            insets.top = 0;
            insets.bottom = 0;
        }
        box = UIEdgeInsetsInsetRect(bounds, insets);
    }
    box = CGRectIntersection(box, bounds);
    if (CGRectIsEmpty(box)) {
        return;
    }

    CGRect picture = box;
    if (gGameSize.width > 0 && gGameSize.height > 0) {
        picture = AVMakeRectWithAspectRatioInsideRect(gGameSize, box);
    }
    if (!hostRegionApplies && portrait) {
        if (gVerticalAlignment == GAMECORE_VALIGN_TOP) {
            picture.origin.y = box.origin.y;
        } else if (gVerticalAlignment == GAMECORE_VALIGN_TOP_CENTER) {
            picture.origin.y = (box.origin.y + picture.origin.y) / 2;
        }
    }

    if (CGRectEqualToRect(gGameView.frame, picture)) {
        return;
    }
    gGameView.frame = picture;
    reportGameRect(picture);
}

__attribute__((visibility("hidden")))
@interface RenpyHostView : UIView
@end

@implementation RenpyHostView
- (void)layoutSubviews {
    [super layoutSubviews];
    placeGameView();
}
@end

__attribute__((visibility("hidden")))
@interface RenpyViewController : UIViewController
@end

@implementation RenpyViewController
- (void)loadView {
    self.view = [[RenpyHostView alloc] init];
    self.view.backgroundColor = UIColor.blackColor;
}
@end

// SDL reads the size and the touches from the view, not from its window,
// so the view can leave that window.
static void adoptGameView(UIView *view) {
    UIWindow *sdlWindow = view.window;
    gGameView = view;
    view.autoresizingMask = UIViewAutoresizingNone;
    [gWindow.rootViewController.view addSubview:view];
    sdlWindow.hidden = YES;
    placeGameView();
}
#endif

// MARK: - Python

static PyObject *getAttribute(PyObject *object, const char *name) {
    PyObject *value = object ? PyObject_GetAttrString(object, name) : NULL;
    if (!value) {
        PyErr_Clear();
    }
    return value;
}

static void copyString(PyObject *string, char *dest, size_t size) {
    const char *utf8 = string ? utf8FromPython(string) : NULL;
    if (utf8) {
        strlcpy(dest, utf8, size);
    } else {
        PyErr_Clear();
    }
}

// False until Ren'Py has its game window. On macOS the picture that a
// game shows while it loads is a window of its own.
static BOOL readGameConfig(void) {
    const int gil = PyGILState_Ensure();
    PyObject *renpy = PyImport_ImportModule("renpy");
    PyObject *game = getAttribute(renpy, "game");
    PyObject *interface = getAttribute(game, "interface");
    const BOOL hasWindow = interface && PyObject_IsTrue(interface) == 1;
    PyObject *config = getAttribute(renpy, "config");
    PyObject *width = getAttribute(config, "screen_width");
    PyObject *height = getAttribute(config, "screen_height");
    PyObject *name = getAttribute(config, "name");
    PyObject *version = getAttribute(renpy, "version_only");
    if (width && height) {
        gGameSize = CGSizeMake(PyLong_AsLong(width), PyLong_AsLong(height));
    }
    copyString(name, gTitle, sizeof gTitle);
    char number[32] = "";
    copyString(version, number, sizeof number);
    snprintf(gDetails, sizeof gDetails, "Ren'Py %s", number);
    PyErr_Clear();
    Py_DecRef(version);
    Py_DecRef(name);
    Py_DecRef(height);
    Py_DecRef(width);
    Py_DecRef(config);
    Py_DecRef(interface);
    Py_DecRef(game);
    Py_DecRef(renpy);
    PyGILState_Release(gil);
    return hasWindow;
}

// main.py calls this class.
@interface EmpoRenpyLink : NSObject
+ (BOOL)open:(NSString *)link;
+ (void)gameSaved;
@end

@implementation EmpoRenpyLink
+ (BOOL)open:(NSString *)link {
    NSURL *url = [NSURL URLWithString:link];
    if (!url)
        return NO;
#if TARGET_OS_OSX
    return [NSWorkspace.sharedWorkspace openURL:url];
#else
    [UIApplication.sharedApplication openURL:url options:@{} completionHandler:nil];
    return YES;
#endif
}

// The launcher can end this process as soon as it knows that the game is
// paused, so Ren'Py must save first. By then a resume can be on its way.
+ (void)gameSaved {
    if (gPauseRequested && gPausedFlag) {
        fire(gPaused);
    }
}
@end

static void runPython(const char *code) {
    const int gil = PyGILState_Ensure();
    PyRun_SimpleStringFlags(code, NULL);
    PyGILState_Release(gil);
}

// Ren'Py draws a frame only when the picture changes.
static void requestFrame(void) {
    runPython("import renpy\n"
              "if renpy.game.interface: renpy.game.interface.force_redraw = True\n");
}

// MARK: - Frames

static void countFrame(void) {
    const CFTimeInterval now = CACurrentMediaTime();
    gFpsFrames++;
    const CFTimeInterval span = now - gFpsMark;
    if (span >= kFpsWindowSeconds) {
        gAverageFps = gFpsMark > 0 ? gFpsFrames / span : 0;
        gFpsFrames = 0;
        gFpsMark = now;
    }
}

#if TARGET_OS_OSX
// The game runs on the main thread, so the pause keeps the app's events
// moving: the menu, the quit sheet and the resume. SDL sees none of
// these events, so no key or click reaches the paused game.
static void waitForResume(void) {
    runPython("import renpy\nrenpy.audio.audio.pause_all()\n");
    gPausedFlag = YES;
    fire(gPaused);
    while (gPauseRequested) {
        NSEvent *event = [NSApp nextEventMatchingMask:NSEventMaskAny
                                            untilDate:NSDate.distantFuture
                                               inMode:NSDefaultRunLoopMode
                                              dequeue:YES];
        if (event && event.type != NSEventTypeApplicationDefined) {
            [NSApp sendEvent:event];
        }
    }
    gPausedFlag = NO;
    runPython("import renpy\nrenpy.audio.audio.unpause_all()\n");
    fire(gResumed);
}

// SDL calls this at the end of each frame.
static void swapBuffers(NSOpenGLContext *context, SEL selector) {
    gSwapBuffers(context, selector);
    if (!gGameReady) {
        if (!readGameConfig()) {
            return;
        }
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        gWindow = context.view.window;
#pragma clang diagnostic pop
        gGameReady = YES;
        // The launcher takes the window in this callback.
        reportGameRect((CGRect){CGPointZero, gGameSize});
    }
    countFrame();
    if (gPauseRequested) {
        waitForResume();
    }
    fire(gFrameRendered);
}
#else
static void captureSnapshot(SDL_uikitopenglview *view) {
    typedef void (*ReadPixels)(int x, int y, int w, int h, unsigned format, unsigned type, void *pixels);
    static const unsigned kRGBA = 0x1908, kUnsignedByte = 0x1401;
    ReadPixels readPixels = (ReadPixels)glsym(NULL, "glReadPixels");
    const int w = view.backingWidth;
    const int h = view.backingHeight;
    if (!readPixels || w <= 0 || h <= 0) {
        return;
    }
    const size_t row = (size_t)w * 4;
    NSMutableData *bottomUp = [NSMutableData dataWithLength:row * h];
    readPixels(0, 0, w, h, kRGBA, kUnsignedByte, bottomUp.mutableBytes);
    NSMutableData *rgba = [NSMutableData dataWithLength:row * h];
    for (int y = 0; y < h; y++) {
        memcpy((char *)rgba.mutableBytes + row * y, (const char *)bottomUp.bytes + row * (h - 1 - y), row);
    }
    gSnapshotRGBA = rgba;
    gSnapshotW = w;
    gSnapshotH = h;
}

// SDL calls this at the end of each frame.
static void swapBuffers(SDL_uikitopenglview *view, SEL selector) {
    if (!gGameReady) {
        readGameConfig();
    }
    if (view != gGameView) {
        adoptGameView(view);
    }
    const BOOL pauses = gPauseRequested && !gPausedFlag;
    if (pauses) {
        captureSnapshot(view);
    }
    gSwapBuffers(view, selector);
    countFrame();
    gGameReady = YES;

    if (pauses) {
        // Ren'Py stops the sound, saves the place in the game, and waits
        // for the foreground, as it does when iOS suspends its own apps.
        // main.py calls gameSaved after the save.
        gPausedFlag = YES;
        enterBackground();
        return;
    }
    if (gResumePending) {
        gResumePending = NO;
        fire(gResumed);
    }
    fire(gFrameRendered);
}
#endif

// SDL has no event for the start and the end of text input.
static void reportTextInputMode(void) {
    const BOOL active = readsText();
    if (active == gTextInputActive) {
        return;
    }
    gTextInputActive = active;
    if (gTextInputMode.fn) {
        ((gamecore_TextInputModeCallback)gTextInputMode.fn)(active, gTextInputMode.userdata);
    }
}

// MARK: - Session

#if !TARGET_OS_OSX
static void ignoreCall(id self, SEL selector) {
}

static void setSoundDevice(SDLInterruptionListener *listener, SEL selector, void *device) {
    gSetSoundDevice(listener, selector, device);
    gSoundListener = listener;
}

static void tellSDL(AVAudioSessionInterruptionType type) {
    [gSoundListener
        audioSessionInterruption:[NSNotification notificationWithName:AVAudioSessionInterruptionNotification
                                                               object:nil
                                                             userInfo:@{
                                                                 AVAudioSessionInterruptionTypeKey : @(type)
                                                             }]];
}

// iOS stops the sound of a game at once, but a movie would go on.
static void watchInterruptions(void) {
    [NSNotificationCenter.defaultCenter
        addObserverForName:AVAudioSessionInterruptionNotification
                    object:nil
                     queue:NSOperationQueue.mainQueue
                usingBlock:^(NSNotification *note) {
                    const NSUInteger type =
                        [note.userInfo[AVAudioSessionInterruptionTypeKey] unsignedIntegerValue];
                    if (type == AVAudioSessionInterruptionTypeBegan && gGameReady && !gTerminated) {
                        runPython("import renpy\nrenpy.audio.audio.pause_all('iOS')\n");
                    }
                }];
}
#endif

static void installSDLHooks(void) {
#if TARGET_OS_OSX
    // SDL's class has no flushBuffer of its own, so this adds one.
    Class context = objc_getClass(kContextClass);
    Method swap = class_getInstanceMethod(context, @selector(flushBuffer));
    gSwapBuffers = (void (*)(id, SEL))method_getImplementation(swap);
    class_addMethod(context, @selector(flushBuffer), (IMP)swapBuffers, method_getTypeEncoding(swap));
#else
    Method swap = class_getInstanceMethod(objc_getClass("SDL_uikitopenglview"), @selector(swapBuffers));
    gSwapBuffers = (void (*)(id, SEL))method_setImplementation(swap, (IMP)swapBuffers);
    Method setDevice =
        class_getInstanceMethod(objc_getClass("SDLInterruptionListener"), @selector(setDevice:));
    gSetSoundDevice = (void (*)(id, SEL, void *))method_setImplementation(setDevice, (IMP)setSoundDevice);
    // The launcher has its own keyboard for games.
#if RENPY_MAJOR == 7
    Method show = class_getInstanceMethod(objc_getClass("SDL_uikitviewcontroller"), @selector(showKeyboard));
    method_setImplementation(show, (IMP)ignoreCall);
#else
    SDL_SetHint("SDL_ENABLE_SCREEN_KEYBOARD", "0");
    // The launcher decides when the game pauses, also when the app goes
    // to the background. Without this, a game that the person paused
    // would go on as soon as the app comes back. SDL 2 learns about the
    // background only from an app delegate of its own.
    Method observe = class_getInstanceMethod(objc_getClass("SDL_LifecycleObserver"), @selector(update));
    method_setImplementation(observe, (IMP)ignoreCall);
#endif
#endif
    if (!gControllerCapture) {
        SDL_SetHint("SDL_JOYSTICK_MFI", "0");
        SDL_SetHint("SDL_JOYSTICK_IOKIT", "0");
        SDL_SetHint("SDL_JOYSTICK_HIDAPI", "0");
    }
}

int gamecore_run_app(int argc, char **argv) {
    if (gGamePath.length == 0) {
        fprintf(stderr, "[renpy-bridge] no game path\n");
        return -1;
    }

#if !TARGET_OS_OSX
    UIWindowScene *scene = nil;
    for (UIScene *candidate in UIApplication.sharedApplication.connectedScenes) {
        if ([candidate isKindOfClass:UIWindowScene.class]) {
            scene = (UIWindowScene *)candidate;
            break;
        }
    }
    gWindow = [[UIWindow alloc] initWithWindowScene:scene];
    gWindow.rootViewController = [[RenpyViewController alloc] init];
    gWindow.hidden = NO;
    if ([NSBundle.mainBundle.bundlePath hasSuffix:@".appex"]) {
        setenv("EMPO_RENPY_GAME_PROCESS", "1", 1);
    }
#endif

    installSDLHooks();
#if !TARGET_OS_OSX
    watchInterruptions();
#endif
    SDL_SetMainReady();

    CFRunLoopObserverRef observer = CFRunLoopObserverCreateWithHandler(
        NULL, kCFRunLoopEntry, true, 0,
        ^(CFRunLoopObserverRef o, CFRunLoopActivity a) { reportTextInputMode(); });
    CFRunLoopAddObserver(CFRunLoopGetMain(), observer, kCFRunLoopCommonModes);

    NSBundle *bundle = [NSBundle bundleForClass:EmpoRenpyLink.class];
#if TARGET_OS_OSX
    NSString *const kProgram = @"RenpySupport/base/main";
#else
    NSString *const kProgram = @"RenpySupport/empo";
#endif
    NSString *program = [bundle.resourcePath stringByAppendingPathComponent:kProgram];
    // Empo backs up this folder of the game, and keeps it in an update.
    NSString *saves = [gGamePath stringByAppendingPathComponent:@"saves"];
    const char *arguments[] = {program.fileSystemRepresentation, gGamePath.fileSystemRepresentation,
                               "--savedir", saves.fileSystemRepresentation, NULL};
    const int result = launcher_main(4, (char **)arguments);
    fprintf(stderr, "[renpy-bridge] Ren'Py returned %d\n", result);

    CFRunLoopRemoveObserver(CFRunLoopGetMain(), observer, kCFRunLoopCommonModes);
    CFRelease(observer);
    gExitedCleanly = result == 0;
    gTerminated = YES;
    fire(gEngineTerminated);
    return result;
}

void gamecore_killSession(void) {
    fprintf(stderr, "[renpy-bridge] killSession: this core cannot kill a game\n");
    abort();
}

void gamecore_resetSessionState(void) {
    // The launcher plays one game of this core for each process, so this
    // never runs with a game behind it.
    gCheatsEnabled = NO;
    gFastForward = 1;
#if !TARGET_OS_OSX
    gHasHostRegion = NO;
#endif
}

void gamecore_setGamePath(const char *path) {
    gGamePath = path ? @(path) : nil;
}

void gamecore_requestPause(void) {
    if (gPauseRequested) {
        return;
    }
    gPauseRequested = YES;
    if (gGameReady) {
        requestFrame();
    }
}

void gamecore_requestResume(void) {
    gPauseRequested = NO;
    if (!gPausedFlag) {
        return;
    }
#if TARGET_OS_OSX
    // Wakes waitForResume, which waits for an event.
    [NSApp postEvent:[NSEvent otherEventWithType:NSEventTypeApplicationDefined
                                        location:NSZeroPoint
                                   modifierFlags:0
                                       timestamp:0
                                    windowNumber:0
                                         context:nil
                                         subtype:0
                                           data1:0
                                           data2:0]
             atStart:NO];
#else
    gPausedFlag = NO;
    gResumePending = YES;
    enterForeground();
#endif
}

// SDL starts its sound again only after an interruption that it saw, and
// iOS also stops the sound when headphones go away.
void gamecore_restartAudio(void) {
#if !TARGET_OS_OSX
    tellSDL(AVAudioSessionInterruptionTypeBegan);
    tellSDL(AVAudioSessionInterruptionTypeEnded);
    if (gGameReady && !gTerminated) {
        runPython("import renpy\nrenpy.audio.audio.unpause_all('iOS')\n");
    }
#endif
}

// Empo Player keeps the window of a paused game on the screen, so the
// macOS core has no snapshot.
#if TARGET_OS_OSX
bool gamecore_getSnapshotSize(int *width, int *height) {
    return false;
}

bool gamecore_copySnapshotRGBA(unsigned char *dest, int destSize, int *width, int *height) {
    return false;
}
#else
bool gamecore_getSnapshotSize(int *width, int *height) {
    *width = gSnapshotW;
    *height = gSnapshotH;
    return gSnapshotRGBA != nil;
}

bool gamecore_copySnapshotRGBA(unsigned char *dest, int destSize, int *width, int *height) {
    if (!gSnapshotRGBA || destSize < (int)gSnapshotRGBA.length) {
        return false;
    }
    memcpy(dest, gSnapshotRGBA.bytes, gSnapshotRGBA.length);
    return gamecore_getSnapshotSize(width, height);
}
#endif

// MARK: - Input

// The scancodes of GameCore.h and of SDL are both USB HID usage IDs.
void gamecore_injectKeyEvent(int scancode, int pressed) {
    if (gGameReady && !gTerminated) {
        sendKey(scancode, pressed != 0);
    }
}

void gamecore_pushTextInput(const char *utf8) {
    if (utf8 && gTextInputActive) {
        sendText(utf8);
    }
}

int gamecore_isTextInputActive(void) {
    return gTextInputActive;
}

void gamecore_setGameControllerCaptureEnabled(bool enabled) {
    gControllerCapture = enabled;
}

// Ren'Py games read a touch as the mouse already.
void gamecore_setTouchMouseEnabled(bool enabled) {
}

// MARK: - Placement calls

#if TARGET_OS_OSX
void gamecore_setSafeAreaInsets(float top, float bottom, float left, float right) {
}
void gamecore_setHostViewportRegion(float x, float y, float w, float h, bool isPortrait) {
}
void gamecore_clearHostViewportRegion(void) {
}
#else
void gamecore_setSafeAreaInsets(float top, float bottom, float left, float right) {
    gSafeArea = UIEdgeInsetsMake(top, left, bottom, right);
    placeGameView();
}

void gamecore_setHostViewportRegion(float x, float y, float w, float h, bool isPortrait) {
    gHostRegion = CGRectMake(x, y, w, h);
    gHostRegionPortrait = isPortrait;
    gHasHostRegion = YES;
    placeGameView();
}

void gamecore_clearHostViewportRegion(void) {
    gHasHostRegion = NO;
    placeGameView();
}
#endif

void *gamecore_getGameWindow(void) {
    return (__bridge void *)gWindow;
}

GameCoreVerticalAlignment gamecore_getVerticalAlignment(void) {
    return gVerticalAlignment;
}

// The saves stay in the game's own folder, and Ren'Py takes no font
// folder from outside the game.
void gamecore_applySessionConfig(const GameCoreSessionConfig *config) {
    if (config) {
        gVerticalAlignment = config->verticalAlignment;
    }
}

// MARK: - Callbacks and state

void gamecore_setFrameRenderedCallback(gamecore_FrameRenderedCallback cb, void *userdata) {
    gFrameRendered = (Callback){(void *)cb, userdata};
}

void gamecore_setEngineTerminatedCallback(gamecore_EngineTerminatedCallback cb, void *userdata) {
    gEngineTerminated = (Callback){(void *)cb, userdata};
}

void gamecore_setGameRectChangedCallback(gamecore_GameRectChangedCallback cb, void *userdata) {
    gGameRectChanged = (Callback){(void *)cb, userdata};
}

void gamecore_setPausedCallback(gamecore_PausedCallback cb, void *userdata) {
    gPaused = (Callback){(void *)cb, userdata};
}

void gamecore_setResumedCallback(gamecore_ResumedCallback cb, void *userdata) {
    gResumed = (Callback){(void *)cb, userdata};
}

void gamecore_setTextInputModeCallback(gamecore_TextInputModeCallback cb, void *userdata) {
    gTextInputMode = (Callback){(void *)cb, userdata};
}

// Ren'Py shows its errors and messages inside the game.
void gamecore_setErrorMessageCallback(gamecore_ErrorMessageCallback cb, void *userdata) {
}
void gamecore_signalErrorDismissed(void) {
}
void gamecore_setInfoMessageCallback(gamecore_InfoMessageCallback cb, void *userdata) {
}
void gamecore_signalInfoDismissed(void) {
}
void gamecore_setSaveEventCallback(gamecore_SaveEventCallback cb, void *userdata) {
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

// The game and the launcher share a thread, so the launcher cannot ask
// while the game hangs.
int gamecore_isEngineHung(void) {
    return 0;
}

const char *gamecore_getGameTitle(void) {
    return gTitle;
}

const char *gamecore_getDetails(void) {
    return gDetails;
}

double gamecore_getAverageFPS(void) {
    // Ren'Py draws nothing while the picture stands still.
    return CACurrentMediaTime() - gFpsMark < 2 * kFpsWindowSeconds ? gAverageFps : 0;
}

int gamecore_getTargetFPS(void) {
    return 60;
}

void gamecore_setCABundlePath(const char *path) {
    if (path && *path) {
        // Python's own HTTPS reads the first name, and Requests, which
        // Ren'Py brings, reads the second one.
        setenv("SSL_CERT_FILE", path, 1);
        setenv("REQUESTS_CA_BUNDLE", path, 1);
    }
}

void gamecore_setSetting(const char *key, const char *value) {
    if (strcmp(key, GAMECORE_SETTING_SIGNING_KEY_FOLDER) == 0) {
        setenv("EMPO_RENPY_SIGNING_KEY_FOLDER", value, 1);
    } else {
        fprintf(stderr, "[renpy-bridge] unknown setting: %s\n", key);
    }
}

void gamecore_setDebugLogPath(const char *path) {
    const int fd = path && *path ? open(path, O_WRONLY | O_CREAT | O_APPEND, 0644) : -1;
    if (fd < 0) {
        return;
    }
    // The launcher writes to the same file at the same time, so each
    // write must append.
    dup2(fd, STDOUT_FILENO);
    dup2(fd, STDERR_FILENO);
    close(fd);
    setvbuf(stdout, NULL, _IOLBF, 0);
}

// MARK: - Calls that this core has no use for

void gamecore_setLauncherIdentity(const char *name, const char *version) {
}
void gamecore_setShowViewportBounds(bool enabled) {
}
void gamecore_setViewportBoundsColor(float r, float g, float b, float a) {
}
void gamecore_setCheatsEnabled(bool enabled) {
    gCheatsEnabled = enabled;
}
bool gamecore_getCheatsEnabled(void) {
    return gCheatsEnabled;
}

// The game keeps its own speed. The settings page of this core
// shows no fast forward, because Ren'Py games have their own Skip.
void gamecore_setFastForwardMultiplier(int multiplier) {
    gFastForward = multiplier;
}
int gamecore_getFastForwardMultiplier(void) {
    return gFastForward;
}
