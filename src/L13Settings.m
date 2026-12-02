//
//  L13Settings.m
//  Legacy13HUD
//

#import "L13Settings.h"

static NSString * const kL13SettingsPath =
    @"/var/mobile/Library/Preferences/com.blxckfvde.legacy13hud.plist";

// Read the plist file directly as well as through CFPreferences: SpringBoard
// and Preferences are separate long-running processes, and the file is the
// value the settings pane just wrote.
static NSDictionary *L13SettingsFile(void)
{
    NSDictionary *dict = [NSDictionary dictionaryWithContentsOfFile:kL13SettingsPath];
    if ([dict isKindOfClass:[NSDictionary class]])
        return dict;
    return nil;
}

static BOOL L13ReadBool(NSString *key, NSDictionary *file, BOOL fallback)
{
    id value = [file objectForKey:key];
    if ([value isKindOfClass:[NSNumber class]])
        return [value boolValue];

    CFPropertyListRef raw = CFPreferencesCopyAppValue((CFStringRef)key,
                                                      (CFStringRef)L13SettingsDomain);
    if (raw != NULL) {
        id pref = (id)raw;
        BOOL result = fallback;
        if ([pref isKindOfClass:[NSNumber class]])
            result = [pref boolValue];
        CFRelease(raw);
        return result;
    }
    return fallback;
}

static int L13ReadInt(NSString *key, NSDictionary *file, int fallback)
{
    id value = [file objectForKey:key];
    if ([value isKindOfClass:[NSNumber class]])
        return [value intValue];

    CFPropertyListRef raw = CFPreferencesCopyAppValue((CFStringRef)key,
                                                      (CFStringRef)L13SettingsDomain);
    if (raw != NULL) {
        id pref = (id)raw;
        int result = fallback;
        if ([pref isKindOfClass:[NSNumber class]])
            result = [pref intValue];
        CFRelease(raw);
        return result;
    }
    return fallback;
}

@implementation L13Settings

@synthesize enabled = _enabled;
@synthesize theme = _theme;
@synthesize position = _position;
@synthesize showPercentage = _showPercentage;
@synthesize showOnLockScreen = _showOnLockScreen;
@synthesize showSilentPill = _showSilentPill;

+ (L13Settings *)sharedInstance
{
    static L13Settings *shared = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[L13Settings alloc] init];
    });
    return shared;
}

- (id)init
{
    self = [super init];
    if (self)
        [self reload];
    return self;
}

- (void)reload
{
    NSDictionary *file = L13SettingsFile();

    _enabled = L13ReadBool(@"Enabled", file, YES);

    int theme = L13ReadInt(@"Theme", file, L13ThemeLight);
    _theme = (theme == L13ThemeDark) ? L13ThemeDark : L13ThemeLight;

    int position = L13ReadInt(@"Position", file, L13PositionLeft);
    _position = (position == L13PositionRight) ? L13PositionRight : L13PositionLeft;

    _showPercentage = L13ReadBool(@"ShowPercentage", file, YES);
    _showOnLockScreen = L13ReadBool(@"ShowOnLockScreen", file, YES);
    _showSilentPill = L13ReadBool(@"ShowSilentPill", file, YES);
}

@end
