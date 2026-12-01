#import "ATInsetLabel.h"

@implementation ATInsetLabel

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _contentInsets = UIEdgeInsetsZero;
    }
    return self;
}

- (void)drawTextInRect:(CGRect)rect {
    [super drawTextInRect:UIEdgeInsetsInsetRect(rect, self.contentInsets)];
}

- (CGSize)sizeThatFits:(CGSize)size {
    CGSize fit = [super sizeThatFits:CGSizeMake(size.width - self.contentInsets.left - self.contentInsets.right,
                                                 size.height - self.contentInsets.top - self.contentInsets.bottom)];
    fit.width += self.contentInsets.left + self.contentInsets.right;
    fit.height += self.contentInsets.top + self.contentInsets.bottom;
    return fit;
}

- (CGSize)intrinsicContentSize {
    CGSize fit = [super intrinsicContentSize];
    fit.width += self.contentInsets.left + self.contentInsets.right;
    fit.height += self.contentInsets.top + self.contentInsets.bottom;
    return fit;
}

@end
