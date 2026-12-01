#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// 支持内边距的标签，用于在浮窗里排版译文/原文。
@interface ATInsetLabel : UILabel
@property (nonatomic, assign) UIEdgeInsets contentInsets;
@end

NS_ASSUME_NONNULL_END
