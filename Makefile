TARGET := iphone:clang:latest:15.0
ARCHS = arm64 arm64e
INSTALL_TARGET_PROCESSES = WhatsApp

# Hooks con el runtime de Objective-C (sin depender de CydiaSubstrate),
# ideal para inyectar en IPA por sideloading sin jailbreak.
LOGOS_DEFAULT_GENERATOR = internal

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = LiquidWA

LiquidWA_FILES = Tweak.x LGCore.m LGSettingsViewController.m
LiquidWA_CFLAGS = -fobjc-arc -Wno-deprecated-declarations -Wno-unguarded-availability-new
LiquidWA_FRAMEWORKS = UIKit QuartzCore
LiquidWA_LOGOS_DEFAULT_GENERATOR = internal

include $(THEOS_MAKE_PATH)/tweak.mk
