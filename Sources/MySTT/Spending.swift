import Foundation

@MainActor
enum Spending {
    private static let key = "spending"

    static var week: [(day: Date, cost: Double)] {
        let costs = stored()
        return (0..<7)
            .compactMap { Calendar.current.date(byAdding: .day, value: -$0, to: Date()) }
            .map { (day: $0, cost: costs[name(of: $0)] ?? 0) }
    }

    static func add(_ cost: Double) {
        UserDefaults.standard.set(stored().merging([name(of: Date()): cost], uniquingKeysWith: +), forKey: key)
    }

    private static func stored() -> [String: Double] {
        UserDefaults.standard.dictionary(forKey: key) as? [String: Double] ?? [:]
    }

    private static func name(of day: Date) -> String {
        day.formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day())
    }
}
