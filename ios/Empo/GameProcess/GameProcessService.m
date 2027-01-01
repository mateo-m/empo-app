// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

#import "GameProcessService.h"

#import <GameController/GameController.h>
#import <UIKit/UIKit.h>

#include <crt_externs.h>
#include <errno.h>
#include <execinfo.h>
#include <fcntl.h>
#include <mach-o/dyld.h>
#include <mach/mach.h>
#include <signal.h>
#include <stdatomic.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

#import "AppMemory.h"
#import "AudioSession.h"
#import "EmpoCore.h"
#import "EmpoGameProcessProtocol.h"
#include "GameCore.h"
#import "ScreenRate.h"

static NSXPCConnection *gConnection;
static BOOL gCoreOpen;

static id<EmpoGameProcessHost> host(void) {
    return gConnection.remoteObjectProxy;
}

static NSString *text(const char *utf8) {
    return (utf8 != NULL ? [NSString stringWithUTF8String:utf8] : nil) ?: @"";
}

static uint64_t memoryFootprint(void) {
    task_vm_info_data_t info;
    mach_msg_type_number_t count = TASK_VM_INFO_COUNT;
    if (task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&info, &count) != KERN_SUCCESS) {
        return 0;
    }
    return info.phys_footprint;
}

// The extension sits in Empo.app/Extensions.
NSURL *EmpoAppFrameworksURL(void) {
    NSURL *app = NSBundle.mainBundle.bundleURL.URLByDeletingLastPathComponent.URLByDeletingLastPathComponent;
    return [app URLByAppendingPathComponent:@"Frameworks" isDirectory:YES];
}

// The app called every gamecore_* function on its main thread when the
// core ran in the app. The process keeps that, in the order the calls
// came. A call that comes after a core failed to open does nothing.
void EmpoGameProcessOnMain(dispatch_block_t call) {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (gCoreOpen) {
            call();
        }
    });
}

// One "0x..." line, with no call that a signal handler cannot make.
static void writeHex(uintptr_t value) {
    char line[2 + 2 * sizeof(value) + 1];
    size_t end = sizeof(line);
    line[--end] = '\n';
    do {
        line[--end] = "0123456789abcdef"[value & 0xf];
        value >>= 4;
    } while (value != 0);
    line[--end] = 'x';
    line[--end] = '0';
    write(STDERR_FILENO, line + end, sizeof(line) - end);
}

// Writes the signal and the stack of a crash to stderr, which is the
// session log by then, and lets the crash go on. Ruby puts its own
// handler on SIGSEGV and SIGBUS when it starts, and its report is
// better.
static void onCrashSignal(int signal) {
    static const char prefix[] = "[game-process] crashed with signal ";
    write(STDERR_FILENO, prefix, sizeof(prefix) - 1);
    const char *name = "?";
    switch (signal) {
    case SIGABRT: name = "SIGABRT"; break;
    case SIGBUS: name = "SIGBUS"; break;
    case SIGFPE: name = "SIGFPE"; break;
    case SIGILL: name = "SIGILL"; break;
    case SIGSEGV: name = "SIGSEGV"; break;
    case SIGTRAP: name = "SIGTRAP"; break;
    }
    write(STDERR_FILENO, name, strlen(name));
    write(STDERR_FILENO, "\n", 1);
    // backtrace only walks the frame pointers. backtrace_symbols_fd
    // calls dladdr, which takes the dyld lock, and the crash can hold
    // that lock. The image list that captureOutput writes turns these
    // addresses into symbols.
    void *frames[128];
    int count = backtrace(frames, 128);
    for (int i = 0; i < count; i++) {
        writeHex((uintptr_t)frames[i]);
    }
    struct sigaction fallback = {.sa_handler = SIG_DFL};
    sigaction(signal, &fallback, NULL);
    raise(signal);
}

