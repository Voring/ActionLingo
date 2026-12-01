#import "ActionLingoURLHandler.h"
#import "ActionLingoURLProtocol.h"
#import "ATManager.h"

typedef NS_ENUM(NSInteger, ActionLingoURLAction) {
    ActionLingoURLActionUnknown = 0,
    ActionLingoURLActionTranslate,
    ActionLingoURLActionScreenshot,
    ActionLingoURLActionHide,
    ActionLingoURLActionToggle,
    ActionLingoURLActionSettings,
};

static NSString *ActionLingoActionName(NSURL *URL) {
    NSURLComponents *components = [NSURLComponents componentsWithURL:URL resolvingAgainstBaseURL:NO];
    NSString *host = [[components host] lowercaseString];
    if (host.length > 0) {
        return host;
    }
    NSString *path = [components path] ?: @"";
    NSCharacterSet *trim = [NSCharacterSet characterSetWithCharactersInString:@"/ "];
    NSString *trimmed = [path stringByTrimmingCharactersInSet:trim];
    NSRange slash = [trimmed rangeOfString:@"/"];
    if (slash.location != NSNotFound) {
        trimmed = [trimmed substringToIndex:slash.location];
    }
    return [trimmed lowercaseString];
}

static ActionLingoURLAction ActionLingoActionForName(NSString *name) {
    if (name.length == 0 || [name isEqualToString:@"show"] || [name isEqualToString:@"open"] ||
        [name isEqualToString:@"translate"]) {
        return ActionLingoURLActionTranslate;
    }
    if ([name isEqualToString:@"screenshot"]) {
        return ActionLingoURLActionScreenshot;
    }
    if ([name isEqualToString:@"hide"] || [name isEqualToString:@"close"] || [name isEqualToString:@"dismiss"]) {
        return ActionLingoURLActionHide;
    }
    if ([name isEqualToString:@"toggle"]) {
        return ActionLingoURLActionToggle;
    }
    if ([name isEqualToString:@"settings"] || [name isEqualToString:@"prefs"] ||
        [name isEqualToString:@"preferences"]) {
        return ActionLingoURLActionSettings;
    }
    return ActionLingoURLActionUnknown;
}

@interface ActionLingoURLHandler ()
- (void)finishWithResult:(ActionLingoURLResult)result error:(NSError *_Nullable)error completion:(nullable ActionLingoURLCompletion)completion;
@end

@implementation ActionLingoURLHandler

+ (instancetype)sharedHandler {
    static ActionLingoURLHandler *handler;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        handler = [[self alloc] init];
    });
    return handler;
}

- (BOOL)handleURL:(NSURL *)URL source:(NSString *)source completion:(ActionLingoURLCompletion)completion {
    if (!ActionLingoURLIsActionLingoURL(URL)) {
        return NO;
    }

    dispatch_block_t perform = ^{
        ActionLingoURLAction action = ActionLingoActionForName(ActionLingoActionName(URL));
        ATManager *manager = [ATManager sharedManager];
        BOOL success = YES;

        switch (action) {
            case ActionLingoURLActionTranslate:
                [manager captureAndTranslate];
                break;
            case ActionLingoURLActionScreenshot:
                [manager takeSystemScreenshot];
                break;
            case ActionLingoURLActionHide:
                [manager hideOverlay];
                break;
            case ActionLingoURLActionToggle:
                [manager toggleOverlay];
                break;
            case ActionLingoURLActionSettings:
                [manager openPreferences];
                break;
            case ActionLingoURLActionUnknown:
            default:
                success = NO;
                break;
        }

        [self finishWithResult:success ? ActionLingoURLResultSuccess : ActionLingoURLResultFailed
                         error:nil
                   completion:completion];
    };

    if ([NSThread isMainThread]) {
        perform();
    } else {
        dispatch_async(dispatch_get_main_queue(), perform);
    }
    return YES;
}

- (void)finishWithResult:(ActionLingoURLResult)result error:(NSError *)error completion:(ActionLingoURLCompletion)completion {
    if (!completion) {
        return;
    }
    if ([NSThread isMainThread]) {
        completion(result, error);
        return;
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        completion(result, error);
    });
}

@end

#pragma mark - C Entry Points

BOOL ActionLingoURLHandleURL(NSURL *URL, NSString *source) {
    return [[ActionLingoURLHandler sharedHandler] handleURL:URL source:source completion:nil];
}

BOOL ActionLingoURLInterceptOpenURL(NSURL *URL, void (^completion)(BOOL success)) {
    if (!ActionLingoURLIsActionLingoURL(URL)) {
        return NO;
    }
    [[ActionLingoURLHandler sharedHandler]
        handleURL:URL
          source:@"open-url"
      completion:^(ActionLingoURLResult result, NSError *_Nullable error) {
        if (completion) {
            completion(result == ActionLingoURLResultSuccess);
        }
      }];
    return YES;
}
