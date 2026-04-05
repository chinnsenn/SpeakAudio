APP_NAME := SpeakAudio
CONFIG ?= release
BUILD_DIR := .build/$(CONFIG)
DIST_DIR := dist
APP_DIR := $(DIST_DIR)/$(APP_NAME).app
INSTALL_DIR := /Applications
INSTALLED_APP := $(INSTALL_DIR)/$(APP_NAME).app
EXECUTABLE := $(BUILD_DIR)/$(APP_NAME)

.PHONY: build run install clean icons

build: icons
	swift build -c $(CONFIG)
	rm -rf $(APP_DIR)
	mkdir -p $(APP_DIR)/Contents/MacOS
	mkdir -p $(APP_DIR)/Contents/Resources
	cp AppResources/Info.plist $(APP_DIR)/Contents/Info.plist
	cp AppResources/AppIcon.icns $(APP_DIR)/Contents/Resources/AppIcon.icns
	cp $(EXECUTABLE) $(APP_DIR)/Contents/MacOS/$(APP_NAME)
	chmod +x $(APP_DIR)/Contents/MacOS/$(APP_NAME)
	codesign --force --deep --sign - $(APP_DIR)

icons:
	iconutil -c icns AppResources/AppIcon.iconset -o AppResources/AppIcon.icns

run: install
	open $(INSTALLED_APP)

install: build
	rm -rf $(INSTALLED_APP)
	mkdir -p $(INSTALL_DIR)
	cp -R $(APP_DIR) $(INSTALLED_APP)

clean:
	swift package clean
	rm -rf $(DIST_DIR)
