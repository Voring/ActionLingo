BUNDLE_NAME := YiKeyPrefs
YiKeyPrefs_USE_MODULES := 0

YiKeyPrefs_FILES += Controllers/ATRootListController.m

YiKeyPrefs_CFLAGS += -fobjc-arc
YiKeyPrefs_CFLAGS += -I.
YiKeyPrefs_CFLAGS += -IControllers

YiKeyPrefs_FRAMEWORKS += UIKit
YiKeyPrefs_FRAMEWORKS += CoreGraphics
YiKeyPrefs_PRIVATE_FRAMEWORKS += Preferences

YiKeyPrefs_RESOURCE_DIRS += Resources

include $(THEOS)/makefiles/common.mk
include $(THEOS_MAKE_PATH)/bundle.mk
