#import <CaptainHook/CaptainHook.h>
#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <string.h>

#import "SchemeURLHandler.h"

CHDeclareClass(SpringBoard);
CHDeclareClass(UIApplication);
CHDeclareClass(FBSystemService);
CHDeclareClass(LSApplicationWorkspace);

@interface SpringBoard : NSObject
- (BOOL)application:(UIApplication *)application handleOpenURL:(NSURL *)url;
- (BOOL)application:(UIApplication *)application openURL:(NSURL *)url options:(id)options;
- (BOOL)application:(UIApplication *)application
              openURL:(NSURL *)url
    sourceApplication:(id)source
           annotation:(id)annotation;
- (BOOL)applicationOpenURL:(NSURL *)url;
- (BOOL)applicationOpenURL:(NSURL *)url publicURLsOnly:(BOOL)only;
- (BOOL)applicationOpenURL:(NSURL *)url
            withApplication:(id)application
                   sender:(id)sender
            publicURLsOnly:(BOOL)only
                animating:(BOOL)animating
              needsConfirm:(BOOL)confirm
                  options:(id)options
             windowContext:(id)context;
@end

@interface FBSystemService : NSObject
- (void)openApplication:(id)application
            withOptions:(id)options
             originator:(id)originator
             requestID:(unsigned int)requestID
             completion:(id)completion;
@end

@interface LSApplicationWorkspace : NSObject
- (BOOL)openURL:(NSURL *)URL withOptions:(NSDictionary *)options;
- (BOOL)openSensitiveURL:(NSURL *)URL withOptions:(NSDictionary *)options;
@end

/// 仅当方法存在且类型编码匹配时才挂钩，避免挂到签名不符的实现上。
static inline BOOL ActionLingoHookMethodMatches(Class cls, SEL selector, const char *encoding) {
    if (!cls || !selector || !encoding) {
        return NO;
    }
    Method method = class_getInstanceMethod(cls, selector);
    if (!method) {
        return NO;
    }
    NSMethodSignature *actual = [NSMethodSignature signatureWithObjCTypes:method_getTypeEncoding(method)];
    NSMethodSignature *expected = [NSMethodSignature signatureWithObjCTypes:encoding];
    if (!actual || !expected || actual.numberOfArguments != expected.numberOfArguments ||
        strcmp(actual.methodReturnType, expected.methodReturnType) != 0) {
        return NO;
    }
    for (NSUInteger index = 0; index < actual.numberOfArguments; index++) {
        if (strcmp([actual getArgumentTypeAtIndex:index], [expected getArgumentTypeAtIndex:index]) != 0) {
            return NO;
        }
    }
    return YES;
}

#pragma mark - UIApplication 入口

CHOptimizedMethod3(self, void, UIApplication, openURL, NSURL *, URL, options, NSDictionary *, options,
                   completionHandler, ActionLingoURLOpenCompletion, completionHandler) {
    if (ActionLingoURLInterceptOpenURL(URL, completionHandler)) {
        return;
    }
    CHSuper3(UIApplication, openURL, URL, options, options, completionHandler, completionHandler);
}

CHOptimizedMethod1(self, BOOL, UIApplication, openURL, NSURL *, URL) {
    if (ActionLingoURLInterceptOpenURL(URL, nil)) {
        return YES;
    }
    return CHSuper1(UIApplication, openURL, URL);
}

#pragma mark - LaunchServices 入口

CHOptimizedMethod2(self, BOOL, LSApplicationWorkspace, openURL, NSURL *, URL, withOptions,
                   NSDictionary *, options) {
    if (ActionLingoURLInterceptOpenURL(URL, nil)) {
        return YES;
    }
    return CHSuper2(LSApplicationWorkspace, openURL, URL, withOptions, options);
}

CHOptimizedMethod2(self, BOOL, LSApplicationWorkspace, openSensitiveURL, NSURL *, URL, withOptions,
                   NSDictionary *, options) {
    if (ActionLingoURLInterceptOpenURL(URL, nil)) {
        return YES;
    }
    return CHSuper2(LSApplicationWorkspace, openSensitiveURL, URL, withOptions, options);
}