// Sends stdout and stderr to the session log, which the engine writes
// too, so a report holds what the core printed before a crash.
static void captureOutput(const char *logPath) {
    int log = open(logPath, O_WRONLY | O_APPEND | O_CREAT, 0644);
    if (log < 0) {
        NSLog(@"[game-process] cannot open %s: %s", logPath, strerror(errno));
        return;
    }
    dup2(log, STDOUT_FILENO);
    dup2(log, STDERR_FILENO);
    close(log);
    setvbuf(stdout, NULL, _IOLBF, 0);

    for (uint32_t i = 0; i < _dyld_image_count(); i++) {
        const char *name = _dyld_get_image_name(i);
        if (strstr(name, ".app/") != NULL) {
            fprintf(stderr, "[game-process] image %p %s\n", (void *)_dyld_get_image_header(i), name);
        }
    }

    static const int crashSignals[] = {SIGABRT, SIGBUS, SIGFPE, SIGILL, SIGSEGV, SIGTRAP};
    for (size_t i = 0; i < sizeof(crashSignals) / sizeof(crashSignals[0]); i++) {
        struct sigaction action = {.sa_handler = onCrashSignal};
        sigaction(crashSignals[i], &action, NULL);
    }
}

static void onEngineTerminated(void *userdata) {
    EmpoSetGameRate(0);
    [host() engineTerminatedCleanly:gamecore_didEngineExitCleanly() != 0 hung:gamecore_isEngineHung() != 0];
}

static void onGameRectChanged(float x, float y, float width, float height, void *userdata) {
    [host() gameRectChangedX:x y:y width:width height:height];
}

static void onTextInputMode(int active, void *userdata) {
    [host() textInputModeChanged:active != 0];
}

static void onErrorMessage(const char *message, void *userdata) {
    [host() errorMessage:text(message)];
}

static void onInfoMessage(const char *message, void *userdata) {
    [host() infoMessage:text(message)];
}

static void onSaveEvent(GameCoreSaveEvent event, const char *detail, void *userdata) {
    [host() saveEvent:event detail:text(detail)];
}

// The core calls back on its own thread, and the main thread reads this.
static atomic_bool gCorePaused;

// The core waits in this callback until the app resumes it, so the
// snapshot it copies is the paused frame.
static void onPaused(void *userdata) {
    gCorePaused = true;
    EmpoSetGameRate(0);
    int width = 0;
    int height = 0;
    NSMutableData *rgba = nil;
    if (gamecore_getSnapshotSize(&width, &height) && width > 0 && height > 0) {
        rgba = [NSMutableData dataWithLength:(NSUInteger)width * (NSUInteger)height * 4];
        if (!gamecore_copySnapshotRGBA(rgba.mutableBytes, (int)rgba.length, &width, &height)) {
            rgba = nil;
        }
    }
    [host() pausedWithSnapshot:rgba width:width height:height];
}

static void onResumed(void *userdata) {
    gCorePaused = false;
    [host() resumed];
}

// The core's SDL takes the one handler slot when it starts, and again
// when a keyboard connects. The app maps the keys, so this takes the
// slot back after each of those.
static void claimKeyboard(void) {
    GCKeyboard.coalescedKeyboard.keyboardInput.keyChangedHandler =
        ^(GCKeyboardInput *input, GCControllerButtonInput *key, GCKeyCode keyCode, BOOL pressed) {
          [host() keyChanged:keyCode pressed:pressed];
        };
}

static void onFrameRendered(void *userdata) {
    static dispatch_once_t claimed;
    dispatch_once(&claimed, ^{
      dispatch_async(dispatch_get_main_queue(), ^{ claimKeyboard(); });
    });
    EmpoSetGameRate(gamecore_getTargetFPS());
    [host() frameRendered];
}

static BOOL gSceneActive;
static BOOL gSceneHasSize;
// The core runs at most once in a process. A second runApp would start
// a second game on top of the first.
static enum { CoreRunNotAsked, CoreRunWaiting, CoreRunStarted } gRun;
// The app returns to the foreground before this process does. Until this
// process is there too, iOS throws away what it draws, also the pictures
// that Ren'Py 7 loads again on a resume.
static BOOL gInBackground;
static BOOL gResumeWaiting;

