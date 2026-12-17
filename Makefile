# Builds with the Command Line Tools only (no Xcode project needed).
# SIGN_ID: "-" = ad-hoc. If Mail refuses to load it, set SIGN_ID to a "Apple Development" identity.
SIGN_ID ?= -
ARCH    := $(shell uname -m)
SWIFTC  := swiftc -target $(ARCH)-apple-macos13.0
APP     := build/MailAuthBadge.app
APPEX   := $(APP)/Contents/PlugIns/MailAuthBadgeExtension.appex
SHARED  := Sources/Shared/AuthResults.swift

.PHONY: build test install uninstall clean
build: test
	rm -rf $(APP)
	mkdir -p $(APP)/Contents/MacOS $(APPEX)/Contents/MacOS
	cp Host/Info.plist $(APP)/Contents/Info.plist
	cp Extension/Info.plist $(APPEX)/Contents/Info.plist
	$(SWIFTC) -o $(APP)/Contents/MacOS/MailAuthBadge Host/main.swift
	$(SWIFTC) -module-name MailAuthBadgeExtension -application-extension \
		-framework MailKit -Xlinker -e -Xlinker _NSExtensionMain \
		-o $(APPEX)/Contents/MacOS/MailAuthBadgeExtension $(SHARED) Extension/MailExtension.swift
	codesign --force --sign "$(SIGN_ID)" --entitlements Extension/Extension.entitlements $(APPEX)
	codesign --force --sign "$(SIGN_ID)" $(APP)

test:
	$(SWIFTC) -o build-test $(SHARED) Tests/main.swift && ./build-test; rm -f build-test

install: build
	mkdir -p ~/Applications && rm -rf ~/Applications/MailAuthBadge.app
	cp -R $(APP) ~/Applications/
	pluginkit -a ~/Applications/MailAuthBadge.app/Contents/PlugIns/MailAuthBadgeExtension.appex
	open ~/Applications/MailAuthBadge.app

uninstall:
	pluginkit -r ~/Applications/MailAuthBadge.app/Contents/PlugIns/MailAuthBadgeExtension.appex; rm -rf ~/Applications/MailAuthBadge.app

clean:
	rm -rf build build-test
