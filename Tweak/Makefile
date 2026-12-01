TWEAK_NAME := ActionLingo
ActionLingo_USE_MODULES := 0

ActionLingo_FILES += ATManager.m
ActionLingo_FILES += ATOverlayController.m
ActionLingo_FILES += ATInsetLabel.m
ActionLingo_FILES += ATHooks.m
ActionLingo_FILES += Common/ATPreferences.m
ActionLingo_FILES += URLScheme/ActionLingoURLProtocol.m
ActionLingo_FILES += URLScheme/ActionLingoURLHandler.m
ActionLingo_FILES += URLScheme/ActionLingoDispatchHooks.m

ActionLingo_CFLAGS += -fobjc-arc
ActionLingo_CFLAGS += -I.
ActionLingo_CFLAGS += -ICommon
ActionLingo_CFLAGS += -IURLScheme

ActionLingo_FRAMEWORKS += Foundation
ActionLingo_FRAMEWORKS += CoreGraphics
ActionLingo_FRAMEWORKS += UIKit
ActionLingo_PRIVATE_FRAMEWORKS += ScreenshotServices

ActionLingo_LIBRARIES += substrate
ifeq ($(THEOS_PACKAGE_SCHEME),roothide)
ActionLingo_LIBRARIES += roothide
endif

include $(THEOS)/makefiles/common.mk
include $(THEOS_MAKE_PATH)/tweak.mk
