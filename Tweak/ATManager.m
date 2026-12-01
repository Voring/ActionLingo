#import "ATManager.h"
#import "ATOverlayController.h"
#import "ATPreferences.h"

#import <CommonCrypto/CommonDigest.h>
#import <UIKit/UIKit.h>

static NSString *const kATTranslateEndpoint = @"https://fanyi-api.baidu.com/api/trans/sdk/picture";

static NSString *ATMD5Digest(const void *bytes, CC_LONG length);
static NSString *ATMD5Data(NSData *data);
static NSString *ATMD5(NSString *input);

@interface ATManager ()
@property (nonatomic, strong) dispatch_queue_t workQueue;
@property (nonatomic, strong) UIWindow *overlayWindow;
@property (nonatomic, strong) ATOverlayController *overlayController;
@property (nonatomic, assign) NSUInteger generation;
@property (nonatomic, copy) NSString *lastCaptureSource;
@property (nonatomic, assign) CGFloat lastLuminance;

- (nullable UIImage *)captureScreenImage;
- (nullable UIImage *)renderVisibleWindows;
- (nullable UIImage *)redrawImage:(UIImage *)image;
- (CGFloat)meanLuminanceOfImage:(UIImage *)image;
- (nullable NSData *)jpegDataForImage:(UIImage *)image;
- (void)debugDumpImageData:(NSData *)imageData image:(UIImage *)image;
@end

@implementation ATManager

+ (instancetype)sharedManager {
    static ATManager *instance;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[self alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _workQueue = dispatch_queue_create("com.eason.yikey.work", DISPATCH_QUEUE_SERIAL);
        _generation = 0;
    }
    return self;
}

#pragma mark - Window

- (UIWindowScene *)activeScene {
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if ([scene isKindOfClass:[UIWindowScene class]] &&
            scene.activationState == UISceneActivationStateForegroundActive) {
            return (UIWindowScene *)scene;
        }
    }
    return nil;
}

- (ATOverlayController *)overlayController {
    if (!_overlayController) {
        _overlayController = [[ATOverlayController alloc] init];
    }
    return _overlayController;
}

- (UIWindow *)overlayWindow {
    if (!_overlayWindow) {
        UIWindowScene *scene = [self activeScene];
        if (scene) {
            _overlayWindow = [[UIWindow alloc] initWithWindowScene:scene];
        } else {
            _overlayWindow = [[UIWindow alloc] init];
        }
        _overlayWindow.windowLevel = UIWindowLevelAlert;
        _overlayWindow.backgroundColor = [UIColor clearColor];
        _overlayWindow.opaque = NO;
        _overlayWindow.rootViewController = self.overlayController;
        _overlayWindow.hidden = YES;
    }
    return _overlayWindow;
}

- (void)attachOverlayWindow {
    [self overlayWindow].rootViewController = self.overlayController;
}

#pragma mark - Public Actions

- (void)captureAndTranslate {
    ATPreferences *prefs = [ATPreferences shared];
    if (!prefs.enabled) {
        return;
    }

    NSUInteger generation = ++_generation;

    // 私有截屏接口必须在主线程调用，避免后台线程取到空白/黑屏画面。
    __block UIImage *image = nil;
    if ([NSThread isMainThread]) {
        image = [self captureScreenImage];
    } else {
        dispatch_sync(dispatch_get_main_queue(), ^{
            image = [self captureScreenImage];
        });
    }

    dispatch_async(self.workQueue, ^{
        dispatch_async(dispatch_get_main_queue(), ^{
            if (generation != self.generation) {
                return;
            }
            [self.overlayController showLoadingWithImage:image];
            [self showOverlay];
        });

        if (!prefs.uploadConsent || prefs.appID.length == 0 || prefs.secretKey.length == 0) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (generation != self.generation) return;
                [self.overlayController showMessage:@"请先在设置里同意上传并填写 App ID 与 Secret Key。" sourceImage:image];
            });
            return;
        }

        NSData *imageData = [self jpegDataForImage:image];
        if (!imageData) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (generation != self.generation) return;
                [self.overlayController showMessage:@"截屏失败，未能获取当前屏幕。" sourceImage:image];
            });
            return;
        }

        // 调试用：落盘本次截图与像素信息，便于核对上传画面是否正常。
        [self debugDumpImageData:imageData image:image];

        [self requestTranslationWithImageData:imageData
                                        image:image
                                       prefs:prefs
                                  generation:generation];
    });
}

- (void)takeSystemScreenshot {
    UIImage *image = [self captureScreenImage];
    (void)image;
    // 交给系统原生截图流程；这里保留截屏钩子位置，便于后续接入系统截图通知。
}

