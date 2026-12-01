export ARCHS := arm64 arm64e
export TARGET := iphone:clang:16.5:16.0

SUBPROJECTS += Tweak
SUBPROJECTS += Preferences

include $(THEOS)/makefiles/common.mk
include $(THEOS_MAKE_PATH)/aggregate.mk
