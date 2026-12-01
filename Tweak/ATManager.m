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

    [self.overlayController showLoadingWithImage:nil];
    [self showOverlay];

    NSUInteger generation = ++_generation;

    // 私有截屏接口需在主线程调用，避免后台线程取到空白画面。
    UIImage *image = [self captureScreenImage];

    dispatch_async(self.workQueue, ^{
        dispatch_async(dispatch_get_main_queue(), ^{
            if (generation != self.generation) {
                return;
            }
            [self.overlayController showLoadingWithImage:image];
        });

        if (!prefs.uploadConsent || prefs.appID.length == 0 || prefs.secretKey.length == 0) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (generation != self.generation) return;
                [self.overlayController showMessage:@"请先在设置里同意上传并填写 App ID 与 Secret Key。" sourceImage:image];
            });
            return;
        }

        NSData *imageData = image ? UIImageJPEGRepresentation(image, 0.85) : nil;
        if (!imageData) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (generation != self.generation) return;
                [self.overlayController showMessage:@"截屏失败，未能获取当前屏幕。" sourceImage:image];
            });
            return;
        }

        // 调试用：落盘本次截图，便于核对上传画面是否正常。
        [self debugDumpImageData:imageData];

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

- (nullable UIImage *)captureScreenImage {
    // 1) SSMainScreenSnapshotter（原插件使用的链路）
    Class snapshotClass = NSClassFromString(@"SSMainScreenSnapshotter");
    if (snapshotClass) {
        id snapshotter = nil;
        if ([snapshotClass respondsToSelector:@selector(snapshotterForScreen:)]) {
            snapshotter = [snapshotClass performSelector:@selector(snapshotterForScreen:) withObject:[UIScreen mainScreen]];
        } else {
            snapshotter = [[snapshotClass alloc] init];
        }
        if (snapshotter) {
            @try {
                if ([snapshotter respondsToSelector:@selector(takeNativeScreenshot)]) {
                    UIImage *img = [snapshotter performSelector:@selector(takeNativeScreenshot)];
                    if (img) return img;
                }
                if ([snapshotter respondsToSelector:@selector(takeScreenshot)]) {
                    UIImage *img = [snapshotter performSelector:@selector(takeScreenshot)];
                    if (img) return img;
                }
            } @catch (__unused NSException *exception) {
            }
        }
    }

    // 2) 回退：SSScreenCapturer（iOS 16 截图链路）
    Class capturerClass = NSClassFromString(@"SSScreenCapturer");
    if (capturerClass) {
        id capturer = nil;
        if ([capturerClass respondsToSelector:@selector(sharedInstance)]) {
            capturer = [capturerClass performSelector:@selector(sharedInstance)];
        } else {
            capturer = [[capturerClass alloc] init];
        }
        if (capturer) {
            @try {
                if ([capturer respondsToSelector:@selector(takeScreenshot)]) {
                    return [capturer performSelector:@selector(takeScreenshot)];
                }
            } @catch (__unused NSException *exception) {
            }
        }
    }

    return nil;
}

#pragma mark - Translation Request

- (void)requestTranslationWithImageData:(NSData *)imageData
                                   image:(UIImage *)image
                                  prefs:(ATPreferences *)prefs
                             generation:(NSUInteger)generation {
    NSString *boundary = [NSString stringWithFormat:@"----ActionLingo%@", [[NSUUID UUID] UUIDString]];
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

    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:kATTranslateEndpoint]];
    request.HTTPMethod = @"POST";
    [request setValue:[NSString stringWithFormat:@"multipart/form-data; boundary=%@", boundary] forHTTPHeaderField:@"Content-Type"];
    request.timeoutInterval = 15.0;

    NSMutableData *body = [NSMutableData data];
    void (^addField)(NSString *, NSString *) = ^(NSString *name, NSString *value) {
        [body appendData:[[NSString stringWithFormat:@"--%@\r\n", boundary] dataUsingEncoding:NSUTF8StringEncoding]];
        [body appendData:[[NSString stringWithFormat:@"Content-Disposition: form-data; name=\"%@\"\r\n\r\n", name] dataUsingEncoding:NSUTF8StringEncoding]];
        [body appendData:[[NSString stringWithFormat:@"%@\r\n", value] dataUsingEncoding:NSUTF8StringEncoding]];
    };

    addField(@"from", prefs.fromLanguage);
    addField(@"to", prefs.toLanguage);
    addField(@"appid", prefs.appID);
    addField(@"salt", salt);
    addField(@"cuid", cuid);
    addField(@"mac", mac);
    addField(@"version", version);
    addField(@"paste", paste);
    addField(@"sign", sign);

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
            NSString *pasteImg = [result isKindOfClass:[NSDictionary class]] ? result[@"paste_img"] : nil;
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

- (void)debugDumpImageData:(NSData *)imageData {
    NSString *dir = @"/var/mobile/Documents";
    NSFileManager *fm = [NSFileManager defaultManager];
    if (![fm fileExistsAtPath:dir]) {
        [fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    }
    [imageData writeToFile:[dir stringByAppendingPathComponent:@"ActionLingo_capture.jpg"] atomically:YES];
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
