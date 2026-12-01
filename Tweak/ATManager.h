#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// 插件核心：负责截屏、调用图片翻译服务、管理翻译浮窗，并对外暴露 URL Scheme 可触发的动作。
@interface ATManager : NSObject

+ (instancetype)sharedManager;

/// 截取当前屏幕并发起全屏翻译。
- (void)captureAndTranslate;

/// 触发系统原生截图。
- (void)takeSystemScreenshot;

/// 显示翻译浮窗。
- (void)showOverlay;

/// 隐藏翻译浮窗。
- (void)hideOverlay;

/// 切换翻译浮窗显隐。
- (void)toggleOverlay;

/// 打开本插件的系统设置面板。
- (void)openPreferences;

@end

NS_ASSUME_NONNULL_END
