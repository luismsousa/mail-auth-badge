# Mail Auth Badge

An Apple Mail extension (MailKit) that shows whether a received message passed **SPF**, **DKIM** and **DMARC**.

It reads the `Authentication-Results` header your mail provider stamps on each message (RFC 8601). It does no DNS lookups of its own.

- Messages with an `Authentication-Results` header get Mail's signature badge, labelled like `SPF ✓ · DKIM ✓ · DMARC ✗ (fail)`.
- If any check isn't a pass, the label shows which one failed and a banner with a **Details** button shows the raw clauses.
- Messages without that header get no badge.
- The message body is passed through untouched.

![Mail showing "Security: Signed (SPF ✓ · DKIM ✓ · DMARC ✓)" in the message header](docs/screenshot.png)

## Download (no build needed)

1. Download `MailAuthBadge-<version>.zip` from the latest release on the **Releases** page.
2. Unzip it and move `MailAuthBadge.app` to `/Applications` (or `~/Applications`).
3. Open it once. It's signed with a Developer ID and notarized by Apple, so it opens without Gatekeeper warnings.
4. Quit Mail (⌘Q), reopen it, and enable it under **Mail → Settings → Extensions → Mail Auth Badge** (Message Security).

Requires macOS 13 or later, on Apple silicon or Intel. To remove it, turn it off in Mail's settings and delete the app.

## Build from source

### Requirements

- macOS 13+, Xcode installed (`xcode-select -p` should point into `Xcode.app`).
- An **Apple Development** signing certificate (free Apple ID is enough). Mail did not list an ad-hoc signed extension for me.
  Xcode → Settings → Accounts → your Apple ID → Manage Certificates → **+** → Apple Development.
- Apple's **WWDR G3** intermediate certificate in your login keychain. If `security find-identity -v -p codesigning` says `0 valid identities`, download `AppleWWDRCAG3.cer` from <https://www.apple.com/certificateauthority/> and double-click it.

### Install

```sh
security find-identity -v -p codesigning     # copy the 40-char hash of your Apple Development identity
make install SIGN_ID=<that hash>
```

Then quit Mail (⌘Q), reopen it, and enable it under **Mail → Settings → Extensions → Mail Auth Badge** (Message Security).

`make test` runs the parser self-check, `make uninstall` removes everything, `make clean` deletes `build/`.

### Release (maintainers)

`make release` builds a universal binary, signs it with a **Developer ID Application** certificate using the hardened runtime, notarizes it, staples the ticket, and writes `build/MailAuthBadge-<version>.zip`. The version comes from `CFBundleShortVersionString` in `Host/Info.plist`. Before the first release, store notary credentials once:

```sh
xcrun notarytool store-credentials mail-auth-badge --apple-id <Apple ID> --team-id <Team ID>
```

Override `DEV_ID` (identity name or hash) or `NOTARY_PROFILE` if yours differ.

## Limits

- It trusts the first `Authentication-Results` header without checking which server wrote it. Fine behind a normal provider (Gmail, iCloud, Fastmail, ...); add an authserv-id allow-list if mail reaches you through a relay you don't control.
- Mail has no dedicated SPF/DKIM UI for extensions, so the signature badge is the display surface.
- Development certificates expire after a year; re-run `make install` with the new identity.

## Layout

| Path | Purpose |
|---|---|
| `Sources/Shared/AuthResults.swift` | Header parser |
| `Tests/main.swift` | Assert-based parser check |
| `Extension/` | MailKit extension, plist, entitlements |
| `Host/` | Tiny host app that carries the extension |
| `Makefile` | Builds with `swiftc` + `codesign`, no Xcode project |
