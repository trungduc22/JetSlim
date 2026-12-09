ARCHS = arm64
TARGET = iphone:clang:latest:12.0
include $(THEOS)/makefiles/common.mk
SUBPROJECTS = Helper
APPLICATION_NAME = JetSlim
JetSlim_FILES = App/main.m App/JSTheme.m App/JSHelperBridge.m App/JSRamViewController.m App/JSDaemonsViewController.m App/JSJetsamViewController.m App/JSSystemTweaksViewController.m App/JSBatteryDeskViewController.m App/JSAppDelegate.m
JetSlim_FRAMEWORKS = UIKit Foundation CoreGraphics QuartzCore
JetSlim_CFLAGS = -Wall -Wextra -Werror -Werror=unguarded-availability-new
JetSlim_OBJCFLAGS = -fobjc-arc -fblocks
JetSlim_INSTALL_PATH = /Applications
JetSlim_RESOURCE_DIRS = Resources
JetSlim_CODESIGN_FLAGS = -SResources/entitlements.plist
include $(THEOS_MAKE_PATH)/application.mk
include $(THEOS_MAKE_PATH)/aggregate.mk

after-stage::
	install -d "$(THEOS_STAGING_DIR)/DEBIAN"
	printf '#!/bin/sh\nexport PATH="/usr/sbin:/usr/bin:/sbin:/bin:$$PATH"\nchmod 0755 /Applications/JetSlim.app/JetSlim 2>/dev/null || true\nchown root:wheel /Applications/JetSlim.app/jetslim_helper 2>/dev/null || true\nchmod 4755 /Applications/JetSlim.app/jetslim_helper 2>/dev/null || true\nuicache -p /Applications/JetSlim.app 2>/dev/null || uicache 2>/dev/null || true\n' > "$(THEOS_STAGING_DIR)/DEBIAN/postinst"
	chmod 0755 "$(THEOS_STAGING_DIR)/DEBIAN/postinst"
