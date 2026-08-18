import Foundation

struct LogPlateUseCase: Sendable {
    let plates: PlateRepository

    func run(packet: MacroPacket, grams: Double, slot: PlateSlot, day: Date) async throws {
        let s = packet.scaled(grams: grams)
        try await plates.saveLogged(
            LoggedPlate(
                id: UUID(),
                dayKey: IronDayKey.make(day),
                slot: slot,
                title: packet.title,
                kcal: s.kcal,
                protein: s.protein,
                carbs: s.carbs,
                fat: s.fat,
                grams: grams,
                sku: packet.sku
            )
        )
    }
}

struct PlanPlateUseCase: Sendable {
    let plates: PlateRepository

    func run(packet: MacroPacket, grams: Double, slot: PlateSlot, day: Date) async throws {
        let locked = slot == .extra ? PlateSlot.pm : slot
        let s = packet.scaled(grams: grams)
        try await plates.savePlanned(
            PlannedPlate(
                id: UUID(),
                dayKey: IronDayKey.make(day),
                slot: locked,
                title: packet.title,
                kcal: s.kcal,
                protein: s.protein,
                carbs: s.carbs,
                fat: s.fat,
                grams: grams,
                sku: packet.sku
            )
        )
    }
}

struct StashWantedUseCase: Sendable {
    let plates: PlateRepository

    func run(packet: MacroPacket) async throws {
        let existing = try await plates.wanted()
        guard !existing.contains(where: { $0.packet.sku == packet.sku }) else { return }
        try await plates.saveWanted(WantedStock(id: UUID(), packet: packet))
    }
}

struct DayLoadUseCase: Sendable {
    let plates: PlateRepository

    func run(dayKey: String) async throws -> DayLoad {
        let rows = try await plates.logged(on: dayKey)
        return DayLoad(
            kcal: rows.reduce(0) { $0 + $1.kcal },
            protein: rows.reduce(0) { $0 + $1.protein },
            carbs: rows.reduce(0) { $0 + $1.carbs },
            fat: rows.reduce(0) { $0 + $1.fat }
        )
    }
}
