#import <Foundation/Foundation.h>
#import <objc/runtime.h>

#import "ATManager.h"
#import "ATPreferences.h"

/// 接管系统硬件按钮：短按走系统截图，长按触发全屏翻译。
/// 私有类与选择器在不同 iOS 版本上可能差异，这里全部做存在性判断，缺失则不挂钩。

static BOOL gLongPressFired = NO;

static IMP gOriginalDown = NULL;
static IMP gOriginalLongPress = NULL;
static IMP gOriginalUp = NULL;

static void hookedButtonDown(id self, SEL _cmd, id arg) {
    gLongPressFired = NO;
    if (gOriginalDown) {
        ((void (*)(id, SEL, id))gOriginalDown)(self, _cmd, arg);
    }
}

static void hookedButtonLongPress(id self, SEL _cmd, id arg) {
    gLongPressFired = YES;
    if ([ATPreferences shared].enabled) {
        [[ATManager sharedManager] captureAndTranslate];
        return;
    }
    if (gOriginalLongPress) {
        ((void (*)(id, SEL, id))gOriginalLongPress)(self, _cmd, arg);
    }
}

static void hookedButtonUp(id self, SEL _cmd, id arg) {
    if (!gLongPressFired && [ATPreferences shared].enabled) {
        [[ATManager sharedManager] takeSystemScreenshot];
    }
    if (gOriginalUp) {
        ((void (*)(id, SEL, id))gOriginalUp)(self, _cmd, arg);
    }
}

static void installHook(Class cls, SEL selector, IMP replacement, IMP *originalStorage) {
    Method method = class_getInstanceMethod(cls, selector);
    if (!method) {
        return;
    }
    *originalStorage = method_getImplementation(method);
    method_setImplementation(method, replacement);
}

__attribute__((constructor)) static void ActionLingoHooksEntry(void) {
    @autoreleasepool {
        static dispatch_once_t onceToken;
        dispatch_once(&onceToken, ^{
            Class buttonClass = NSClassFromString(@"SBRingerHardwareButton");
            if (!buttonClass) {
                return;
            }
            installHook(buttonClass,
                        @selector(performActionsForButtonDown:),
                        (IMP)hookedButtonDown,
                        &gOriginalDown);
            installHook(buttonClass,
                        @selector(performActionsForButtonLongPress:),
                        (IMP)hookedButtonLongPress,
                        &gOriginalLongPress);
            installHook(buttonClass,
                        @selector(performActionsForButtonUp:),
                        (IMP)hookedButtonUp,
                        &gOriginalUp);
        });
    }
}
