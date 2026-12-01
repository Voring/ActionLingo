#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, ActionLingoURLResult) {
    ActionLingoURLResultFailed = 0,
    ActionLingoURLResultSuccess = 1,
};

typedef void (^ActionLingoURLCompletion)(ActionLingoURLResult result, NSError *_Nullable error);

/// 解析并执行 actionlingo:// URL，把动作转发给 ATManager。
@interface ActionLingoURLHandler : NSObject

+ (instancetype)sharedHandler;

/// @return URL 是否使用 ActionLingo scheme；返回 NO 时调用方应继续走原有逻辑。
- (BOOL)handleURL:(NSURL *)URL
           source:(nullable NSString *)source
       completion:(nullable ActionLingoURLCompletion)completion;

@end

/// 进程内直接调用入口。
FOUNDATION_EXPORT BOOL ActionLingoURLHandleURL(NSURL *URL, NSString *_Nullable source);

/// openURL 拦截入口。
FOUNDATION_EXPORT BOOL ActionLingoURLInterceptOpenURL(NSURL *_Nullable URL,
                                                       void (^_Nullable completion)(BOOL success));

NS_ASSUME_NONNULL_END
