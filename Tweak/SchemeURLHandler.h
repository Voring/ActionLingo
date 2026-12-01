#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

static NSString *const kActionLingoURLScheme = @"actionlingo";

typedef void (^ActionLingoURLOpenCompletion)(BOOL success);

/// 是否为 ActionLingo 自身的 URL Scheme。
FOUNDATION_EXPORT BOOL ActionLingoURLIsActionLingoURL(NSURL *_Nullable URL);

/// 命中 scheme 时调用原版 ATManager 触发翻译。
/// @return 命中本 scheme 返回 YES；否则 NO。
FOUNDATION_EXPORT BOOL ActionLingoURLHandleTranslate(NSURL *_Nullable URL);

/// openURL 拦截入口：命中 scheme 时执行翻译并回传 completion。
FOUNDATION_EXPORT BOOL ActionLingoURLInterceptOpenURL(NSURL *_Nullable URL,
                                                       ActionLingoURLOpenCompletion _Nullable completion);

/// 诊断日志（写入 /var/mobile/Documents/ActionLingoHook.log）。
FOUNDATION_EXPORT void ALLog(NSString *format, ...) NS_FORMAT_FUNCTION(1, 2);

NS_ASSUME_NONNULL_END
