import SwiftUI

enum IronFactory {
    static let store = IronPersistentStore()
    static let plates: any PlateRepository = CoreDataPlateRepository(store: store)
    static let catalog: any CatalogGateway = OpenCatalogGateway()

    static func logPlate() -> LogPlateUseCase { LogPlateUseCase(plates: plates) }
    static func planPlate() -> PlanPlateUseCase { PlanPlateUseCase(plates: plates) }
    static func stashWanted() -> StashWantedUseCase { StashWantedUseCase(plates: plates) }
    static func dayLoad() -> DayLoadUseCase { DayLoadUseCase(plates: plates) }
}

enum ForgeInk {
    static let black = Color(red: 0.067, green: 0.067, blue: 0.067)
    static let steel = Color(red: 0.118, green: 0.118, blue: 0.118)
    static let slag = Color(red: 0.239, green: 0.239, blue: 0.239)
    static let ember = Color(red: 1.0, green: 0.353, blue: 0.122)
    static let chalk = Color(red: 0.961, green: 0.961, blue: 0.961)
    static let dust = Color(red: 0.639, green: 0.639, blue: 0.639)
}
