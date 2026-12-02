//
//  MRYVolumeHUD.m
//  Legacy13HUD
//
//  Manual reference counting. iOS 6.0 deployment target, armv7.
//

#import "MRYVolumeHUD.h"
#import <QuartzCore/QuartzCore.h>
#import <math.h>

#pragma mark - Geometry

#define kMRYExpandedWidth   50.0f
#define kMRYCollapsedWidth  12.0f
#define kMRYXPadding        15.0f
#define kMRYHeightMultiplier 0.22f
#define kMRYYMultiplier      0.22f
#define kMRYExpandedRadius   17.0f
#define kMRYShowDuration     0.20
#define kMRYCollapseDuration 0.30
#define kMRYHideDelay        1.50
#define kMRYCollapseDelay    1.00

@interface UIApplication (MRYSpringBoardOrientation)
- (UIInterfaceOrientation)activeInterfaceOrientation;
@end

static UIInterfaceOrientation MRYCurrentOrientation(void)
{
    UIApplication *app = [UIApplication sharedApplication];
    if ([app respondsToSelector:@selector(activeInterfaceOrientation)])
        return [app activeInterfaceOrientation];
    return [app statusBarOrientation];
}

static CGSize MRYScreenSize(void)
{
    return [[UIScreen mainScreen] bounds].size;
}

static CGRect MRYExpandedFrame(void)
{
    CGSize screen = MRYScreenSize();
    UIInterfaceOrientation orientation = MRYCurrentOrientation();
    BOOL landscape = UIInterfaceOrientationIsLandscape(orientation);
    CGFloat width = kMRYExpandedWidth;
    CGFloat height;
    CGFloat x = kMRYXPadding;
    CGFloat y;

    if (!landscape) {
        height = roundf(screen.height * kMRYHeightMultiplier);
        y = (screen.height * kMRYYMultiplier) - (height / 2.0f);
    } else {
        CGFloat shortSide = MIN(screen.width, screen.height);
        CGFloat longSide = MAX(screen.width, screen.height);
        height = roundf(shortSide / 3.0f);
        y = (shortSide - height) / 2.0f;
        if (orientation == UIInterfaceOrientationLandscapeRight)
            x = longSide - width - kMRYXPadding;
    }

    if (((int)height % 2) != 0)
        height += 1.0f;

    return CGRectMake(x, y, width, height);
}

static CGRect MRYCollapsedFrame(void)
{
    CGRect frame = MRYExpandedFrame();
    frame.size.width = kMRYCollapsedWidth;
    return frame;
}

static CGRect MRYStartFrameForWidth(CGFloat width)
{
    CGRect frame = MRYExpandedFrame();
    frame.size.width = width;
    CGSize screen = MRYScreenSize();
    if (MRYCurrentOrientation() == UIInterfaceOrientationLandscapeRight)
        frame.origin.x = MAX(screen.width, screen.height) + width;
    else
        frame.origin.x = -width;
    return frame;
}

static CGRect MRYStartFrame(void)
{
    return MRYStartFrameForWidth(kMRYExpandedWidth);
}

// Screen coordinates (what MRYExpandedFrame returns) are not always the same
// as the overlay window's coordinates: a UIWindow that rotates has its own
// bounds and transform. Convert through the window so the HUD stays on screen
// in landscape as well as portrait.
static CGRect MRYFrameForWindow(CGRect screenFrame, UIWindow *window, BOOL clampX)
{
    if (window == nil)
        return screenFrame;

    CGRect frame = [window convertRect:screenFrame fromWindow:nil];
    CGRect bounds = [window bounds];

    if (frame.size.width > bounds.size.width)
        frame.size.width = bounds.size.width;
    if (frame.size.height > bounds.size.height)
        frame.size.height = bounds.size.height;

    if (clampX) {
        if (frame.origin.x < 0.0f)
            frame.origin.x = 0.0f;
        if (frame.origin.x + frame.size.width > bounds.size.width)
            frame.origin.x = bounds.size.width - frame.size.width;
    }

    if (frame.origin.y < 0.0f)
        frame.origin.y = 0.0f;
    if (frame.origin.y + frame.size.height > bounds.size.height)
        frame.origin.y = bounds.size.height - frame.size.height;

    return frame;
}

static float MRYClampVolume(float volume)
{
    if (!(volume >= 0.0f))
        return 0.0f;
    if (volume > 1.0f)
        return 1.0f;
    return volume;
}

#pragma mark - Speaker glyph

