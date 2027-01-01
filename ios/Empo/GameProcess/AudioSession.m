// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

#import <AVFoundation/AVFoundation.h>
#import <UIKit/UIKit.h>

#import "AudioSession.h"

static BOOL gSoundStopped;
static BOOL gSceneActive = YES;

// A sound device that starts in the background fails, because the app
// has no background audio mode.
static void restartSoundIfStopped(void) {
    if (!gSoundStopped || !gSceneActive) {
        return;
    }
    NSError *error = nil;
    if (![AVAudioSession.sharedInstance setActive:YES error:&error]) {
        NSLog(@"[AudioSession] setActive failed: %@", error);
        return;
    }
    gSoundStopped = NO;
    EmpoCoreRestartAudio();
}

// iOS stops the sound output of the process for a call and never starts
// it again. It can send the start of an interruption with no end, and
// a process that is suspended during the call can get neither, so a
// return from the background counts as a stop too. When headphones or
// a screen with speakers go away, it stops an audio queue and sends only
// the route change.
static void watchSoundStops(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
        NSOperationQueue *main = NSOperationQueue.mainQueue;
        [center addObserverForName:AVAudioSessionInterruptionNotification
                            object:nil
                             queue:main
                        usingBlock:^(NSNotification *note) {
                            if ([note.userInfo[AVAudioSessionInterruptionTypeKey] unsignedIntegerValue] ==
                                AVAudioSessionInterruptionTypeBegan) {
                                gSoundStopped = YES;
                            } else {
                                restartSoundIfStopped();
                            }
                        }];
        [center addObserverForName:AVAudioSessionRouteChangeNotification
                            object:nil
                             queue:main
                        usingBlock:^(NSNotification *note) {
                            if ([note.userInfo[AVAudioSessionRouteChangeReasonKey] unsignedIntegerValue] ==
                                AVAudioSessionRouteChangeReasonOldDeviceUnavailable) {
                                gSoundStopped = YES;
                                restartSoundIfStopped();
                            }
                        }];
        [center addObserverForName:UISceneDidEnterBackgroundNotification
                            object:nil
                             queue:main
                        usingBlock:^(NSNotification *note) { gSoundStopped = YES; }];
        [center addObserverForName:UISceneWillDeactivateNotification
                            object:nil
                             queue:main
                        usingBlock:^(NSNotification *note) { gSceneActive = NO; }];
        [center addObserverForName:UISceneDidActivateNotification
                            object:nil
                             queue:main
                        usingBlock:^(NSNotification *note) {
                            gSceneActive = YES;
                            restartSoundIfStopped();
                        }];
    });
}

// OpenAL-Soft talks straight to AudioUnit and never sets a category.
// Without one, the process gets SoloAmbient, which stops the user's
// music when a game starts.
void EmpoConfigureAudioSession(bool respectsSilentMode) {
    AVAudioSession *session = [AVAudioSession sharedInstance];

    // Silent mode mutes Ambient and does not mute Playback.
    NSError *categoryError = nil;
    [session setCategory:respectsSilentMode ? AVAudioSessionCategoryAmbient : AVAudioSessionCategoryPlayback
             withOptions:AVAudioSessionCategoryOptionMixWithOthers
                   error:&categoryError];
    if (categoryError) {
        NSLog(@"[AudioSession] setCategory failed: %@", categoryError);
    }

    NSError *activateError = nil;
    [session setActive:YES error:&activateError];
    if (activateError) {
        NSLog(@"[AudioSession] setActive failed: %@", activateError);
    }

    watchSoundStops();
}
