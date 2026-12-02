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
//  The ringer switch uses the same SBHUDController path with an
//  SBRingerHUDView, so both HUDs are intercepted here and rendered by
//  MRYVolumeHUDController. The stock views are never presented.
//

#import "L13Settings.h"
#import "MRYVolumeHUD.h"
#import <substrate.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <signal.h>
#import <unistd.h>

#pragma mark - Private iOS 6 interfaces

@interface SBHUDView : UIView
@property (nonatomic, assign) float progress;
@end

@interface SBVolumeHUDView : SBHUDView
@property (nonatomic, assign) int mode;
@end

@interface SBRingerHUDView : SBHUDView
@property (nonatomic, getter=isSilent) BOOL silent;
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
- (void)toggleMute;
@end

@interface AVSystemController : NSObject
+ (id)sharedAVSystemController;
- (BOOL)setVolumeTo:(float)volume forCategory:(id)category;
- (BOOL)getVolume:(float *)volume forCategory:(id)category;
@end

@interface SBAwayController : NSObject
+ (id)sharedAwayControllerIfExists;
- (BOOL)isLocked;
@end

@interface SBRingerHUDController : NSObject
+ (void)activate:(int)silent;
@end

@interface SBMediaController : NSObject
+ (id)sharedInstance;
- (BOOL)isRingerMuted;
@end

#pragma mark - Settings

static L13Settings *MRYSettings(void)
{
    L13Settings *settings = [L13Settings sharedInstance];
    [settings reload];
    return settings;
}

static BOOL MRYIsLocked(void)
{
    Class awayClass = objc_getClass("SBAwayController");
    if (awayClass && [awayClass respondsToSelector:@selector(sharedAwayControllerIfExists)]) {
        id away = [awayClass sharedAwayControllerIfExists];
        if (away && [away respondsToSelector:@selector(isLocked)])
            return [away isLocked];
    }

    UIApplication *app = [UIApplication sharedApplication];
    if ([app respondsToSelector:@selector(isLocked)])
        return [(id)app isLocked];

    return NO;
}

static BOOL MRYRingerMuted(void)
{
    Class mediaClass = objc_getClass("SBMediaController");
    if (mediaClass && [mediaClass respondsToSelector:@selector(sharedInstance)]) {
        id media = [mediaClass sharedInstance];
        if (media && [media respondsToSelector:@selector(isRingerMuted)])
            return [media isRingerMuted];
    }
    return NO;
}

// YES when the HUD is allowed to appear for a fresh hardware volume/ringer
// event. When this returns NO the event is handled by simply suppressing the
// stock HUD: the user turned the tweak off, or disabled the lock screen HUD.
static BOOL MRYHUDAllowed(void)
{
    L13Settings *settings = MRYSettings();
    if (!settings.enabled)
        return NO;
    if (!settings.showOnLockScreen && MRYIsLocked())
        return NO;
    return YES;
}

#pragma mark - Volume bridge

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

static void MRYToggleMute(void)
{
    id control = MRYVolumeControl();
    if (control && [control respondsToSelector:@selector(toggleMute)])
        [control toggleMute];
}

static void MRYInstallHandlers(void)
{
    MRYVolumeHUDController *controller = [MRYVolumeHUDController sharedInstance];

    if (controller.volumeHandler == nil) {
        controller.volumeHandler = ^(float volume, int mode) {
            MRYApplyVolume(volume, mode);
        };
    }
    if (controller.muteToggleHandler == nil) {
        controller.muteToggleHandler = ^{
            MRYToggleMute();
        };
    }
}

#pragma mark - Presentation

