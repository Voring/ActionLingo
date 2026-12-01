#import "ActionLingoURLProtocol.h"

BOOL ActionLingoURLIsActionLingoURL(NSURL *URL) {
    if (![URL isKindOfClass:[NSURL class]]) {
        return NO;
    }
    NSString *scheme = [[URL scheme] lowercaseString];
    return [scheme isEqualToString:kActionLingoURLScheme];
}
