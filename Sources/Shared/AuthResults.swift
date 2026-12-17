import Foundation

/// SPF/DKIM/DMARC verdicts read from the receiving server's Authentication-Results header (RFC 8601).
/// ponytail: trusts the topmost header; no authserv-id allow-list. Add one if you read mail via an untrusted relay.
struct AuthResults: Codable, Equatable {
    var spf: String?
    var dkim: String?
    var dmarc: String?
    var from: String?
    var detail: [String] = []   // raw clauses, for the details popover

    var allPass: Bool { [spf, dkim, dmarc].allSatisfy { $0 == "pass" } }
    var hasData: Bool { spf != nil || dkim != nil || dmarc != nil }

    var summary: String {
        func f(_ n: String, _ v: String?) -> String {
            "\(n) \(v == "pass" ? "✓" : v == nil ? "?" : "✗ (\(v!))")"
        }
        return [f("SPF", spf), f("DKIM", dkim), f("DMARC", dmarc)].joined(separator: " · ")
    }

    init(rawMessage data: Data) {
        let text = String(decoding: data, as: UTF8.self)
        // Header block ends at first blank line; unfold continuation lines.
        let block = text.components(separatedBy: "\r\n\r\n").first?
            .components(separatedBy: "\n\n").first ?? text
        var headers: [(name: String, value: String)] = []
        for line in block.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline) {
            if let c = line.first, c == " " || c == "\t", !headers.isEmpty {
                headers[headers.count - 1].value += " " + line.trimmingCharacters(in: .whitespaces)
            } else if let i = line.firstIndex(of: ":") {
                headers.append((line[..<i].lowercased(), line[line.index(after: i)...].trimmingCharacters(in: .whitespaces)))
            }
        }
        from = headers.first { $0.name == "from" }.map { Self.address($0.value) }

        guard let ar = headers.first(where: { $0.name == "authentication-results" })?.value else { return }
        // First clause is the authserv-id; the rest are "method=result props".
        for clause in ar.split(separator: ";").dropFirst().map({ $0.trimmingCharacters(in: .whitespaces) }) {
            let parts = clause.split(separator: " ", maxSplits: 1)
            guard let kv = parts.first?.split(separator: "=", maxSplits: 1), kv.count == 2 else { continue }
            let method = kv[0].lowercased(), result = kv[1].lowercased()
            switch method {
            case "spf": spf = spf ?? result
            case "dmarc": dmarc = dmarc ?? result
            case "dkim": if dkim != "pass" { dkim = result }   // any passing signature counts
            default: continue
            }
            detail.append(clause)
        }
    }

    static func address(_ from: String) -> String {
        if let s = from.firstIndex(of: "<"), let e = from.firstIndex(of: ">"), s < e {
            return String(from[from.index(after: s)..<e])
        }
        return from
    }
}