@interface MRYSpeakerGlyphView : UIView {
    UIColor *_glyphColor;
    BOOL _muted;
}
@property (nonatomic, retain) UIColor *glyphColor;
@property (nonatomic, assign) BOOL muted;
@end

@implementation MRYSpeakerGlyphView

- (id)initWithFrame:(CGRect)frame
{
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor clearColor];
        self.opaque = NO;
        self.contentMode = UIViewContentModeRedraw;
        self.userInteractionEnabled = NO;
        _glyphColor = [[UIColor colorWithWhite:1.0f alpha:0.95f] retain];
    }
    return self;
}

- (void)dealloc
{
    [_glyphColor release];
    [super dealloc];
}

- (void)setGlyphColor:(UIColor *)glyphColor
{
    if (_glyphColor == glyphColor)
        return;
    [_glyphColor release];
    _glyphColor = [glyphColor retain];
    [self setNeedsDisplay];
}

- (UIColor *)glyphColor
{
    return _glyphColor;
}

- (void)setMuted:(BOOL)muted
{
    if (_muted == muted)
        return;
    _muted = muted;
    [self setNeedsDisplay];
}

- (BOOL)muted
{
    return _muted;
}

- (void)drawRect:(CGRect)rect
{
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    if (w < 1.0f || h < 1.0f)
        return;

    // Speaker body: a small box with a cone. Drawn on a 22 pt grid, scaled.
    UIBezierPath *body = [UIBezierPath bezierPath];
    [body moveToPoint:CGPointMake(w * 0.06f, h * 0.35f)];
    [body addLineToPoint:CGPointMake(w * 0.28f, h * 0.35f)];
    [body addLineToPoint:CGPointMake(w * 0.52f, h * 0.13f)];
    [body addLineToPoint:CGPointMake(w * 0.52f, h * 0.87f)];
    [body addLineToPoint:CGPointMake(w * 0.28f, h * 0.65f)];
    [body addLineToPoint:CGPointMake(w * 0.06f, h * 0.65f)];
    [body closePath];

    [_glyphColor setFill];
    [body fill];

    // Two sound waves, made from arcs so they stay sharp at 320x480.
    CGFloat lineWidth = MAX(1.0f, w * 0.065f);
    CGPoint center = CGPointMake(w * 0.53f, h * 0.50f);

    UIBezierPath *inner = [UIBezierPath bezierPathWithArcCenter:center
                                                         radius:w * 0.20f
                                                     startAngle:(-M_PI / 4.0f)
                                                       endAngle:(M_PI / 4.0f)
                                                      clockwise:YES];
    inner.lineWidth = lineWidth;
    inner.lineCapStyle = kCGLineCapRound;
    [_glyphColor setStroke];
    [inner stroke];

    UIBezierPath *outer = [UIBezierPath bezierPathWithArcCenter:center
                                                         radius:w * 0.35f
                                                     startAngle:(-M_PI / 4.0f)
                                                       endAngle:(M_PI / 4.0f)
                                                      clockwise:YES];
    outer.lineWidth = lineWidth;
    outer.lineCapStyle = kCGLineCapRound;
    [outer stroke];

    if (_muted) {
        UIBezierPath *slash = [UIBezierPath bezierPath];
        [slash moveToPoint:CGPointMake(w * 0.64f, h * 0.28f)];
        [slash addLineToPoint:CGPointMake(w * 0.94f, h * 0.72f)];
        slash.lineWidth = MAX(1.4f, w * 0.075f);
        slash.lineCapStyle = kCGLineCapRound;
        [slash stroke];
    }
}

@end

#pragma mark - HUD view

@interface MRYVolumeHUDView (Private)
- (void)layoutForVolume;
- (void)applyCornerRadius:(CGFloat)radius;
@end

@implementation MRYVolumeHUDView

