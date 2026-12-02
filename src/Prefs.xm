//
//  Prefs.xm
//  Legacy13HUDPrefs
//
//  Small helper injected into Preferences.app. PreferenceLoader panes are
//  plist-only, so the red "Respring" row needs one selector and a little
//  styling that a plist cannot express on iOS 6.
//

#import "L13Settings.h"
#import <substrate.h>
#import <UIKit/UIKit.h>
#import <notify.h>

@interface PSSpecifier : NSObject
- (id)propertyForKey:(NSString *)key;
@end

@interface PSTableCell : UITableViewCell
- (id)specifier;
@end

@interface PSButtonCell : PSTableCell
@end

@interface PSListController : UIViewController
@end

#pragma mark - Button styling

static UIColor *L13RespringRed(void)
{
    return [UIColor colorWithRed:0.84f green:0.10f blue:0.12f alpha:1.0f];
}

// PSButtonCell on iOS 6 keeps its title in a UIButton (sometimes with a plain
// UILabel). Walk the subtree and force the red, centred look the pane asks
// for. Only cells tagged respringButton are touched.
static void L13StyleRespringSubviews(UIView *view)
{
    if ([view isKindOfClass:[UIButton class]]) {
        UIButton *button = (UIButton *)view;
        UIColor *red = L13RespringRed();
        [button setTitleColor:red forState:UIControlStateNormal];
        [button setTitleColor:red forState:UIControlStateHighlighted];
        [button setTitleColor:red forState:UIControlStateSelected];
        [button setTitleColor:[red colorWithAlphaComponent:0.6f]
                    forState:UIControlStateDisabled];
        button.titleLabel.textAlignment = NSTextAlignmentCenter;
    } else if ([view isKindOfClass:[UILabel class]]) {
        UILabel *label = (UILabel *)view;
        label.textColor = L13RespringRed();
        label.textAlignment = NSTextAlignmentCenter;
    }

    for (UIView *child in view.subviews)
        L13StyleRespringSubviews(child);
}

static BOOL L13IsRespringCell(id cell)
{
    if (![cell respondsToSelector:@selector(specifier)])
        return NO;

    id specifier = [cell specifier];
    if (![specifier respondsToSelector:@selector(propertyForKey:)])
        return NO;

    id flag = [specifier propertyForKey:@"respringButton"];
    return [flag respondsToSelector:@selector(boolValue)] && [flag boolValue];
}

%hook PSButtonCell

- (void)layoutSubviews
{
    %orig;

    if (!L13IsRespringCell(self))
        return;

    L13StyleRespringSubviews(self.contentView ? self.contentView : self);
}

%end

#pragma mark - Respring

%hook PSListController

// The pane gives this selector to its last PSButtonCell ("action"). Running in
// Preferences.app, it only has to wake the SpringBoard tweak, which owns the
// process that must be restarted.
%new
- (void)l13hudRespring:(id)specifier
{
    notify_post(L13RespringNotification);
}

%end