- (void)showOverlay {
    [self attachOverlayWindow];
    self.overlayWindow.hidden = NO;
    [self.overlayWindow makeKeyAndVisible];
}

- (void)hideOverlay {
    [self.overlayController dismissOverlay];
    self.overlayWindow.hidden = YES;
}

- (void)toggleOverlay {
    if (self.overlayController.isTranslationVisible) {
        [self hideOverlay];
    } else {
        [self showOverlay];
    }
}

- (void)openPreferences {
    NSURL *url = [NSURL URLWithString:@"prefs:root=com.eason.yikeyprefs"];
    if ([[UIApplication sharedApplication] canOpenURL:url]) {
        [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:nil];
    }
}

#pragma mark - Snapshot

/// 把私有接口返回的包装对象解包成 UIImage：若本身是 UIImage 直接返回，
/// 否则响应 `-image` 选择器时再取一次（与原插件二进制一致）。
static UIImage *ATUnwrapImage(id object) {
    if (!object) return nil;
    if ([object isKindOfClass:[UIImage class]]) {
        return (UIImage *)object;
    }
    if ([object respondsToSelector:@selector(image)]) {
        id inner = [object performSelector:@selector(image)];
        if ([inner isKindOfClass:[UIImage class]]) {
            return (UIImage *)inner;
        }
    }
    return nil;
}

static BOOL ATImageUsable(UIImage *image) {
    if (!image) return NO;
    CGSize size = image.size;
    return size.width > 1 && size.height > 1 && image.CGImage != NULL;
}

- (nullable UIImage *)captureScreenImage {
    // 与原插件二进制一致的主链路：
    // NSClassFromString(SSMainScreenSnapshotter) → snapshotterForScreen: → takeScreenshot → 解包 -image。
    Class snapshotClass = NSClassFromString(@"SSMainScreenSnapshotter");
    if (snapshotClass && [snapshotClass respondsToSelector:@selector(snapshotterForScreen:)]) {
        @try {
            id snapshotter = [snapshotClass performSelector:@selector(snapshotterForScreen:)
                                                 withObject:[UIScreen mainScreen]];
            if (snapshotter && [snapshotter respondsToSelector:@selector(takeScreenshot)]) {
                id result = [snapshotter performSelector:@selector(takeScreenshot)];
                UIImage *image = ATUnwrapImage(result);
                if (ATImageUsable(image)) {
                    self.lastCaptureSource = @"snapshotter";
                    return [self redrawImage:image];
                }
            }
        } @catch (__unused NSException *exception) {
        }
    }

    // 公开接口兜底：把可见窗口的图层渲染到位图（不触碰私有截屏对象）。
    UIImage *fallback = [self renderVisibleWindows];
    if (ATImageUsable(fallback)) {
        self.lastCaptureSource = @"windows";
        return [self redrawImage:fallback];
    }
    self.lastCaptureSource = @"none";
    return nil;
}

/// 私有截屏对象返回的位图有时不能直接编码为 JPEG，先用图形渲染器重绘到一张
/// 全新的位图上，保证上传的是可解码、内容完整的图片（对齐原版 UIGraphicsImageRenderer 用法）。
- (nullable UIImage *)redrawImage:(UIImage *)image {
    if (!ATImageUsable(image)) return image;
    CGSize size = image.size;
    @try {
        UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat defaultFormat];
        format.scale = image.scale > 0 ? image.scale : 1.0;
        UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:size format:format];
        UIImage *redrawn = [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
            [image drawInRect:CGRectMake(0, 0, size.width, size.height)];
        }];
        return redrawn ?: image;
    } @catch (__unused NSException *exception) {
        return image;
    }
}

- (nullable UIImage *)renderVisibleWindows {
    NSMutableArray<UIWindow *> *windows = [NSMutableArray array];
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if ([scene isKindOfClass:[UIWindowScene class]]) {
            [windows addObjectsFromArray:[(UIWindowScene *)scene windows]];
        }
    }
    if (windows.count == 0) return nil;

    CGRect bounds = [UIScreen mainScreen].bounds;
    UIGraphicsBeginImageContextWithOptions(bounds.size, NO, 0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    for (UIWindow *window in windows) {
        if (window.isHidden) continue;
        [window.layer renderInContext:ctx];
    }
    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return ATImageUsable(image) ? image : nil;
}

