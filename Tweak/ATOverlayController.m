#import "ATOverlayController.h"
#import "ATInsetLabel.h"

/// 穿透视图：空白区域 hitTest 返回 nil，触摸事件继续传给下层应用窗口；
/// 只有按钮、图片等真正命中的控件才接收触摸。
@interface ATPassthroughView : UIView
@end

@implementation ATPassthroughView

- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *hit = [super hitTest:point withEvent:event];
    return hit == self ? nil : hit;
}

@end

@interface ATOverlayController ()
@property (nonatomic, strong) UIView *messageContainer;
@property (nonatomic, strong) ATInsetLabel *messageLabel;
@property (nonatomic, strong) UIView *loadingContainer;
@property (nonatomic, strong) ATInsetLabel *loadingLabel;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@property (nonatomic, strong) UIButton *closeButton;
@property (nonatomic, strong) UIImageView *imageView;
@property (nonatomic, strong) NSMutableArray<UILabel *> *contentLabels;
@property (nonatomic, assign) BOOL showingTranslated;
@property (nonatomic, assign) CGRect lastOverlayBounds;
@property (nonatomic, assign) NSInteger renderedLabelCount;
@end

@implementation ATOverlayController

- (void)loadView {
    self.view = [[ATPassthroughView alloc] initWithFrame:[UIScreen mainScreen].bounds];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    // 根视图保持透明：空白区域由穿透视图放行，只有命中的控件才接收触摸。
    self.view.backgroundColor = [UIColor clearColor];
    self.view.userInteractionEnabled = YES;

    [self buildSubviews];
    [self rebuildTranslationOverlay];
}