#pragma mark - SpringBoard URL 分发

CHOptimizedMethod2(self, BOOL, SpringBoard, application, UIApplication *, application, handleOpenURL, NSURL *, url) {
    if (ActionLingoURLInterceptOpenURL(url, nil)) {
        return YES;
    }
    return CHSuper2(SpringBoard, application, application, handleOpenURL, url);
}

CHOptimizedMethod3(self, BOOL, SpringBoard, application, UIApplication *, application, openURL, NSURL *, url, options, id, options) {
    if (ActionLingoURLInterceptOpenURL(url, nil)) {
        return YES;
    }
    return CHSuper3(SpringBoard, application, application, openURL, url, options, options);
}

CHOptimizedMethod4(self, BOOL, SpringBoard, application, UIApplication *, application, openURL, NSURL *, url, sourceApplication,
                   id, source, annotation, id, annotation) {
    if (ActionLingoURLInterceptOpenURL(url, nil)) {
        return YES;
    }
    return CHSuper4(SpringBoard, application, application, openURL, url, sourceApplication, source, annotation, annotation);
}

CHOptimizedMethod1(self, BOOL, SpringBoard, applicationOpenURL, NSURL *, url) {
    if (ActionLingoURLInterceptOpenURL(url, nil)) {
        return YES;
    }
    return CHSuper1(SpringBoard, applicationOpenURL, url);
}

CHOptimizedMethod2(self, BOOL, SpringBoard, applicationOpenURL, NSURL *, url, publicURLsOnly, BOOL, only) {
    if (ActionLingoURLInterceptOpenURL(url, nil)) {
        return YES;
    }
    return CHSuper2(SpringBoard, applicationOpenURL, url, publicURLsOnly, only);
}

CHOptimizedMethod8(self, BOOL, SpringBoard, applicationOpenURL, NSURL *, url, withApplication, id, application, sender, id, sender,
                   publicURLsOnly, BOOL, only, animating, BOOL, animating, needsConfirm, BOOL, confirm, options, id, options,
                   windowContext, id, context) {
    if (ActionLingoURLInterceptOpenURL(url, nil)) {
        return YES;
    }
    return CHSuper8(SpringBoard, applicationOpenURL, url, withApplication, application, sender, sender, publicURLsOnly, only,
                    animating, animating, needsConfirm, confirm, options, options, windowContext, context);
}

#pragma mark - 快捷指令：带 URL 的启动请求

static NSURL *ActionLingoURLExtractFromOptions(id options) {
    if (!options) {
        return nil;
    }
    if ([options isKindOfClass:[NSURL class]]) {
        return options;
    }
    @try {
        if ([options isKindOfClass:[NSDictionary class]]) {
            for (id value in [(NSDictionary *)options allValues]) {
                if ([value isKindOfClass:[NSURL class]]) {
                    return value;
                }
            }
        }
        if ([options respondsToSelector:@selector(url)]) {
            id url = [options performSelector:@selector(url)];
            if ([url isKindOfClass:[NSURL class]]) {
                return url;
            }
        }
    } @catch (__unused NSException *exception) {
    }
    return nil;
}

CHOptimizedMethod5(self, void, FBSystemService, openApplication, id, application, withOptions, id, options, originator, id, originator,
                   requestID, unsigned int, requestID, completion, id, completion) {
    NSURL *URL = ActionLingoURLExtractFromOptions(options);
    if (!URL && [application isKindOfClass:[NSURL class]]) {
        URL = application;
    }
    ALLog(@"FBSystemService openApplication, URL=%@, options=%@", URL, options);

    if (ActionLingoURLIsActionLingoURL(URL)) {
        ActionLingoURLHandleTranslate(URL);
        if (completion) {
            ((void (^)(id, id))completion)(nil, nil);
        }
        return;
    }

    CHSuper5(FBSystemService, openApplication, application, withOptions, options, originator, originator, requestID,
             requestID, completion, completion);
}

#pragma mark - Install