- (id)initWithFrame:(CGRect)frame
{
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor clearColor];
        self.opaque = NO;
        self.userInteractionEnabled = YES;
        self.autoresizingMask = UIViewAutoresizingNone;

        _containerView = [[UIView alloc] initWithFrame:self.bounds];
        _containerView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        _containerView.clipsToBounds = YES;
        _containerView.userInteractionEnabled = YES;
        // iOS 6 has no UIVisualEffectView. A light translucent surface is the
        // closest cheap match for the iOS 13 light material, and it costs no
        // extra backdrop snapshot memory.
        _containerView.backgroundColor = [UIColor colorWithWhite:0.96f alpha:0.72f];
        _containerView.layer.borderWidth = 0.5f;
        _containerView.layer.borderColor = [UIColor colorWithWhite:1.0f alpha:0.35f].CGColor;
        [self addSubview:_containerView];

        _fillView = [[UIView alloc] initWithFrame:CGRectZero];
        _fillView.backgroundColor = [UIColor colorWithWhite:1.0f alpha:0.93f];
        _fillView.userInteractionEnabled = NO;
        [_containerView addSubview:_fillView];

        _glyphView = [[MRYSpeakerGlyphView alloc] initWithFrame:CGRectZero];
        [_containerView addSubview:_glyphView];

        self.layer.shadowColor = [UIColor blackColor].CGColor;
        self.layer.shadowOpacity = 0.18f;
        self.layer.shadowRadius = 6.0f;
        self.layer.shadowOffset = CGSizeMake(0.0f, 2.0f);
        self.layer.masksToBounds = NO;

        _volume = 0.0f;
        _collapsed = NO;
        [self applyCornerRadius:kMRYExpandedRadius];
        [self layoutForVolume];
    }
    return self;
}

- (void)dealloc
{
    [_containerView release];
    [_fillView release];
    [_glyphView release];
    [super dealloc];
}

// Keep the container in step with the outer frame immediately. When this is
// called from inside a UIView animation block, the container (and the fill
// and glyph frames it lays out) animates together with the pill instead of
// snapping at the end of the collapse animation.
- (void)setFrame:(CGRect)frame
{
    [super setFrame:frame];
    if (_containerView != nil) {
        _containerView.frame = CGRectMake(0.0f, 0.0f, frame.size.width, frame.size.height);
        [self layoutForVolume];
    }
}

- (void)layoutSubviews
{
    [super layoutSubviews];
    _containerView.frame = self.bounds;
    [self layoutForVolume];
}

- (void)applyCornerRadius:(CGFloat)radius
{
    _containerView.layer.cornerRadius = radius;
    self.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:self.bounds
                                                       cornerRadius:radius].CGPath;
}

- (void)layoutForVolume
{
    CGRect bounds = _containerView.bounds;
    CGFloat w = bounds.size.width;
    CGFloat h = bounds.size.height;
    if (w < 1.0f || h < 1.0f)
        return;

    CGFloat fillHeight = floorf((h * _volume) + 0.5f);
    if (_volume <= 0.001f)
        fillHeight = 0.0f;
    if (fillHeight < 0.0f)
        fillHeight = 0.0f;
    if (fillHeight > h)
        fillHeight = h;

    _fillView.frame = CGRectMake(0.0f, h - fillHeight, w, fillHeight);

    CGFloat glyphSize = MIN(22.0f, MAX(10.0f, w - 8.0f));
    _glyphView.frame = CGRectMake(floorf((w - glyphSize) / 2.0f),
                                  h - glyphSize - 7.0f,
                                  glyphSize,
                                  glyphSize);
    _glyphView.hidden = _collapsed;
    _glyphView.alpha = _collapsed ? 0.0f : 1.0f;
    [_glyphView setMuted:(_volume <= 0.001f)];

    // The container is light and the fill is white, so a dark glyph stays
    // readable both on the empty pill and on top of the white fill.
    [_glyphView setGlyphColor:[UIColor colorWithWhite:0.16f alpha:0.92f]];
}

- (void)setVolume:(float)volume animated:(BOOL)animated
{
    volume = MRYClampVolume(volume);
    if (fabsf(volume - _volume) < 0.001f) {
        _volume = volume;
        [self layoutForVolume];
        return;
    }
    _volume = volume;

    if (animated) {
        [UIView animateWithDuration:0.12
                              delay:0.0
                            options:(UIViewAnimationOptionBeginFromCurrentState |
                                     UIViewAnimationOptionCurveEaseOut |
                                     UIViewAnimationOptionAllowUserInteraction)
                         animations:^{
                             [self layoutForVolume];
                         }
                         completion:nil];
    } else {
        [self layoutForVolume];
    }
}

- (void)setCollapsed:(BOOL)collapsed animated:(BOOL)animated
{
    _collapsed = collapsed;
    CGFloat radius = collapsed ? (kMRYCollapsedWidth / 2.0f) : kMRYExpandedRadius;

    if (animated) {
        [UIView animateWithDuration:kMRYCollapseDuration
                              delay:0.0
                            options:(UIViewAnimationOptionBeginFromCurrentState |
                                     UIViewAnimationOptionCurveEaseOut |
                                     UIViewAnimationOptionAllowUserInteraction)
                         animations:^{
                             [self applyCornerRadius:radius];
                             [self layoutForVolume];
                         }
                         completion:nil];
    } else {
        [self applyCornerRadius:radius];
        [self layoutForVolume];
    }
}

