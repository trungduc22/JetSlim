ARCHS = arm64
TARGET = iphone:clang:latest:12.0
include $(THEOS)/makefiles/common.mk
TOOL_NAME = jetslim_helper
jetslim_helper_FILES = jetslim_helper.m
jetslim_helper_FRAMEWORKS = Foundation
jetslim_helper_CFLAGS = -Wall -Wextra -Werror -Werror=unguarded-availability-new
jetslim_helper_OBJCFLAGS = -fobjc-arc -fblocks
jetslim_helper_INSTALL_PATH = /Applications/JetSlim.app
jetslim_helper_CODESIGN_FLAGS = -S../Resources/helper-entitlements.plist
include $(THEOS_MAKE_PATH)/tool.mk