// A core may hold the main thread until the game ends, so it runs from
// a run loop callout and not from a block on the main queue
// (GameCore.h). Its caller runs on the main queue, after every call
// that came before runApp.
static void runCore(void) {
    gRun = CoreRunStarted;
    CFRunLoopRef mainLoop = CFRunLoopGetMain();
    CFRunLoopPerformBlock(mainLoop, kCFRunLoopCommonModes, ^{
      // The same argv as GameCoreLaunch.run in the app: argv[0] only.
      static char *argv[2];
      argv[0] = (*_NSGetArgv())[0];
      gamecore_run_app(1, argv);
    });
    CFRunLoopWakeUp(mainLoop);
}

// ExtensionKit activates the scene before the host gives it a size. The
// engine reads the size of its window once, at start, so a core that
// starts at 0x0 can draw nothing for the whole game.
static void runCoreWhenReady(void) {
    if (gRun == CoreRunWaiting && gSceneActive && gSceneHasSize) {
        runCore();
    }
}

void EmpoGameProcessSceneHasSize(void) {
    gSceneHasSize = YES;
    runCoreWhenReady();
}

@implementation EmpoGameProcessService

// The app can send runApp before ExtensionKit connects the scene of this
// process. A window that the core makes before that has no scene, and
// UIKit never shows it, so the core waits for the scene.
+ (void)load {
    [NSNotificationCenter.defaultCenter
        addObserverForName:UISceneDidActivateNotification
                    object:nil
                     queue:NSOperationQueue.mainQueue
                usingBlock:^(NSNotification *note) {
                  if (gSceneActive || ![note.object isKindOfClass:UIWindowScene.class]) {
                      return;
                  }
                  gSceneActive = YES;
                  runCoreWhenReady();
                }];
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidEnterBackgroundNotification
                                                    object:nil
                                                     queue:NSOperationQueue.mainQueue
                                                usingBlock:^(NSNotification *note) {
                                                  gInBackground = YES;
                                                }];
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationWillEnterForegroundNotification
                                                    object:nil
                                                     queue:NSOperationQueue.mainQueue
                                                usingBlock:^(NSNotification *note) {
                                                  gInBackground = NO;
                                                  if (gResumeWaiting) {
                                                      gResumeWaiting = NO;
                                                      gamecore_requestResume();
                                                  }
                                                }];
    [NSNotificationCenter.defaultCenter addObserverForName:GCKeyboardDidConnectNotification
                                                    object:nil
                                                     queue:NSOperationQueue.mainQueue
                                                usingBlock:^(NSNotification *note) {
                                                  claimKeyboard();
                                                }];
}

- (void)useMemory:(xpc_object_t)memory reply:(void (^)(NSString *_Nullable))reply {
    reply(EmpoUseAppMemory(memory));
}

- (void)openCore:(NSString *)framework reply:(void (^)(NSString *_Nullable))reply {
    NSURL *bundle = [EmpoAppFrameworksURL() URLByAppendingPathComponent:[framework stringByAppendingString:@".framework"]];
    NSURL *binary = [bundle URLByAppendingPathComponent:framework];
    if ([[[NSBundle bundleWithURL:bundle] objectForInfoDictionaryKey:@"EmpoCoreMakesMipmaps"] boolValue]) {
        EmpoKeepMipmaps();
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        const char *error = EmpoCoreOpen(binary.fileSystemRepresentation);
        if (error != NULL) {
            reply(@(error));
            return;
        }
        gCoreOpen = YES;
        gamecore_setEngineTerminatedCallback(onEngineTerminated, NULL);
        gamecore_setGameRectChangedCallback(onGameRectChanged, NULL);
        gamecore_setTextInputModeCallback(onTextInputMode, NULL);
        gamecore_setErrorMessageCallback(onErrorMessage, NULL);
        gamecore_setInfoMessageCallback(onInfoMessage, NULL);
        gamecore_setSaveEventCallback(onSaveEvent, NULL);
        gamecore_setPausedCallback(onPaused, NULL);
        gamecore_setResumedCallback(onResumed, NULL);
        gamecore_setFrameRenderedCallback(onFrameRendered, NULL);
        NSLog(@"[game-process] %d opened %@", getpid(), framework);
        reply(nil);
    });
}