- (void)buildSubviews {
    _contentLabels = [NSMutableArray array];

    _messageContainer = [[UIView alloc] init];
    _messageContainer.translatesAutoresizingMaskIntoConstraints = NO;
    _messageContainer.userInteractionEnabled = NO;
    _messageContainer.backgroundColor = [UIColor colorWithWhite:0 alpha:0.35];
    _messageContainer.layer.cornerRadius = 10;
    [self.view addSubview:_messageContainer];

    _messageLabel = [[ATInsetLabel alloc] init];
    _messageLabel.contentInsets = UIEdgeInsetsMake(8, 12, 8, 12);
    _messageLabel.numberOfLines = 0;
    _messageLabel.textColor = [UIColor whiteColor];
    _messageLabel.font = [UIFont systemFontOfSize:15];
    _messageLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [_messageContainer addSubview:_messageLabel];

    _loadingContainer = [[UIView alloc] init];
    _loadingContainer.translatesAutoresizingMaskIntoConstraints = NO;
    _loadingContainer.userInteractionEnabled = NO;
    _loadingContainer.backgroundColor = [UIColor colorWithWhite:0 alpha:0.35];
    _loadingContainer.layer.cornerRadius = 10;
    [self.view addSubview:_loadingContainer];

    _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleLarge];
    _spinner.translatesAutoresizingMaskIntoConstraints = NO;
    [_loadingContainer addSubview:_spinner];

    _loadingLabel = [[ATInsetLabel alloc] init];
    _loadingLabel.contentInsets = UIEdgeInsetsMake(8, 12, 8, 12);
    _loadingLabel.textColor = [UIColor whiteColor];
    _loadingLabel.font = [UIFont systemFontOfSize:14];
    _loadingLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [_loadingContainer addSubview:_loadingLabel];

    _imageView = [[UIImageView alloc] init];
    _imageView.contentMode = UIViewContentModeScaleAspectFit;
    _imageView.userInteractionEnabled = YES;
    _imageView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:_imageView];

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(toggleTranslation)];
    [_imageView addGestureRecognizer:tap];

    _closeButton = [UIButton buttonWithType:UIButtonTypeCustom];
    [_closeButton setTitle:@"✕" forState:UIControlStateNormal];
    [_closeButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    _closeButton.titleLabel.font = [UIFont systemFontOfSize:16];
    _closeButton.backgroundColor = [UIColor colorWithWhite:0 alpha:0.35];
    _closeButton.layer.cornerRadius = 16;
    _closeButton.translatesAutoresizingMaskIntoConstraints = NO;
    [_closeButton addTarget:self action:@selector(dismissOverlay) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_closeButton];

    [NSLayoutConstraint activateConstraints:@[
        [_imageView.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [_imageView.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor],
        [_imageView.widthAnchor constraintLessThanOrEqualToAnchor:self.view.widthAnchor constant:-32],
        [_imageView.heightAnchor constraintLessThanOrEqualToAnchor:self.view.heightAnchor constant:-96],

        [_closeButton.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:8],
        [_closeButton.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-12],
        [_closeButton.widthAnchor constraintEqualToConstant:32],
        [_closeButton.heightAnchor constraintEqualToConstant:32],

        [_loadingContainer.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [_loadingContainer.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor],
        [_spinner.centerXAnchor constraintEqualToAnchor:_loadingContainer.centerXAnchor],
        [_spinner.topAnchor constraintEqualToAnchor:_loadingContainer.topAnchor],
        [_loadingLabel.topAnchor constraintEqualToAnchor:_spinner.bottomAnchor constant:8],
        [_loadingLabel.bottomAnchor constraintEqualToAnchor:_loadingContainer.bottomAnchor],

        [_messageContainer.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [_messageContainer.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],
        [_messageContainer.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-16],
        [_messageLabel.leadingAnchor constraintEqualToAnchor:_messageContainer.leadingAnchor],
        [_messageLabel.trailingAnchor constraintEqualToAnchor:_messageContainer.trailingAnchor],
        [_messageLabel.topAnchor constraintEqualToAnchor:_messageContainer.topAnchor],
        [_messageLabel.bottomAnchor constraintEqualToAnchor:_messageContainer.bottomAnchor],
    ]];
}

- (void)rebuildTranslationOverlay {
    for (UILabel *label in self.contentLabels) {
        [label removeFromSuperview];
    }
    [self.contentLabels removeAllObjects];
    self.renderedLabelCount = 0;

    for (NSString *line in self.translationContent ?: @[]) {
        ATInsetLabel *label = [[ATInsetLabel alloc] init];
        label.contentInsets = UIEdgeInsetsMake(4, 12, 4, 12);
        label.numberOfLines = 0;
        label.textColor = [UIColor whiteColor];
        label.font = [UIFont systemFontOfSize:14];
        label.text = line;
        label.translatesAutoresizingMaskIntoConstraints = NO;
        [self.view addSubview:label];
        [self.contentLabels addObject:label];
        self.renderedLabelCount += 1;
    }
    [self applyTranslationVisibility];
}

- (void)applyTranslationVisibility {
    BOOL visible = self.isTranslationVisible;
    self.view.hidden = !visible;
    self.imageView.hidden = !visible;
    self.closeButton.hidden = !visible;
}

- (void)showTranslationContent:(NSArray<NSString *> *)content
              translatedImage:(UIImage *)translatedImage
                 sourceImage:(UIImage *)sourceImage
             coordinateSize:(CGSize)coordinateSize {
    self.translationContent = content;
    self.translatedImage = translatedImage;
    self.sourceImage = sourceImage;
    self.coordinateImageSize = coordinateSize;
    self.showingTranslated = translatedImage != nil;
    self.translationVisible = YES;

    [self refreshImage];
    [self rebuildTranslationOverlay];

    self.loadingContainer.hidden = YES;
    [self.spinner stopAnimating];
    self.messageContainer.hidden = (content.count > 0 || translatedImage != nil);
}

- (void)showMessage:(NSString *)message {
    [self showMessage:message sourceImage:nil];
}

- (void)showMessage:(NSString *)message sourceImage:(UIImage *)sourceImage {
    self.translationVisible = YES;
    self.loadingContainer.hidden = YES;
    [self.spinner stopAnimating];
    self.imageView.image = sourceImage;
    self.messageLabel.text = message;
    self.messageContainer.hidden = (message.length == 0);
    [self rebuildTranslationOverlay];
}

- (void)showLoadingWithImage:(UIImage *)image {
    self.translationVisible = YES;
    self.imageView.image = image;
    self.loadingLabel.text = @"翻译中…";
    self.loadingContainer.hidden = NO;
    [self.spinner startAnimating];
    self.messageContainer.hidden = YES;
}

- (void)refreshImage {
    if (self.showingTranslated && self.translatedImage) {
        self.imageView.image = self.translatedImage;
    } else {
        self.imageView.image = self.sourceImage;
    }
}

- (void)toggleTranslation {
    if (!self.translatedImage || !self.sourceImage) {
        return;
    }
    self.showingTranslated = !self.showingTranslated;
    [self refreshImage];
}

- (void)dismissOverlay {
    self.translationVisible = NO;
    [self applyTranslationVisibility];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    self.lastOverlayBounds = self.view.bounds;
}

@end
