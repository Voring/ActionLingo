#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// 偏好设置读写，对应系统设置里的 ActionLingo 面板。
@interface ATPreferences : NSObject

+ (instancetype)shared;

/// 插件总开关。
@property (nonatomic, readonly) BOOL enabled;
/// 是否允许把屏幕截图上传到翻译服务。
@property (nonatomic, readonly) BOOL uploadConsent;
/// 百度翻译开放平台 App ID。
@property (nonatomic, copy, readonly) NSString *appID;
/// 百度翻译开放平台 Secret Key。
@property (nonatomic, copy, readonly) NSString *secretKey;
/// 源语言（auto 表示自动检测）。
@property (nonatomic, copy, readonly) NSString *fromLanguage;
/// 目标语言。
@property (nonatomic, copy, readonly) NSString *toLanguage;

/// 立即把当前默认值写回磁盘。
- (void)synchronize;

@end

NS_ASSUME_NONNULL_END
