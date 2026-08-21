TARGET := iphone:clang:16.5:15.0
ARCHS := arm64 arm64e
INSTALL_TARGET_PROCESSES := backboardd SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME += NoScreenShield

NoScreenShield_FILES += NoScreenShield.mm
NoScreenShield_CFLAGS += -fobjc-arc
NoScreenShield_CFLAGS += -I$(THEOS_PROJECT_DIR)/include
NoScreenShield_LDFLAGS += -L$(THEOS_PROJECT_DIR)/lib
NoScreenShield_LIBRARIES += dobby
NoScreenShield_FRAMEWORKS += Foundation
NoScreenShield_FRAMEWORKS += CoreFoundation

ifneq ($(filter DEBUG,$(THEOS_SCHEMA)),)
SUBPROJECTS += testapp
endif

include $(THEOS_MAKE_PATH)/tweak.mk
include $(THEOS_MAKE_PATH)/aggregate.mk
