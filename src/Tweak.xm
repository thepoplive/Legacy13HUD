//
//  Tweak.xm
//  Legacy13HUD
//
//  The iOS 6 volume HUD lives in SpringBoard:
//
//    VolumeControl  -_presentVolumeHUDWithMode:volume:
//      -> creates an SBVolumeHUDView and calls -setProgress:
//      -> SBHUDController -presentHUDView: / -presentHUDView:autoDismissWithDelay:
//
//  The hooks below were modelled on the iOS 6.1 hooks that LegacyUI uses on a
//  real iPhone 3GS (SBHUDController presentation + SBVolumeHUDView
//  -setProgress:).  We keep the legacy view around and let it update itself,
//  but never let SBHUDController present it.  Our own overlay window is used
//  instead, so SpringBoard's HUD window, hit testing and ringer HUD are left
//  alone.
//

#import "MRYVolumeHUD.h"
#import <substrate.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

#pragma mark - Private iOS 6 interfaces

@interface SBHUDView : UIView
@property (nonatomic, assign) float progress;
@end

@interface SBVolumeHUDView : SBHUDView
@property (nonatomic, assign) int mode;
@end

@interface SBHUDController : NSObject
+ (id)sharedHUDController;
- (void)presentHUDView:(id)view;
- (void)presentHUDView:(id)view autoDismissWithDelay:(double)delay;
- (void)hideHUDView;
@end

@interface VolumeControl : NSObject
+ (id)sharedVolumeControl;
- (float)getMediaVolume;
- (void)setMediaVolume:(float)volume;
- (id)lastDisplayedCategory;
@end

@interface AVSystemController : NSObject
+ (id)sharedAVSystemController;
- (BOOL)setVolumeTo:(float)volume forCategory:(id)category;
- (BOOL)getVolume:(float *)volume forCategory:(id)category;
@end

#pragma mark - Volume bridge

static BOOL gMRYEnabled = YES;

static float MRYClampVolume(float volume)
{
    if (!(volume >= 0.0f))
        return 0.0f;
    if (volume > 1.0f)
        return 1.0f;
    return volume;
}

static id MRYVolumeControl(void)
{
    Class cls = objc_getClass("VolumeControl");
    if (!cls)
        return nil;
    return [cls sharedVolumeControl];
}

static NSString *MRYCurrentCategory(void)
{
    id control = MRYVolumeControl();
    if (control && [control respondsToSelector:@selector(lastDisplayedCategory)]) {
        id category = [control lastDisplayedCategory];
        if ([category isKindOfClass:[NSString class]] && [category length] > 0)
            return category;
    }
    return @"Audio/Video";
}

static float MRYMediaVolume(void)
{
    id control = MRYVolumeControl();
    if (control && [control respondsToSelector:@selector(getMediaVolume)])
        return [control getMediaVolume];
    return -1.0f;
}

static void MRYApplyVolume(float volume, int mode)
{
    volume = MRYClampVolume(volume);
    NSString *category = MRYCurrentCategory();

    // AVSystemController is the same private service VolumeControl talks to.
    // Using its current category means the HUD controls ringer volume and
    // media volume correctly instead of always forcing media volume.
    Class avClass = objc_getClass("AVSystemController");
    if (avClass) {
        id av = [avClass sharedAVSystemController];
        if (av && [av respondsToSelector:@selector(setVolumeTo:forCategory:)]) {
            if ([av setVolumeTo:volume forCategory:category])
                return;
            if (![category isEqualToString:@"Audio/Video"] &&
                [av setVolumeTo:volume forCategory:@"Audio/Video"])
                return;
        }
    }

    // Verified fallback on iOS 6.1: VolumeControl -setMediaVolume:.
    id control = MRYVolumeControl();
    if (control && [control respondsToSelector:@selector(setMediaVolume:)])
        [control setMediaVolume:volume];
}

static void MRYInstallVolumeHandler(void)
{
    MRYVolumeHUDController *controller = [MRYVolumeHUDController sharedInstance];
    if (controller.volumeHandler != nil)
        return;
    controller.volumeHandler = ^(float volume, int mode) {
        MRYApplyVolume(volume, mode);
    };
}

#pragma mark - Presentation

static void MRYPresentHUDView(SBVolumeHUDView *view)
{
    Class volumeClass = objc_getClass("SBVolumeHUDView");
    if (view == nil || volumeClass == nil || ![view isKindOfClass:volumeClass])
        return;

    MRYInstallVolumeHandler();

    float volume = view.progress;
    // While VolumeControl builds the view the progress can still be zero.
    // Fall back to the current media volume, then let -setProgress: correct
    // the display with the exact category value.
    if (volume <= 0.0001f) {
        float media = MRYMediaVolume();
        if (media > 0.0001f)
            volume = media;
    }

    NSLog(@"[Legacy13HUD] present volume=%.3f mode=%d", volume, view.mode);

    MRYVolumeHUDController *controller = [MRYVolumeHUDController sharedInstance];
    if ([controller isVisible]) {
        // -setProgress: already displayed and timed this interaction. Updating
        // in place avoids resetting the auto-hide timer or the slide-in.
        [controller updateVolume:volume];
    } else {
        [controller showVolume:volume mode:view.mode inWindow:nil];
    }
}

#pragma mark - Hooks

%hook SBHUDController

- (void)presentHUDView:(id)view
{
    Class volumeClass = objc_getClass("SBVolumeHUDView");
    if (gMRYEnabled && volumeClass && [view isKindOfClass:volumeClass]) {
        MRYPresentHUDView((SBVolumeHUDView *)view);
        // Deliberately do not call %orig: the legacy volume HUD must not show.
        return;
    }
    %orig;
}

- (void)presentHUDView:(id)view autoDismissWithDelay:(double)delay
{
    Class volumeClass = objc_getClass("SBVolumeHUDView");
    if (gMRYEnabled && volumeClass && [view isKindOfClass:volumeClass]) {
        MRYPresentHUDView((SBVolumeHUDView *)view);
        return;
    }
    %orig;
}

%end

%hook SBVolumeHUDView

// SpringBoard reuses the same SBVolumeHUDView and only calls -setProgress: on
// later volume changes.  This is what keeps the HUD live during button
// presses, including the automatic changes made by our drag/tap handler.
- (void)setProgress:(float)progress
{
    %orig;
    if (gMRYEnabled) {
        MRYInstallVolumeHandler();
        [[MRYVolumeHUDController sharedInstance] showVolume:progress
                                                      mode:self.mode
                                                  inWindow:nil];
    }
}

%end

%ctor
{
    %init;

    @autoreleasepool {
        MRYInstallVolumeHandler();
        NSLog(@"[Legacy13HUD] loaded (iOS 6 volume HUD)");
    }
}
