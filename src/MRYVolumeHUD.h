//
//  MRYVolumeHUD.h
//  Legacy13HUD
//
//  A small vertical volume HUD in the style of iOS 13.
//  No bitmaps, no iOS 7+ visual effect classes, one view hierarchy.
//

#import <UIKit/UIKit.h>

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
    float _volume;
    int _mode;
    float _dragStartVolume;
    float _lastSentVolume;
}

// Called while the user drags/taps the HUD. Implemented in Tweak.xm so the
// view code stays free of private SpringBoard classes.
@property (nonatomic, copy) void (^volumeHandler)(float volume, int mode);

+ (MRYVolumeHUDController *)sharedInstance;

- (void)showVolume:(float)volume mode:(int)mode inWindow:(UIWindow *)window;
- (void)updateVolume:(float)volume;
- (void)hideAnimated:(BOOL)animated;
- (BOOL)isVisible;
- (UIView *)hudView;
- (void)tearDown;

@end

@interface MRYVolumeHUDView : UIView {
    UIView *_containerView;
    UIView *_fillView;
    MRYSpeakerGlyphView *_glyphView;
    float _volume;
    BOOL _collapsed;
}

- (void)setVolume:(float)volume animated:(BOOL)animated;
- (void)setCollapsed:(BOOL)collapsed animated:(BOOL)animated;

@end