@end

#pragma mark - Fallback window

// Dedicated touch-transparent overlay window. The HUD gets its own window so
// it can sit above apps and the lock screen without touching SBHUDWindow or
// the system HUD's hit testing. Touches outside the HUD fall through.
@interface MRYVolumeHUDWindow : UIWindow
@end

@implementation MRYVolumeHUDWindow

- (id)initWithFrame:(CGRect)frame
{
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor clearColor];
        self.opaque = NO;
        // Above the status bar and alerts, like the system HUD overlay. The
        // window itself is touch-transparent (see hitTest:) so apps and
        // SpringBoard keep receiving every touch outside the HUD.
        self.windowLevel = UIWindowLevelStatusBar + 100.0f;
        self.hidden = NO;
    }
    return self;
}

- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event
{
    UIView *hud = [[MRYVolumeHUDController sharedInstance] hudView];
    if (hud && hud.window == self) {
        CGPoint p = [hud convertPoint:point fromView:self];
        if ([hud pointInside:p withEvent:event])
            return [hud hitTest:p withEvent:event];
    }
    return nil;
}

@end

#pragma mark - Controller

@interface MRYVolumeHUDController (Private)
- (void)showVolumeOnMainThread:(NSArray *)arguments;
- (void)updateVolumeOnMainThread:(NSNumber *)volume;
- (void)scheduleAutoHide;
- (void)invalidateTimers;
- (void)handlePan:(UIPanGestureRecognizer *)recognizer;
- (void)handleTap:(UITapGestureRecognizer *)recognizer;
- (void)sendVolumeFromUI:(float)volume;
- (void)expandAnimated:(BOOL)animated;
- (void)collapseAnimated:(BOOL)animated;
@end

@implementation MRYVolumeHUDController

@synthesize volumeHandler = _volumeHandler;

+ (MRYVolumeHUDController *)sharedInstance
{
    static MRYVolumeHUDController *shared = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[MRYVolumeHUDController alloc] init];
    });
    return shared;
}

- (id)init
{
    self = [super init];
    if (self) {
        _volume = 0.0f;
        _lastSentVolume = -1.0f;
        _mode = 0;
    }
    return self;
}

- (void)dealloc
{
    [self invalidateTimers];
    [_volumeHandler release];
    [_hudView release];
    [_ownedWindow release];
    [super dealloc];
}

- (UIView *)hudView
{
    return _hudView;
}

- (BOOL)isVisible
{
    return _visible && _hudView != nil && !_hudView.hidden;
}

- (UIWindow *)windowForWindow:(UIWindow *)window
{
    if (window != nil) {
        if (_ownedWindow != nil)
            _ownedWindow.hidden = YES;
        return window;
    }

    if (_ownedWindow == nil) {
        _ownedWindow = [[MRYVolumeHUDWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
    }
    _ownedWindow.frame = [[UIScreen mainScreen] bounds];
    _ownedWindow.hidden = NO;
    return _ownedWindow;
}

- (void)installGestureRecognizers
{
    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self
                                                                         action:@selector(handlePan:)];
    [_hudView addGestureRecognizer:pan];
    [pan release];

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self
                                                                         action:@selector(handleTap:)];
    [tap requireGestureRecognizerToFail:pan];
    [_hudView addGestureRecognizer:tap];
    [tap release];
}

