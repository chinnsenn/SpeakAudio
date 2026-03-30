APP_NAME := SpeakAudio
CONFIG ?= release
BUILD_DIR := .build/$(CONFIG)
DIST_DIR := dist
APP_DIR := $(DIST_DIR)/$(APP_NAME).app
EXECUTABLE := $(BUILD_DIR)/$(APP_NAME)

.PHONY: build run install clean

build:
	swift build -c $(CONFIG)
	rm -rf $(APP_DIR)
	mkdir -p $(APP_DIR)/Contents/MacOS
	cp AppResources/Info.plist $(APP_DIR)/Contents/Info.plist
	cp $(EXECUTABLE) $(APP_DIR)/Contents/MacOS/$(APP_NAME)
	chmod +x $(APP_DIR)/Contents/MacOS/$(APP_NAME)
	codesign --force --deep --sign - $(APP_DIR)

run: build
	open $(APP_DIR)

install: build
	rm -rf $$HOME/Applications/$(APP_NAME).app
	mkdir -p $$HOME/Applications
	cp -R $(APP_DIR) $$HOME/Applications/$(APP_NAME).app

clean:
	swift package clean
	rm -rf $(DIST_DIR)
