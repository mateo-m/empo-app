// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

// Where a core that shows its game in a view puts the picture. The mkxp
// core has its own version, because it draws the picture itself.
#ifndef PICTURE_RECT_H
#define PICTURE_RECT_H

#import <TargetConditionals.h>
#if TARGET_OS_OSX
#import <AppKit/AppKit.h>
typedef NSEdgeInsets PlatformInsets;
#else
#import <UIKit/UIKit.h>
typedef UIEdgeInsets PlatformInsets;
#endif

#include "GameCore.h"

typedef struct {
    GameCoreVerticalAlignment verticalAlignment;
    PlatformInsets safeArea;
    // The launcher's region, in fractions of the window. It applies only
    // in the orientation that it was made for.
    BOOL hasHostRegion;
    BOOL hostRegionPortrait;
    CGRect hostRegion;
} PictureLayout;

// CGRectNull when the bounds have no room for a picture.
static inline CGRect pictureRect(CGRect bounds, CGSize gameSize, const PictureLayout *layout) {
    const BOOL portrait = bounds.size.height > bounds.size.width;
    const BOOL hostRegionApplies = layout->hasHostRegion && layout->hostRegionPortrait == portrait;

    CGRect box;
    if (hostRegionApplies) {
        const CGRect region = layout->hostRegion;
        box = CGRectMake(region.origin.x * bounds.size.width, region.origin.y * bounds.size.height,
                         region.size.width * bounds.size.width, region.size.height * bounds.size.height);
    } else {
        PlatformInsets insets = layout->safeArea;
        // A window that is wider than high keeps its full height.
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
        return CGRectNull;
    }

    CGRect picture = box;
    if (gameSize.width > 0 && gameSize.height > 0) {
        const CGFloat scale = MIN(box.size.width / gameSize.width, box.size.height / gameSize.height);
        picture.size = CGSizeMake(gameSize.width * scale, gameSize.height * scale);
        picture.origin.x = CGRectGetMidX(box) - picture.size.width / 2;
        picture.origin.y = CGRectGetMidY(box) - picture.size.height / 2;
    }
    if (!hostRegionApplies && portrait) {
        const CGFloat top = box.origin.y;
        const CGFloat centre = picture.origin.y;
        switch (layout->verticalAlignment) {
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
    return picture;
}

#endif