/// 采样计算平均亮度（0~1），用于在调试落盘里判断截图是否为纯黑/纯白/纯色空图。
- (CGFloat)meanLuminanceOfImage:(UIImage *)image {
    if (!image.CGImage) return -1;
    size_t w = 32, h = 32;
    CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(NULL, w, h, 8, 0,
                                              colorSpace,
                                              kCGImageAlphaPremultipliedLast);
    CGColorSpaceRelease(colorSpace);
    if (!ctx) return -1;
    CGContextDrawImage(ctx, CGRectMake(0, 0, w, h), image.CGImage);
    UInt8 *bytes = CGBitmapContextGetData(ctx);
    if (!bytes) { CGContextRelease(ctx); return -1; }
    long total = 0, count = 0;
    for (size_t y = 0; y < h; y++) {
        for (size_t x = 0; x < w; x++) {
            size_t i = (y * w + x) * 4;
            total += (long)(0.299 * bytes[i] + 0.587 * bytes[i + 1] + 0.114 * bytes[i + 2]);
            count++;
        }
    }
    CGContextRelease(ctx);
    return (CGFloat)(total / (count * 255.0));
}

/// 按原插件的质量回退策略：从高质量开始逐级降低，直到 JPEG 体积落在阈值（4MB）以内。
- (nullable NSData *)jpegDataForImage:(UIImage *)image {
    if (!image) return nil;
    const CGFloat qualities[] = {1.0, 0.85, 0.7, 0.55, 0.4, 0.25};
    const NSUInteger maxBytes = 0x400 << 12; // 4MB
    NSData *best = nil;
    for (NSUInteger i = 0; i < sizeof(qualities) / sizeof(qualities[0]); i++) {
        NSData *data = UIImageJPEGRepresentation(image, qualities[i]);
        if (!data) continue;
        if (data.length <= maxBytes) return data;
        best = data;
    }
    return best;
}

#pragma mark - Translation Request

- (void)requestTranslationWithImageData:(NSData *)imageData
                                   image:(UIImage *)image
                                  prefs:(ATPreferences *)prefs
                             generation:(NSUInteger)generation {
    NSString *boundary = [NSString stringWithFormat:@"Boundary-%@", [[NSUUID UUID] UUIDString]];
    NSString *cuid = @"APICUID";
    NSString *mac = @"mac";
    NSString *version = @"3";
    NSString *paste = @"0";
    NSString *salt = [NSString stringWithFormat:@"%u", arc4random() % 100000];

    // 内层：图片 JPEG 字节的 MD5（小写 hex）
    NSString *imageDigest = ATMD5Data(imageData);
    // 外层签名：appid + 图片摘要 + salt + cuid + mac + secretKey
    NSString *signSource = [NSString stringWithFormat:@"%@%@%@%@%@%@",
                                                    prefs.appID, imageDigest, salt, cuid, mac, prefs.secretKey];
    NSString *sign = ATMD5(signSource);

    // 与原版 iOS 二进制一致：鉴权与语种参数放在 URL Query，multipart 请求体只携带图片文件。
    NSURLComponents *components = [NSURLComponents componentsWithString:kATTranslateEndpoint];
    NSArray<NSDictionary<NSString *, NSString *> *> *queryParams = @[
        @{ @"from": prefs.fromLanguage },
        @{ @"to": prefs.toLanguage },
        @{ @"appid": prefs.appID },
        @{ @"salt": salt },
        @{ @"cuid": cuid },
        @{ @"mac": mac },
        @{ @"version": version },
        @{ @"paste": paste },
        @{ @"sign": sign },
    ];
    NSMutableArray<NSURLQueryItem *> *queryItems = [NSMutableArray array];
    for (NSDictionary<NSString *, NSString *> *param in queryParams) {
        NSString *name = param.allKeys.firstObject;
        [queryItems addObject:[NSURLQueryItem queryItemWithName:name value:param[name]]];
    }
    components.queryItems = queryItems;

    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:components.URL];
    request.HTTPMethod = @"POST";
    [request setValue:[NSString stringWithFormat:@"multipart/form-data; boundary=%@", boundary] forHTTPHeaderField:@"Content-Type"];
    request.timeoutInterval = 15.0;

    NSMutableData *body = [NSMutableData data];
    [body appendData:[[NSString stringWithFormat:@"--%@\r\n", boundary] dataUsingEncoding:NSUTF8StringEncoding]];
    [body appendData:[@"Content-Disposition: form-data; name=\"image\"; filename=\"screenshot.jpg\"\r\n" dataUsingEncoding:NSUTF8StringEncoding]];
    [body appendData:[@"Content-Type: image/jpeg\r\n\r\n" dataUsingEncoding:NSUTF8StringEncoding]];
    [body appendData:imageData];
    [body appendData:[@"\r\n" dataUsingEncoding:NSUTF8StringEncoding]];
    [body appendData:[[NSString stringWithFormat:@"--%@--\r\n", boundary] dataUsingEncoding:NSUTF8StringEncoding]];

    request.HTTPBody = body;

    NSURLSessionConfiguration *config = [NSURLSessionConfiguration ephemeralSessionConfiguration];
    NSURLSession *session = [NSURLSession sessionWithConfiguration:config];

    NSURLSessionDataTask *task = [session dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (generation != self.generation) {
                return;
            }

            if (error) {
                [self.overlayController showMessage:[NSString stringWithFormat:@"网络请求失败：%@", error.localizedDescription] sourceImage:image];
                return;
            }

            NSDictionary *json = nil;
            if (data) {
                json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            }

            NSString *code = [NSString stringWithFormat:@"%@", json[@"code"] ?: json[@"error_code"] ?: @""];
            if (![code isEqualToString:@"200"] && ![code isEqualToString:@"0"]) {
                NSString *message = json[@"msg"] ?: json[@"error_msg"] ?: @"翻译服务返回错误。";
                [self.overlayController showMessage:[NSString stringWithFormat:@"%@（%@）", message, code] sourceImage:image];
                return;
            }

            NSDictionary *result = [json isKindOfClass:[NSDictionary class]] ? json[@"data"] : nil;
            NSString *pasteImg = nil;
            if ([result isKindOfClass:[NSDictionary class]]) {
                pasteImg = result[@"paste_img"] ?: result[@"pasteImg"];
            }
            UIImage *translated = nil;
            if ([pasteImg isKindOfClass:[NSString class]] && pasteImg.length > 0) {
                NSData *decoded = [[NSData alloc] initWithBase64EncodedString:pasteImg options:0];
                translated = [UIImage imageWithData:decoded];
            }

            NSMutableArray<NSString *> *content = [NSMutableArray array];
            if ([result isKindOfClass:[NSDictionary class]]) {
                NSArray *lines = result[@"content"] ?: result[@"lines"];
                if ([lines isKindOfClass:[NSArray class]]) {
                    for (id line in lines) {
                        if ([line isKindOfClass:[NSString class]]) {
                            [content addObject:line];
                        } else if ([line isKindOfClass:[NSDictionary class]]) {
                            NSString *dst = line[@"dst"] ?: line[@"target_text"];
                            NSString *src = line[@"src"] ?: line[@"source_text"];
                            if (dst.length > 0) [content addObject:dst];
                            else if (src.length > 0) [content addObject:src];
                        }
                    }
                }
            }

            [self.overlayController showTranslationContent:content
                                         translatedImage:translated
                                            sourceImage:image
                                        coordinateSize:image.size];
        });
    }];
    [task resume];
}

