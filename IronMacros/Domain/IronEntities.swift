import Foundation

enum PlateSlot: String, CaseIterable, Identifiable, Hashable, Sendable {
    case am, mid, pm, extra
    var id: String { rawValue }
    var stamp: String {
        switch self {
        case .am: "AM"
        case .mid: "MID"
        case .pm: "PM"
        case .extra: "EXTRA"
        }
    }
    var art: String {
        switch self {
        case .am: "PlateAM"
        case .mid: "PlateMID"
        case .pm: "PlatePM"
        case .extra: "PlateAM"
        }
    }
    static var planned: [PlateSlot] { [.am, .mid, .pm] }
}

struct MacroPacket: Hashable, Codable, Identifiable, Sendable {
    var id: String { sku }
    var sku: String
    var title: String
    var brand: String
    var kcal100: Double
    var protein100: Double
    var carbs100: Double
    var fat100: Double
    var fiber100: Double
    var sugar100: Double
    var salt100: Double
    var artURL: String

    func scaled(grams: Double) -> (kcal: Double, protein: Double, carbs: Double, fat: Double) {
        let k = grams / 100
        return (kcal100 * k, protein100 * k, carbs100 * k, fat100 * k)
    }
}

struct LoggedPlate: Hashable, Identifiable, Sendable {
    var id: UUID
    var dayKey: String
    var slot: PlateSlot
    var title: String
    var kcal: Double
    var protein: Double
    var carbs: Double
    var fat: Double
    var grams: Double
    var sku: String
}

struct PlannedPlate: Hashable, Identifiable, Sendable {
    var id: UUID
    var dayKey: String
    var slot: PlateSlot
    var title: String
    var kcal: Double
    var protein: Double
    var carbs: Double
    var fat: Double
    var grams: Double
    var sku: String
}

struct WantedStock: Hashable, Identifiable, Sendable {
    var id: UUID
    var packet: MacroPacket
}

struct LiftGoals: Hashable, Sendable {
    var kcal: Double
    var protein: Double
    var carbs: Double
    var fat: Double
}

struct DayLoad: Hashable, Sendable {
    var kcal: Double
    var protein: Double
    var carbs: Double
    var fat: Double
}

enum IronDayKey {
    static func make(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d%02d%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func date(_ key: String) -> Date {
        guard key.count == 8, let y = Int(key.prefix(4)), let m = Int(key.dropFirst(4).prefix(2)), let d = Int(key.suffix(2)) else {
            return Date()
        }
        return Calendar.current.date(from: DateComponents(year: y, month: m, day: d)) ?? Date()
    }

    static func label(_ key: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.setLocalizedDateFormatFromTemplate("MMMEd")
        return f.string(from: date(key))
    }
}

protocol PlateRepository: Sendable {
    func logged(on dayKey: String) async throws -> [LoggedPlate]
    func planned(on dayKey: String) async throws -> [PlannedPlate]
    func wanted() async throws -> [WantedStock]
    func goals() async throws -> LiftGoals
    func saveLogged(_ plate: LoggedPlate) async throws
    func savePlanned(_ plate: PlannedPlate) async throws
    func saveWanted(_ stock: WantedStock) async throws
    func saveGoals(_ goals: LiftGoals) async throws
    func dropLogged(_ id: UUID) async throws
    func dropPlanned(_ id: UUID) async throws
    func dropWanted(_ id: UUID) async throws
    func kcalByDay(_ keys: [String]) async throws -> [String: Double]
}

protocol CatalogGateway: Sendable {
    func search(_ query: String) async throws -> [MacroPacket]
    func barcode(_ raw: String) async throws -> MacroPacket
}

enum CatalogCodeSplitter {
    static func digits(in raw: String) -> [String] {
        var bag: [String] = []
        if let url = URL(string: raw) {
            bag.append(url.lastPathComponent.filter(\.isNumber))
        }
        raw.split { !$0.isNumber }.map(String.init).filter { (8...14).contains($0.count) }.forEach { bag.append($0) }
        for c in Array(bag) where c.count == 12 { bag.append("0" + c) }
        var seen = Set<String>()
        return bag.filter { !$0.isEmpty && seen.insert($0).inserted }
    }
}
