# Builds with the Command Line Tools only (no Xcode project needed).
# SIGN_ID: "-" = ad-hoc. If Mail refuses to load it, set SIGN_ID to a "Apple Development" identity.
SIGN_ID ?= -
# Space-separated architectures; more than one produces a universal binary via lipo.
ARCHS   ?= $(shell uname -m)
# Extra codesign flags (release adds hardened runtime + secure timestamp).
CODESIGN_FLAGS ?=
APP     := build/MailAuthBadge.app
APPEX   := $(APP)/Contents/PlugIns/MailAuthBadgeExtension.appex
SHARED  := Sources/Shared/AuthResults.swift
OBJ     := build/obj

# Release settings: Developer ID identity and the notarytool keychain profile.
DEV_ID         ?= Developer ID Application
NOTARY_PROFILE ?= mail-auth-badge
VERSION        := $(shell /usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Host/Info.plist)
ZIP            := build/MailAuthBadge-$(VERSION).zip

.PHONY: build test install uninstall clean release
# Compiles each architecture separately, then merges them into one binary per bundle.
build: test
	rm -rf $(APP) $(OBJ)
	mkdir -p $(APP)/Contents/MacOS $(APPEX)/Contents/MacOS $(OBJ)
	cp Host/Info.plist $(APP)/Contents/Info.plist
	cp Extension/Info.plist $(APPEX)/Contents/Info.plist
	for a in $(ARCHS); do \
		swiftc -target $$a-apple-macos13.0 -o $(OBJ)/MailAuthBadge-$$a Host/main.swift || exit 1; \
		swiftc -target $$a-apple-macos13.0 -module-name MailAuthBadgeExtension -application-extension \
			-framework MailKit -Xlinker -e -Xlinker _NSExtensionMain \
			-o $(OBJ)/MailAuthBadgeExtension-$$a $(SHARED) Extension/MailExtension.swift || exit 1; \
	done
	lipo -create $(foreach a,$(ARCHS),$(OBJ)/MailAuthBadge-$(a)) -output $(APP)/Contents/MacOS/MailAuthBadge
	lipo -create $(foreach a,$(ARCHS),$(OBJ)/MailAuthBadgeExtension-$(a)) -output $(APPEX)/Contents/MacOS/MailAuthBadgeExtension
	rm -rf $(OBJ)
	codesign --force --sign "$(SIGN_ID)" $(CODESIGN_FLAGS) --entitlements Extension/Extension.entitlements $(APPEX)
	codesign --force --sign "$(SIGN_ID)" $(CODESIGN_FLAGS) $(APP)

test:
	swiftc -o build-test $(SHARED) Tests/main.swift && ./build-test; rm -f build-test

install: build
	mkdir -p ~/Applications && rm -rf ~/Applications/MailAuthBadge.app
	cp -R $(APP) ~/Applications/
	pluginkit -a ~/Applications/MailAuthBadge.app/Contents/PlugIns/MailAuthBadgeExtension.appex
	open ~/Applications/MailAuthBadge.app

uninstall:
	pluginkit -r ~/Applications/MailAuthBadge.app/Contents/PlugIns/MailAuthBadgeExtension.appex; rm -rf ~/Applications/MailAuthBadge.app

# Universal build, Developer ID signed with hardened runtime, notarized, stapled, zipped.
# Needs a "Developer ID Application" certificate and:
#   xcrun notarytool store-credentials mail-auth-badge --apple-id <id> --team-id <team>
# If notarization is rejected, stapling fails and the target stops; inspect with
#   xcrun notarytool log <submission-id> --keychain-profile mail-auth-badge
release:
	$(MAKE) build SIGN_ID="$(DEV_ID)" ARCHS="arm64 x86_64" CODESIGN_FLAGS="--options runtime --timestamp"
	codesign --verify --deep --strict --verbose=2 $(APP)
	ditto -c -k --keepParent $(APP) build/notarize.zip
	xcrun notarytool submit build/notarize.zip --keychain-profile "$(NOTARY_PROFILE)" --wait
	rm -f build/notarize.zip
	xcrun stapler staple $(APP)
	spctl --assess --type execute --verbose=2 $(APP)
	rm -f $(ZIP)
	ditto -c -k --sequesterRsrc --keepParent $(APP) $(ZIP)
	@echo "Release archive: $(ZIP)"

clean:
	rm -rf build build-test
