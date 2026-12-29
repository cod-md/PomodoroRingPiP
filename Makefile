TARGET := iphone:clang:latest:15.0
ARCHS := arm64

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = PomodoroRingPiP

PomodoroRingPiP_FILES = \
	src/main.m \
	src/PRAppDelegate.m \
	src/PRMainViewController.m \
	src/PRPiPController.m \
	src/PRModels.m \
	src/PRRingView.m \
	src/PRSettingsView.m

PomodoroRingPiP_FRAMEWORKS = UIKit Foundation CoreGraphics QuartzCore AVFoundation AVKit CoreMedia CoreVideo AudioToolbox
PomodoroRingPiP_CFLAGS = -fobjc-arc -Wall -Wextra -Wno-unused-parameter -Isrc
PomodoroRingPiP_CODESIGN_FLAGS = -SResources/entitlements.plist

include $(THEOS_MAKE_PATH)/application.mk