- (void)runApp {
    EmpoGameProcessOnMain(^{
      if (gRun != CoreRunNotAsked) {
          NSLog(@"[game-process] the core already runs, so runApp does nothing");
          return;
      }
      gRun = CoreRunWaiting;
      runCoreWhenReady();
    });
}

- (void)requestResume {
    EmpoGameProcessOnMain(^{
      if (gInBackground) {
          gResumeWaiting = YES;
      } else {
          gamecore_requestResume();
      }
    });
}

- (void)requestPause {
    EmpoGameProcessOnMain(^{
      if (gResumeWaiting) {
          // The core did not get the resume, so the pause before it still
          // holds. A core that is paused by now does not report it again.
          // One that still saves reports it after the save.
          gResumeWaiting = NO;
          if (gCorePaused) onPaused(NULL);
      } else {
          gamecore_requestPause();
      }
    });
}

- (void)applySessionConfigUserData:(NSString *)userDataDirectory
                             fonts:(NSString *)sharedFontsDirectory
                 verticalAlignment:(int)verticalAlignment {
    EmpoGameProcessOnMain(^{
      GameCoreSessionConfig config = {
          .userDataDirectory = userDataDirectory.fileSystemRepresentation,
          .sharedFontsDirectory = sharedFontsDirectory.fileSystemRepresentation,
          .verticalAlignment = (GameCoreVerticalAlignment)verticalAlignment,
      };
      gamecore_applySessionConfig(&config);
    });
}

- (void)setRespectsSilentMode:(BOOL)respects {
    EmpoGameProcessOnMain(^{
      EmpoConfigureAudioSession(respects);
    });
}

- (void)setDebugLogPath:(NSString *)path {
    EmpoGameProcessOnMain(^{
      gamecore_setDebugLogPath(path.fileSystemRepresentation);
      if (path != nil) {
          captureOutput(path.fileSystemRepresentation);
      }
    });
}

- (void)fetchStatus:(void (^)(NSDictionary<NSString *, id> *))reply {
    dispatch_async(dispatch_get_main_queue(), ^{
      if (!gCoreOpen) {
          reply(@{});
          return;
      }
      reply(@{
          EmpoGameProcessStatusGameReady : @(gamecore_isGameReady() != 0),
          EmpoGameProcessStatusAverageFPS : @(gamecore_getAverageFPS()),
          EmpoGameProcessStatusTargetFPS : @(gamecore_getTargetFPS()),
          EmpoGameProcessStatusTitle : text(gamecore_getGameTitle()),
          EmpoGameProcessStatusDetails : text(gamecore_getDetails()),
          EmpoGameProcessStatusCheats : @(gamecore_getCheatsEnabled()),
          EmpoGameProcessStatusFastForward : @(gamecore_getFastForwardMultiplier()),
          EmpoGameProcessStatusMemoryFootprint : @(memoryFootprint()),
      });
    });
}

- (void)quit {
    _exit(0);
}

@end

BOOL EmpoGameProcessAccept(NSXPCConnection *connection) {
    if (gConnection != nil) {
        return NO;
    }
    gConnection = connection;
    connection.exportedInterface = EmpoGameProcessInterface();
    connection.exportedObject = [EmpoGameProcessService new];
    connection.remoteObjectInterface = [NSXPCInterface interfaceWithProtocol:@protocol(EmpoGameProcessHost)];
    // The app ended, or closed the connection. Nothing else can reach
    // this game.
    connection.invalidationHandler = ^{
      _exit(0);
    };
    [connection resume];
    return YES;
}
