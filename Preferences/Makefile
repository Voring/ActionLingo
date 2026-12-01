BUNDLE_NAME := YiKeyPrefs
YiKeyPrefs_USE_MODULES := 0

YiKeyPrefs_FILES += Controllers/ATRootListController.m

YiKeyPrefs_CFLAGS += -fobjc-arc
YiKeyPrefs_CFLAGS += -I.
YiKeyPrefs_CFLAGS += -IControllers
YiKeyPrefs_CFLAGS += -Wno-deprecated-declarations

YiKeyPrefs_FRAMEWORKS += UIKit
YiKeyPrefs_FRAMEWORKS += CoreGraphics
YiKeyPrefs_PRIVATE_FRAMEWORKS += Preferences

YiKeyPrefs_RESOURCE_DIRS += Resources
YiKeyPrefs_INSTALL_PATH := /Library/PreferenceBundles

ifeq ($(THEOS_PACKAGE_SCHEME),roothide)
YiKeyPrefs_LIBRARIES += roothide
YiKeyPrefs_LDFLAGS += -Wl,-U,__NSConcreteStackBlock
YiKeyPrefs_LDFLAGS += -Wl,-U,__NSConcreteGlobalBlock
YiKeyPrefs_LDFLAGS += -Wl,-U,__dispatch_main_q
YiKeyPrefs_LDFLAGS += -Wl,-U,___stack_chk_guard
endif

include $(THEOS)/makefiles/common.mk
include $(THEOS_MAKE_PATH)/bundle.mk
