//
//  MRYVolumeHUD.h
//  Legacy13HUD
//
//  A small vertical volume HUD in the style of iOS 13.
//  No bitmaps, no iOS 7+ visual effect classes, one view hierarchy.
//

#import <UIKit/UIKit.h>
#import "L13Settings.h"

@class MRYVolumeHUDView;
@class MRYSpeakerGlyphView;

@interface MRYVolumeHUDController : NSObject {
    MRYVolumeHUDView *_hudView;
    UIWindow *_hudWindow;
    UIWindow *_ownedWindow;
    NSTimer *_hideTimer;
    NSTimer *_collapseTimer;
    BOOL _visible;
    BOOL _expanded;
    BOOL _dragging;
    BOOL _onRight;
    BOOL _muteMode;
    BOOL _silent;
    float _volume;
    int _mode;
    float _dragStartVolume;
    float _lastSentVolume;
}

// Called while the user drags/taps the HUD. Implemented in Tweak.xm so the
// view code stays free of private SpringBoard classes.
@property (nonatomic, copy) void (^volumeHandler)(float volume, int mode);
@property (nonatomic, copy) void (^muteToggleHandler)(void);

+ (MRYVolumeHUDController *)sharedInstance;

- (void)showVolume:(float)volume mode:(int)mode inWindow:(UIWindow *)window;
- (void)showMute:(BOOL)silent inWindow:(UIWindow *)window;
- (void)updateVolume:(float)volume;
- (void)applySettingsIfVisible;
- (void)hideAnimated:(BOOL)animated;
- (BOOL)isVisible;
- (UIView *)hudView;
- (void)tearDown;

@end

@interface MRYVolumeHUDView : UIView {
    UIView *_containerView;
    UIView *_fillView;
    MRYSpeakerGlyphView *_glyphView;
    UILabel *_percentLabel;
    float _volume;
    BOOL _collapsed;
    BOOL _muteMode;
    BOOL _silent;
    int _theme;
    BOOL _showPercentage;
}

- (void)setVolume:(float)volume animated:(BOOL)animated;
- (void)setCollapsed:(BOOL)collapsed animated:(BOOL)animated;
- (void)setTheme:(int)theme;
- (void)setShowPercentage:(BOOL)show;
- (void)setMuteMode:(BOOL)mute silent:(BOOL)silent;

@end