__attribute__((constructor)) static void ActionLingoSchemeHooksEntry(void) {
    @autoreleasepool {
        static dispatch_once_t onceToken;
        dispatch_once(&onceToken, ^{
            ALLog(@"scheme dylib 已加载，开始安装钩子");

            Class applicationClass = NSClassFromString(@"UIApplication");
            ALLog(@"UIApplication: %@", applicationClass ? @"找到" : @"未找到");
            if (applicationClass) {
                CHLoadClass_(&UIApplication$, applicationClass);
                if (ActionLingoHookMethodMatches(applicationClass, @selector(openURL:options:completionHandler:), "v@:@@@?")) {
                    CHHook3(UIApplication, openURL, options, completionHandler);
                    ALLog(@"已挂 UIApplication openURL:options:completionHandler:");
                }
                if (ActionLingoHookMethodMatches(applicationClass, @selector(openURL:), "B@:@")) {
                    CHHook1(UIApplication, openURL);
                    ALLog(@"已挂 UIApplication openURL:");
                }
            }

            Class workspaceClass = NSClassFromString(@"LSApplicationWorkspace");
            ALLog(@"LSApplicationWorkspace: %@", workspaceClass ? @"找到" : @"未找到");
            if (workspaceClass) {
                CHLoadClass_(&LSApplicationWorkspace$, workspaceClass);
                if (ActionLingoHookMethodMatches(workspaceClass, @selector(openURL:withOptions:), "B@:@@")) {
                    CHHook2(LSApplicationWorkspace, openURL, withOptions);
                    ALLog(@"已挂 LSWorkspace openURL:withOptions:");
                }
                if (ActionLingoHookMethodMatches(workspaceClass, @selector(openSensitiveURL:withOptions:), "B@:@@")) {
                    CHHook2(LSApplicationWorkspace, openSensitiveURL, withOptions);
                    ALLog(@"已挂 LSWorkspace openSensitiveURL:withOptions:");
                }
            }

            Class boardClass = NSClassFromString(@"SpringBoard");
            ALLog(@"SpringBoard: %@", boardClass ? @"找到" : @"未找到");
            if (boardClass) {
                CHLoadClass_(&SpringBoard$, boardClass);
                if ([boardClass instancesRespondToSelector:@selector(application:handleOpenURL:)]) {
                    CHHook2(SpringBoard, application, handleOpenURL);
                }
                if ([boardClass instancesRespondToSelector:@selector(application:openURL:options:)]) {
                    CHHook3(SpringBoard, application, openURL, options);
                }
                if ([boardClass instancesRespondToSelector:@selector(application:openURL:sourceApplication:annotation:)]) {
                    CHHook4(SpringBoard, application, openURL, sourceApplication, annotation);
                }
                if ([boardClass instancesRespondToSelector:@selector(applicationOpenURL:)]) {
                    CHHook1(SpringBoard, applicationOpenURL);
                }
                if ([boardClass instancesRespondToSelector:@selector(applicationOpenURL:publicURLsOnly:)]) {
                    CHHook2(SpringBoard, applicationOpenURL, publicURLsOnly);
                }
                if ([boardClass instancesRespondToSelector:@selector(applicationOpenURL:withApplication:sender:publicURLsOnly:animating:needsConfirm:options:windowContext:)]) {
                    CHHook8(SpringBoard, applicationOpenURL, withApplication, sender, publicURLsOnly, animating, needsConfirm, options, windowContext);
                }
                ALLog(@"SpringBoard 分发钩子安装完成");
            }

            Class serviceClass = NSClassFromString(@"FBSystemService");
            ALLog(@"FBSystemService: %@", serviceClass ? @"找到" : @"未找到");
            if (serviceClass) {
                CHLoadClass_(&FBSystemService$, serviceClass);
                Method openMethod = class_getInstanceMethod(serviceClass, @selector(openApplication:withOptions:originator:requestID:completion:));
                if (openMethod && method_getNumberOfArguments(openMethod) == 7) {
                    CHHook5(FBSystemService, openApplication, withOptions, originator, requestID, completion);
                    ALLog(@"已挂 FBSystemService openApplication:");
                }
            }

            ALLog(@"钩子安装流程结束");
        });
    }
}
