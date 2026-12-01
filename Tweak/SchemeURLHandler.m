#import "SchemeURLHandler.h"
#import <objc/runtime.h>
#import <objc/message.h>
#include <stdarg.h>

void ALLog(NSString *format, ...) {
    va_list ap;
    va_start(ap, format);
    NSString *message = [[NSString alloc] initWithFormat:format arguments:ap];
    va_end(ap);

    NSString *line = [NSString stringWithFormat:@"[%@] %@\n",
                       [NSDate dateWithTimeIntervalSinceNow:0], message];
    NSString *path = @"/var/mobile/Documents/ActionLingoHook.log";
    NSString *dir = [path stringByDeletingLastPathComponent];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir
                              withIntermediateDirectories:YES attributes:nil error:nil];
    NSFileHandle *handle = [NSFileHandle fileHandleForWritingAtPath:path];
    if (handle) {
        [handle seekToEndOfFile];
        [handle writeData:[line dataUsingEncoding:NSUTF8StringEncoding]];
        [handle closeFile];
    } else {
        [line writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
    }
}

/// 原版管理器类名（在原版 YiKey.dylib 内，本钩子不做链接期依赖）。
static Class ALManagerClass(void) {
    return NSClassFromString(@"ATManager");
}

static id ALManagerInstance(void) {
    Class cls = ALManagerClass();
    if (!cls || ![cls respondsToSelector:@selector(sharedManager)]) {
        return nil;
    }
    return ((id (*)(Class, SEL))objc_msgSend)(cls, @selector(sharedManager));
}

BOOL ActionLingoURLIsActionLingoURL(NSURL *URL) {
    if (![URL isKindOfClass:[NSURL class]]) {
        return NO;
    }
    return [[URL scheme] caseInsensitiveCompare:kActionLingoURLScheme] == NSOrderedSame;
}

BOOL ActionLingoURLHandleTranslate(NSURL *URL) {
    if (!ActionLingoURLIsActionLingoURL(URL)) {
        return NO;
    }

    void (^perform)(void) = ^{
        id manager = ALManagerInstance();
        if (!manager) {
            ALLog(@"translate: ATManager 未找到");
            return;
        }
        SEL sel = sel_registerName("beginFullScreenTranslation");
        if ([manager respondsToSelector:sel]) {
            ALLog(@"translate: 调用 beginFullScreenTranslation");
            @try {
                ((void (*)(id, SEL))objc_msgSend)(manager, sel);
            } @catch (__unused NSException *exception) {
                ALLog(@"translate: 调用抛异常");
            }
        } else {
            ALLog(@"translate: manager 不响应 beginFullScreenTranslation");
        }
    };

    if ([NSThread isMainThread]) {
        perform();
    } else {
        dispatch_async(dispatch_get_main_queue(), perform);
    }
    return YES;
}

BOOL ActionLingoURLInterceptOpenURL(NSURL *URL, ActionLingoURLOpenCompletion _Nullable completion) {
    if (!ActionLingoURLIsActionLingoURL(URL)) {
        return NO;
    }

    ALLog(@"拦截到 URL: %@", URL.absoluteString ?: @"(nil)");
    BOOL handled = ActionLingoURLHandleTranslate(URL);
    if (completion) {
        if ([NSThread isMainThread]) {
            completion(handled);
        } else {
            dispatch_async(dispatch_get_main_queue(), ^{
                completion(handled);
            });
        }
    }
    return YES;
}
