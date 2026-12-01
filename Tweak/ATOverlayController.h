#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// 翻译浮窗的内容控制器：负责展示截图、译文、加载与关闭按钮，并在原文/译文之间切换。
@interface ATOverlayController : UIViewController

/// 译文文案行。
@property (nonatomic, copy, nullable) NSArray<NSString *> *translationContent;
/// 翻译后的图片。
@property (nonatomic, strong, nullable) UIImage *translatedImage;
/// 原始截图。
@property (nonatomic, strong, nullable) UIImage *sourceImage;
/// 截图在屏幕上的坐标尺寸，用于对齐浮窗。
@property (nonatomic, assign) CGSize coordinateImageSize;
/// 当前浮窗是否可见。
@property (nonatomic, assign, getter=isTranslationVisible) BOOL translationVisible;

/// 展示翻译结果。
- (void)showTranslationContent:(nullable NSArray<NSString *> *)content
               translatedImage:(nullable UIImage *)translatedImage
                  sourceImage:(nullable UIImage *)sourceImage
              coordinateSize:(CGSize)coordinateSize;

/// 展示一条状态/错误提示。
- (void)showMessage:(NSString *)message;

/// 展示错误提示，并保留原始截图便于核对。
- (void)showMessage:(NSString *)message sourceImage:(nullable UIImage *)sourceImage;

/// 展示加载状态。
- (void)showLoadingWithImage:(nullable UIImage *)image;

/// 在原文与译文之间切换。
- (void)toggleTranslation;

/// 关闭浮窗。
- (void)dismissOverlay;

@end

NS_ASSUME_NONNULL_END
