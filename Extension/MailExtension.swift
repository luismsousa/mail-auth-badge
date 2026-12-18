import AppKit
import MailKit

final class MailExtension: NSObject, MEExtension {
    func handlerForMessageSecurity() -> MEMessageSecurityHandler { SecurityHandler.shared }
}

final class SecurityHandler: NSObject, MEMessageSecurityHandler {
    static let shared = SecurityHandler()

    // MARK: Decoding (every incoming message)

    func decodedMessage(forMessageData data: Data) -> MEDecodedMessage? {
        let r = AuthResults(rawMessage: data)
        // MailKit contract: return nil quickly when the extension isn't needed. Messages without an
        // Authentication-Results header (e.g. Exchange) are passed over, not decoded with an empty signer list.
        guard r.hasData, let from = r.from, !from.isEmpty else { return nil }
        let ctx = try? JSONEncoder().encode(r)
        let signers = [MEMessageSigner(
            emailAddresses: [MEEmailAddress(rawString: from)],
            signatureLabel: r.summary, context: ctx)]
        // Never set signingError: Mail's CertificateBanner hits a fatal error ("banner view without a
        // valid error") on a custom NSError and crashes Mail. Failures show via the label + banner below.
        let info = MEMessageSecurityInformation(signers: signers, isEncrypted: false, signingError: nil, encryptionError: nil)
        let banner = r.allPass ? nil
            : MEDecodedMessageBanner(title: r.summary, primaryActionTitle: "Details", dismissable: true)
        // Pass the original bytes back: rawData nil means an empty body.
        return MEDecodedMessage(data: data, securityInformation: info, context: ctx, banner: banner)
    }

    // MARK: Detail views

    func extensionViewController(signers: [MEMessageSigner]) -> MEExtensionViewController? {
        detailController(signers.first?.context)
    }
    func extensionViewController(messageContext context: Data) -> MEExtensionViewController? {
        detailController(context)
    }
    func primaryActionClicked(forMessageContext context: Data, completionHandler: @escaping (MEExtensionViewController?) -> Void) {
        completionHandler(detailController(context))
    }

    private func detailController(_ ctx: Data?) -> MEExtensionViewController {
        let r = ctx.flatMap { try? JSONDecoder().decode(AuthResults.self, from: $0) }
        return DetailViewController(text: r.map { ([$0.summary] + $0.detail).joined(separator: "\n") } ?? "No data")
    }

    // MARK: Encoding (outgoing) — unsupported, we never sign or encrypt.

    func getEncodingStatus(for message: MEMessage, composeContext: MEComposeContext,
                           completionHandler: @escaping (MEOutgoingMessageEncodingStatus) -> Void) {
        completionHandler(MEOutgoingMessageEncodingStatus(canSign: false, canEncrypt: false, securityError: nil, addressesFailingEncryption: []))
    }
    func encode(_ message: MEMessage, composeContext: MEComposeContext,
                completionHandler: @escaping (MEMessageEncodingResult) -> Void) {
        completionHandler(MEMessageEncodingResult(encodedMessage: nil, signingError: nil, encryptionError: nil))
    }
}

final class DetailViewController: MEExtensionViewController {
    private let text: String
    init(text: String) { self.text = text; super.init(nibName: nil, bundle: nil) }
    required init?(coder: NSCoder) { fatalError() }

    override func loadView() {
        let label = NSTextField(wrappingLabelWithString: text)
        label.isSelectable = true
        label.preferredMaxLayoutWidth = 420
        let box = NSView(frame: NSRect(x: 0, y: 0, width: 452, height: 160))
        label.frame = box.bounds.insetBy(dx: 16, dy: 16)
        label.autoresizingMask = [.width, .height]
        box.addSubview(label)
        view = box
        preferredContentSize = box.frame.size
    }
}
