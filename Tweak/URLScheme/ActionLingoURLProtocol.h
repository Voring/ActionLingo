#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// 对外 URL Scheme，形如 actionlingo://translate。
static NSString *const kActionLingoURLScheme = @"actionlingo";

/// 判断 URL 是否使用 ActionLingo 的 scheme。
FOUNDATION_EXPORT BOOL ActionLingoURLIsActionLingoURL(NSURL *_Nullable URL);

NS_ASSUME_NONNULL_END