static void MRYPresentVolumeHUD(SBVolumeHUDView *view)
{
    MRYInstallHandlers();

    float volume = view.progress;
    // While VolumeControl builds the view the progress can still be zero.
    // Fall back to the current media volume, then let -setProgress: correct
    // the display with the exact category value.
    if (volume <= 0.0001f) {
        float media = MRYMediaVolume();
        if (media > 0.0001f)
            volume = media;
    }

    MRYVolumeHUDController *controller = [MRYVolumeHUDController sharedInstance];
    if ([controller isVisible]) {
        // -setProgress: already displayed and timed this interaction. Updating
        // in place avoids resetting the auto-hide timer or the slide-in.
        [controller updateVolume:volume];
    } else {
        [controller showVolume:volume mode:view.mode inWindow:nil];
    }
}

// Returns YES when this view was handled (shown or deliberately suppressed).
static BOOL MRYHandleRingerEvent(void)
{
    L13Settings *settings = MRYSettings();
    if (!settings.enabled || !settings.showSilentPill)
        return NO;
    if (!settings.showOnLockScreen && MRYIsLocked())
        return YES;

    MRYInstallHandlers();
    [[MRYVolumeHUDController sharedInstance] showMute:MRYRingerMuted() inWindow:nil];
    return YES;
}

static BOOL MRYHandleHUDView(id view)
{
    if (view == nil)
        return NO;

    Class ringerClass = objc_getClass("SBRingerHUDView");
    if (ringerClass && [view isKindOfClass:ringerClass])
        return MRYHandleRingerEvent();

    Class volumeClass = objc_getClass("SBVolumeHUDView");
    if (volumeClass && [view isKindOfClass:volumeClass]) {
        if (!MRYHUDAllowed())
            return YES;
        MRYPresentVolumeHUD((SBVolumeHUDView *)view);
        return YES;
    }

    return NO;
}

#pragma mark - Settings notifications

static void MRYSettingsChanged(CFNotificationCenterRef center,
                               void *observer,
                               CFStringRef name,
                               const void *object,
                               CFDictionaryRef userInfo)
{
    dispatch_async(dispatch_get_main_queue(), ^{
        L13Settings *settings = MRYSettings();
        MRYVolumeHUDController *controller = [MRYVolumeHUDController sharedInstance];

        if (!settings.enabled)
            [controller hideAnimated:YES];
        else
            [controller applySettingsIfVisible];
    });
}

static void MRYRespringNow(CFNotificationCenterRef center,
                           void *observer,
                           CFStringRef name,
                           const void *object,
                           CFDictionaryRef userInfo)
{
    // The preferences helper runs inside Preferences.app; telling SpringBoard
    // to kill itself is the respring. SpringBoard relaunches through launchd.
    kill(getpid(), SIGKILL);
}

#pragma mark - Hooks

%hook SBHUDController

- (void)presentHUDView:(id)view
{
    if (MRYHandleHUDView(view))
        return;
    %orig;
}

- (void)presentHUDView:(id)view autoDismissWithDelay:(double)delay
{
    if (MRYHandleHUDView(view))
        return;
    %orig;
}

%end

%hook SBRingerHUDController

// The ring/silent switch reaches this class directly on iOS 6. Intercept it
// before it gets a chance to build the stock SBRingerHUDView.
+ (void)activate:(int)silent
{
    if (MRYHandleRingerEvent())
        return;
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
    if (!MRYHUDAllowed())
        return;

    MRYInstallHandlers();
    [[MRYVolumeHUDController sharedInstance] showVolume:progress
                                                  mode:self.mode
                                              inWindow:nil];
}

%end

%ctor
{
    %init;

    @autoreleasepool {
        MRYSettings();

        CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(),
                                        NULL,
                                        MRYSettingsChanged,
                                        CFSTR(L13SettingsChangedNotification),
                                        NULL,
                                        CFNotificationSuspensionBehaviorDeliverImmediately);

        // Respring must keep working even when the tweak itself is disabled:
        // it is how the settings pane restarts SpringBoard.
        CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(),
                                        NULL,
                                        MRYRespringNow,
                                        CFSTR(L13RespringNotification),
                                        NULL,
                                        CFNotificationSuspensionBehaviorDeliverImmediately);

        NSLog(@"[Legacy13HUD] loaded (iOS 6 volume + ringer HUD)");
    }
}