- (void)showVolume:(float)volume mode:(int)mode inWindow:(UIWindow *)window
{
    if (![NSThread isMainThread]) {
        [self performSelectorOnMainThread:@selector(showVolumeOnMainThread:)
                              withObject:[NSArray arrayWithObjects:
                                          [NSNumber numberWithFloat:volume],
                                          [NSNumber numberWithInt:mode],
                                          [NSValue valueWithPointer:window], nil]
                           waitUntilDone:NO];
        return;
    }

    if (_hudView == nil) {
        _hudView = [[MRYVolumeHUDView alloc] initWithFrame:CGRectZero];
        [self installGestureRecognizers];
    }

    _volume = MRYClampVolume(volume);
    _mode = mode;

    UIWindow *target = [self windowForWindow:window];
    if (_hudWindow != target) {
        [_hudView removeFromSuperview];
        _hudWindow = target;
    }
    if (_hudView.superview != target)
        [target addSubview:_hudView];
    target.hidden = NO;
    [target bringSubviewToFront:_hudView];

    [_hudView setVolume:_volume animated:NO];

    CGRect startFrame = MRYFrameForWindow(MRYStartFrame(), target, NO);
    CGRect expandedFrame = MRYFrameForWindow(MRYExpandedFrame(), target, YES);

    if (!_visible) {
        _visible = YES;
        _expanded = YES;
        _lastSentVolume = _volume;
        _hudView.hidden = NO;
        _hudView.frame = startFrame;
        [_hudView setCollapsed:NO animated:NO];
        [UIView animateWithDuration:kMRYShowDuration
                              delay:0.0
                            options:(UIViewAnimationOptionBeginFromCurrentState |
                                     UIViewAnimationOptionCurveEaseOut |
                                     UIViewAnimationOptionAllowUserInteraction)
                         animations:^{
                             _hudView.frame = expandedFrame;
                         }
                         completion:nil];
    } else if (!_expanded && !_dragging) {
        // A new hardware volume press after the HUD collapsed should expand
        // it again, the way a fresh volume interaction does.
        [self expandAnimated:YES];
    }
    // If it is already expanded, leave the frame alone. Setting it again while
    // the slide-in animation is running would cut that animation short.

    [self scheduleAutoHide];
}

- (void)showVolumeOnMainThread:(NSArray *)arguments
{
    float volume = [[arguments objectAtIndex:0] floatValue];
    int mode = [[arguments objectAtIndex:1] intValue];
    UIWindow *window = (UIWindow *)[[arguments objectAtIndex:2] pointerValue];
    [self showVolume:volume mode:mode inWindow:window];
}

- (void)updateVolume:(float)volume
{
    if (![NSThread isMainThread]) {
        [self performSelectorOnMainThread:@selector(updateVolumeOnMainThread:)
                              withObject:[NSNumber numberWithFloat:volume]
                           waitUntilDone:NO];
        return;
    }
    if (![self isVisible])
        return;
    _volume = MRYClampVolume(volume);
    [_hudView setVolume:_volume animated:YES];
}

- (void)updateVolumeOnMainThread:(NSNumber *)volume
{
    [self updateVolume:[volume floatValue]];
}

- (void)invalidateTimers
{
    if (_hideTimer != nil) {
        [_hideTimer invalidate];
        [_hideTimer release];
        _hideTimer = nil;
    }
    if (_collapseTimer != nil) {
        [_collapseTimer invalidate];
        [_collapseTimer release];
        _collapseTimer = nil;
    }
}

- (void)scheduleAutoHide
{
    if (_hideTimer != nil) {
        [_hideTimer invalidate];
        [_hideTimer release];
        _hideTimer = nil;
    }

    // Do not run the hide timer while a finger is on the HUD. The drag end
    // handler schedules it again.
    if (_dragging)
        return;

    _hideTimer = [[NSTimer scheduledTimerWithTimeInterval:kMRYHideDelay
                                                   target:self
                                                 selector:@selector(autoHideTimerFired:)
                                                 userInfo:nil
                                                  repeats:NO] retain];

    if (!_dragging && _expanded && _collapseTimer == nil) {
        _collapseTimer = [[NSTimer scheduledTimerWithTimeInterval:kMRYCollapseDelay
                                                           target:self
                                                         selector:@selector(autoCollapseTimerFired:)
                                                         userInfo:nil
                                                          repeats:NO] retain];
    }
}

- (void)autoHideTimerFired:(NSTimer *)timer
{
    if (timer == _hideTimer) {
        [_hideTimer release];
        _hideTimer = nil;
    }
    [self hideAnimated:YES];
}

- (void)autoCollapseTimerFired:(NSTimer *)timer
{
    if (timer == _collapseTimer) {
        [_collapseTimer release];
        _collapseTimer = nil;
    }
    [self collapseAnimated:YES];
}

