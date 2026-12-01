#import "ATPreferences.h"

static NSString *const kATPreferencesSuiteName = @"com.eason.yikeyprefs";

@interface ATPreferences ()
@property (nonatomic, strong) NSUserDefaults *defaults;
@end

@implementation ATPreferences

+ (instancetype)shared {
    static ATPreferences *instance;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[self alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _defaults = [[NSUserDefaults alloc] initWithSuiteName:kATPreferencesSuiteName];
        [_defaults registerDefaults:@{
            @"enabled" : @(NO),
            @"uploadConsent" : @(NO),
            @"appID" : @"",
            @"secretKey" : @"",
            @"fromLanguage" : @"auto",
            @"toLanguage" : @"zh",
        }];
    }
    return self;
}

- (BOOL)enabled {
    return [self.defaults boolForKey:@"enabled"];
}

- (BOOL)uploadConsent {
    return [self.defaults boolForKey:@"uploadConsent"];
}

- (NSString *)appID {
    return [self.defaults stringForKey:@"appID"] ?: @"";
}

- (NSString *)secretKey {
    return [self.defaults stringForKey:@"secretKey"] ?: @"";
}

- (NSString *)fromLanguage {
    return [self.defaults stringForKey:@"fromLanguage"] ?: @"auto";
}

- (NSString *)toLanguage {
    return [self.defaults stringForKey:@"toLanguage"] ?: @"zh";
}

- (void)synchronize {
    [self.defaults synchronize];
}

@end