#pragma mark - Debug

- (void)debugDumpImageData:(NSData *)imageData image:(UIImage *)image {
    NSString *dir = @"/var/mobile/Documents";
    NSFileManager *fm = [NSFileManager defaultManager];
    if (![fm fileExistsAtPath:dir]) {
        [fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    }
    [imageData writeToFile:[dir stringByAppendingPathComponent:@"ActionLingo_capture.jpg"] atomically:YES];

    CGSize size = image ? image.size : CGSizeZero;
    CGFloat luma = [self meanLuminanceOfImage:image];
    NSString *info = [NSString stringWithFormat:@"capture source: %@\njpeg bytes: %lu\npixel size: %.0f x %.0f\nscale: %.2f\nmean luminance: %.3f\n",
                      self.lastCaptureSource ?: @"?",
                      (unsigned long)imageData.length, size.width, size.height,
                      image ? image.scale : 0, luma];
    [info writeToFile:[dir stringByAppendingPathComponent:@"ActionLingo_capture.txt"]
           atomically:YES encoding:NSUTF8StringEncoding error:nil];
}

#pragma mark - MD5

static NSString *ATMD5Digest(const void *bytes, CC_LONG length) {
    unsigned char digest[CC_MD5_DIGEST_LENGTH];
    CC_MD5(bytes, length, digest);
    NSMutableString *output = [NSMutableString stringWithCapacity:CC_MD5_DIGEST_LENGTH * 2];
    for (NSInteger i = 0; i < CC_MD5_DIGEST_LENGTH; i++) {
        [output appendFormat:@"%02x", digest[i]];
    }
    return output;
}

static NSString *ATMD5Data(NSData *data) {
    return ATMD5Digest(data.bytes, (CC_LONG)data.length);
}

static NSString *ATMD5(NSString *input) {
    const char *cString = [input UTF8String];
    return ATMD5Digest(cString, (CC_LONG)strlen(cString));
}

@end