- (void)hideAnimated:(BOOL)animated
{
    if (![self isVisible])
        return;

    _visible = NO;
    _dragging = NO;
    [self invalidateTimers];

    CGRect hiddenFrame = MRYFrameForWindow(MRYStartFrameForWidth(_hudView.bounds.size.width),
                                           _hudView.window, NO);

    if (animated) {
        [UIView animateWithDuration:kMRYShowDuration
                              delay:0.0
                            options:(UIViewAnimationOptionBeginFromCurrentState |
                                     UIViewAnimationOptionCurveEaseInOut)
                         animations:^{
                             _hudView.frame = hiddenFrame;
                         }
                         completion:^(BOOL finished) {
                             if (!_visible) {
                                 _hudView.hidden = YES;
                                 if (_ownedWindow != nil)
                                     _ownedWindow.hidden = YES;
                             }
                         }];
    } else {
        _hudView.hidden = YES;
        _hudView.frame = hiddenFrame;
        if (_ownedWindow != nil)
            _ownedWindow.hidden = YES;
    }
}

- (void)expandAnimated:(BOOL)animated
{
    if (_expanded)
        return;
    _expanded = YES;
    if (_collapseTimer != nil) {
        [_collapseTimer invalidate];
        [_collapseTimer release];
        _collapseTimer = nil;
    }

    CGRect frame = MRYFrameForWindow(MRYExpandedFrame(), _hudView.window, YES);

    if (animated) {
        [UIView animateWithDuration:kMRYShowDuration
                              delay:0.0
                            options:(UIViewAnimationOptionBeginFromCurrentState |
                                     UIViewAnimationOptionCurveEaseOut |
                                     UIViewAnimationOptionAllowUserInteraction)
                         animations:^{
                             _hudView.frame = frame;
                             [_hudView setCollapsed:NO animated:NO];
                         }
                         completion:nil];
    } else {
        _hudView.frame = frame;
        [_hudView setCollapsed:NO animated:NO];
    }
}

- (void)collapseAnimated:(BOOL)animated
{
    if (!_expanded)
        return;
    _expanded = NO;
    if (_collapseTimer != nil) {
        [_collapseTimer invalidate];
        [_collapseTimer release];
        _collapseTimer = nil;
    }

    CGRect frame = MRYFrameForWindow(MRYCollapsedFrame(), _hudView.window, YES);

    if (animated) {
        [UIView animateWithDuration:kMRYCollapseDuration
                              delay:0.0
                            options:(UIViewAnimationOptionBeginFromCurrentState |
                                     UIViewAnimationOptionCurveEaseOut |
                                     UIViewAnimationOptionAllowUserInteraction)
                         animations:^{
                             _hudView.frame = frame;
                             [_hudView setCollapsed:YES animated:NO];
                         }
                         completion:nil];
    } else {
        _hudView.frame = frame;
        [_hudView setCollapsed:YES animated:NO];
    }
}

- (void)sendVolumeFromUI:(float)volume
{
    volume = MRYClampVolume(volume);
    _volume = volume;
    [_hudView setVolume:volume animated:NO];

    if (fabsf(volume - _lastSentVolume) >= 0.004f) {
        _lastSentVolume = volume;
        if (self.volumeHandler != nil)
            self.volumeHandler(volume, _mode);
    }
}

- (void)handlePan:(UIPanGestureRecognizer *)recognizer
{
    if (recognizer.state == UIGestureRecognizerStateBegan) {
        _dragging = YES;
        [self invalidateTimers];
        _dragStartVolume = _volume;
        _lastSentVolume = _volume;
        [self expandAnimated:YES];
    } else if (recognizer.state == UIGestureRecognizerStateChanged) {
        CGFloat height = _hudView.bounds.size.height;
        if (height < 1.0f)
            return;
        CGPoint translation = [recognizer translationInView:_hudView];
        [self sendVolumeFromUI:(_dragStartVolume - (float)(translation.y / height))];
    } else if (recognizer.state == UIGestureRecognizerStateEnded ||
               recognizer.state == UIGestureRecognizerStateCancelled) {
        _dragging = NO;
        [self collapseAnimated:YES];
        [self scheduleAutoHide];
    }
}

- (void)handleTap:(UITapGestureRecognizer *)recognizer
{
    CGFloat height = _hudView.bounds.size.height;
    if (height < 1.0f)
        return;
    CGPoint point = [recognizer locationInView:_hudView];
    float volume = (float)((height - point.y) / height);
    [self expandAnimated:YES];
    [self sendVolumeFromUI:volume];
    [self scheduleAutoHide];
}

- (void)tearDown
{
    [self invalidateTimers];
    [_hudView removeFromSuperview];
    [_hudView release];
    _hudView = nil;
    [_ownedWindow release];
    _ownedWindow = nil;
    _hudWindow = nil;
    _visible = NO;
    _expanded = NO;
    _dragging = NO;
}

@end
