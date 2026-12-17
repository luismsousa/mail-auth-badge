import AppKit

// The app only exists to carry the Mail extension.
_ = NSApplication.shared
let alert = NSAlert()
alert.messageText = "Mail Auth Badge"
alert.informativeText = "Enable it in Mail → Settings → Extensions → Message Security."
alert.runModal()
