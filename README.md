# Mail Auth Badge

An Apple Mail extension (MailKit) that shows whether a received message passed **SPF**, **DKIM** and **DMARC**.

It reads the `Authentication-Results` header your mail provider stamps on each message (RFC 8601). It does no DNS lookups of its own.

- Messages with an `Authentication-Results` header get Mail's signature badge, labelled like `SPF ✓ · DKIM ✓ · DMARC ✗ (fail)`.
- If any check isn't a pass, the badge turns into a warning and a banner with a **Details** button shows the raw clauses.
- Messages without that header get no badge.
- The message body is passed through untouched.

![Screenshot: Mail Auth Badge showing a DMARC warning banner](docs/screenshot.png)
<!-- TODO: add docs/screenshot.png (a message with the badge + banner, Details popover open) -->

## Requirements

- macOS 13+, Xcode installed (`xcode-select -p` should point into `Xcode.app`).
- An **Apple Development** signing certificate (free Apple ID is enough). Mail did not list an ad-hoc signed extension for me.
  Xcode → Settings → Accounts → your Apple ID → Manage Certificates → **+** → Apple Development.
- Apple's **WWDR G3** intermediate certificate in your login keychain. If `security find-identity -v -p codesigning` says `0 valid identities`, download `AppleWWDRCAG3.cer` from <https://www.apple.com/certificateauthority/> and double-click it.

## Install

```sh
security find-identity -v -p codesigning     # copy the 40-char hash of your Apple Development identity
make install SIGN_ID=<that hash>
```

Then quit Mail (⌘Q), reopen it, and enable it under **Mail → Settings → Extensions → Mail Auth Badge** (Message Security).

`make test` runs the parser self-check, `make uninstall` removes everything, `make clean` deletes `build/`.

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
