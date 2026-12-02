//
//  L13Settings.h
//  Legacy13HUD
//
//  Preference domain shared by the SpringBoard tweak, the Preferences helper
//  and the PreferenceLoader pane.
//

#import <Foundation/Foundation.h>

#define L13SettingsDomain             @"com.blxckfvde.legacy13hud"
#define L13SettingsChangedNotification "com.blxckfvde.legacy13hud.settings.changed"
#define L13RespringNotification        "com.blxckfvde.legacy13hud.respring"

typedef enum {
    L13ThemeLight = 0,
    L13ThemeDark  = 1
} L13Theme;

typedef enum {
    L13PositionLeft  = 0,
    L13PositionRight = 1
} L13Position;

@interface L13Settings : NSObject {
    BOOL _enabled;
    int _theme;
    int _position;
    BOOL _showPercentage;
    BOOL _showOnLockScreen;
    BOOL _showSilentPill;
}

@property (nonatomic, assign) BOOL enabled;
@property (nonatomic, assign) int theme;
@property (nonatomic, assign) int position;
@property (nonatomic, assign) BOOL showPercentage;
@property (nonatomic, assign) BOOL showOnLockScreen;
@property (nonatomic, assign) BOOL showSilentPill;

+ (L13Settings *)sharedInstance;
- (void)reload;

@end
