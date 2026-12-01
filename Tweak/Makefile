TWEAK_NAME := ActionLingoScheme
ActionLingoScheme_USE_MODULES := 0

ActionLingoScheme_FILES += SchemeURLHandler.m
ActionLingoScheme_FILES += SchemeDispatchHooks.m

ActionLingoScheme_CFLAGS += -fobjc-arc
ActionLingoScheme_CFLAGS += -I.
ActionLingoScheme_CFLAGS += -Wno-deprecated-declarations

ActionLingoScheme_FRAMEWORKS += Foundation
ActionLingoScheme_FRAMEWORKS += UIKit

ActionLingoScheme_LIBRARIES += substrate
ifeq ($(THEOS_PACKAGE_SCHEME),roothide)
ActionLingoScheme_LIBRARIES += roothide
endif

# 本地 Linux 工具链用 lld；macOS CI 走 Apple ld64。
ifneq ($(shell uname -s),Darwin)
ActionLingoScheme_LDFLAGS += -fuse-ld=lld
endif

include $(THEOS)/makefiles/common.mk
include $(THEOS_MAKE_PATH)/tweak.mk
