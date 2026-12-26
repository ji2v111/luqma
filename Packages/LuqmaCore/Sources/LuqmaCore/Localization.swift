import Foundation

/// Arabic is the source language: the Arabic text is the key, and `table` holds its translation.
/// `L("باقي \(n) سعرة")` looks up "باقي %@ سعرة".
public enum Lang {
    public nonisolated(unsafe) static var table: [String: String] = [:]
    public nonisolated(unsafe) static var isEnglish = false
}

public struct Phrase: ExpressibleByStringInterpolation {
    public var key: String, args: [String]
    public init(stringLiteral v: String) { key = v; args = [] }
    public init(stringInterpolation i: Parts) { key = i.key; args = i.args }
    public struct Parts: StringInterpolationProtocol {
        var key = "", args: [String] = []
        public init(literalCapacity: Int, interpolationCount: Int) {}
        public mutating func appendLiteral(_ s: String) { key += s }
        public mutating func appendInterpolation<T>(_ v: T) { key += "%@"; let s = "\(v)"
            // Without the mark, a minus sign moves to the wrong side of its number inside Arabic text.
            args.append(s.hasPrefix("-") && s.dropFirst().first?.isNumber == true ? "\u{200E}" + s : s)
        }
    }
}

public func L(_ p: Phrase) -> String {
    let text = Lang.isEnglish ? Lang.table[p.key] ?? p.key : p.key
    guard !p.args.isEmpty else { return text }
    let parts = text.components(separatedBy: "%@")
    return parts.enumerated().map { $1 + ($0 < parts.count - 1 && $0 < p.args.count ? p.args[$0] : "") }.joined()
}
/// For text that is stored or listed in Arabic, such as exercise names. Text the user typed passes through unchanged.
public func tr(_ s: String) -> String { Lang.isEnglish ? Lang.table[s] ?? s : s }

extension Food {
    public var title: String { guard Lang.isEnglish else { return name }; let t = tr(name); return t != name ? t : nameEn ?? name }
}
extension Serving {
    /// "حبة (50 غ)" → "Piece (50 g)"
    public var title: String {
        guard Lang.isEnglish else { return label }
        guard label.hasSuffix(" غ)"), let r = label.range(of: " (", options: .backwards) else { return tr(label) }
        return "\(tr(String(label[..<r.lowerBound]))) (\(label[r.upperBound...].dropLast(3)) g)"
    }
}
