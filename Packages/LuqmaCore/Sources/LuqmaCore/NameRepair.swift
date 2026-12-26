import Foundation

/// Finds the food behind a misheard or misspelt name: "كبسه دجاد" is "كبسة دجاج". The web app has the same rules in web/src/names.js.
public final class NameRepair {
    private var words: [[Unicode.Scalar]] = [], known: Set<String> = []
    private let names: [(name: String, joined: [Unicode.Scalar])]
    /// Letters that sound alike, or that people write for one another.
    static let alike = ["ثسصز", "ذدضظز", "تطث", "قكغجخ", "هحخ", "اعه", "يا", "وا", "بف", "نم"].map { Set($0.unicodeScalars) }

    public init(_ list: [String]) {
        var seen = Set<String>()
        for n in list { for w in TextNorm.fold(n).split(separator: " ") where w.count > 2 && seen.insert(String(w)).inserted { words.append(Array(w.unicodeScalars)) } }
        known = seen
        names = list.map { ($0, Array(TextNorm.fold($0).replacingOccurrences(of: " ", with: "").unicodeScalars)) }.filter { $0.1.count > 4 }
    }

    /// Edits between two words; a letter that sounds alike counts half. Stops early past `most`.
    static func distance(_ a: [Unicode.Scalar], _ b: [Unicode.Scalar], most: Double) -> Double {
        if Double(abs(a.count - b.count)) > most { return .infinity }
        var row = (0...b.count).map(Double.init)
        for i in 0..<a.count {
            var diagonal = row[0], least = Double(i + 1)
            row[0] = least
            for j in 0..<b.count {
                let swap = a[i] == b[j] ? 0 : alike.contains { $0.contains(a[i]) && $0.contains(b[j]) } ? 0.5 : 1
                let new = min(diagonal + swap, row[j] + 1, row[j + 1] + 1)
                diagonal = row[j + 1]; row[j + 1] = new; least = min(least, new)
            }
            if least > most { return .infinity }
        }
        return row[b.count]
    }
    static func room(_ length: Int) -> Double { length < 3 ? 0 : length == 3 ? 0.5 : length < 7 ? 1 : 2 }

    /// The words of `query` that no food has are swapped for near ones; the cheapest swap that `hit` knows wins. Nil when nothing needs or allows repair.
    public func fix(_ query: String, most: Double = 2, hit: (String) -> Food?) -> Food? {
        let q = TextNorm.fold(query).split(separator: " ").map { $0.count > 4 && $0.hasPrefix("ال") ? String($0.dropFirst(2)) : String($0) }
        guard !q.isEmpty, q.count < 6 else { return nil }
        var ways: [(cost: Double, words: [String])] = [(0, [])]
        for w in q {
            let a = Array(w.unicodeScalars), room = min(most, Self.room(a.count))
            let near: [(Double, String)] = known.contains(w) ? [(0, w)] : words.compactMap { b in
                let d = Self.distance(a, b, most: room); return d <= room ? (d, String(String.UnicodeScalarView(b))) : nil
            }
            let best = near.sorted { ($0.0, $0.1) < ($1.0, $1.1) }.prefix(6)
            ways = ways.flatMap { x in best.map { (x.cost + $0.0, x.words + [$0.1]) } }.sorted { $0.cost < $1.cost }
            ways = Array(ways.prefix(60))
        }
        for x in ways where x.cost > 0 && x.cost <= most { if let f = hit(x.words.joined(separator: " ")) { return f } }
        // Words heard as one, or one as two: "شاور ما دجاج".
        let whole = Array(q.joined().unicodeScalars), room = min(most, 1)
        guard whole.count > 4 else { return nil }
        var best: (Double, String)?
        for n in names { let d = Self.distance(whole, n.joined, most: room); if d <= room, d < best?.0 ?? .infinity { best = (d, n.name) } }
        return best.flatMap { hit($0.1) }
    }
}
