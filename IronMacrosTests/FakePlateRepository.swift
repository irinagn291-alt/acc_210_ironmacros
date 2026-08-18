import Foundation
@testable import IronMacros

final class FakePlateRepository: PlateRepository, @unchecked Sendable {
    var loggedPlates: [LoggedPlate] = []
    var plannedPlates: [PlannedPlate] = []
    var wantedStock: [WantedStock] = []
    var storedGoals = LiftGoals(kcal: 2400, protein: 180, carbs: 220, fat: 70)

    func logged(on dayKey: String) async throws -> [LoggedPlate] {
        loggedPlates.filter { $0.dayKey == dayKey }
    }

    func planned(on dayKey: String) async throws -> [PlannedPlate] {
        plannedPlates.filter { $0.dayKey == dayKey }
    }

    func wanted() async throws -> [WantedStock] { wantedStock }

    func goals() async throws -> LiftGoals { storedGoals }

    func saveLogged(_ plate: LoggedPlate) async throws { loggedPlates.append(plate) }
    func savePlanned(_ plate: PlannedPlate) async throws { plannedPlates.append(plate) }
    func saveWanted(_ stock: WantedStock) async throws { wantedStock.append(stock) }
    func saveGoals(_ goals: LiftGoals) async throws { storedGoals = goals }
    func dropLogged(_ id: UUID) async throws { loggedPlates.removeAll { $0.id == id } }
    func dropPlanned(_ id: UUID) async throws { plannedPlates.removeAll { $0.id == id } }
    func dropWanted(_ id: UUID) async throws { wantedStock.removeAll { $0.id == id } }
    func kcalByDay(_ keys: [String]) async throws -> [String: Double] {
        Dictionary(grouping: loggedPlates.filter { keys.contains($0.dayKey) }, by: \.dayKey)
            .mapValues { $0.reduce(0) { $0 + $1.kcal } }
    }
}

enum SamplePacket {
    static let whey = MacroPacket(
        sku: "whey-1",
        title: "Whey",
        brand: "Forge",
        kcal100: 400,
        protein100: 80,
        carbs100: 8,
        fat100: 6,
        fiber100: 0,
        sugar100: 2,
        salt100: 0.4,
        artURL: ""
    )
}
