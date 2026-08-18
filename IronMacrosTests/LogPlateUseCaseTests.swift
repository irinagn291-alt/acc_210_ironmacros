import XCTest
@testable import IronMacros

final class LogPlateUseCaseTests: XCTestCase {
    func test_givenPacket_whenLoggedAt100g_thenPlateMatchesScaledMacros() async throws {
        let repo = FakePlateRepository()
        let sut = LogPlateUseCase(plates: repo)
        let day = Date(timeIntervalSince1970: 1_700_000_000)

        try await sut.run(packet: SamplePacket.whey, grams: 100, slot: .am, day: day)

        XCTAssertEqual(repo.loggedPlates.count, 1)
        let plate = try XCTUnwrap(repo.loggedPlates.first)
        XCTAssertEqual(plate.kcal, 400, accuracy: 0.01)
        XCTAssertEqual(plate.protein, 80, accuracy: 0.01)
        XCTAssertEqual(plate.slot, .am)
        XCTAssertEqual(plate.dayKey, IronDayKey.make(day))
    }
}

final class DayLoadUseCaseTests: XCTestCase {
    func test_givenTwoPlates_whenDayLoadRuns_thenSumsCaloriesAndProtein() async throws {
        let repo = FakePlateRepository()
        let key = "20240115"
        repo.loggedPlates = [
            LoggedPlate(id: UUID(), dayKey: key, slot: .am, title: "A", kcal: 200, protein: 30, carbs: 10, fat: 5, grams: 50, sku: "a"),
            LoggedPlate(id: UUID(), dayKey: key, slot: .pm, title: "B", kcal: 300, protein: 20, carbs: 40, fat: 10, grams: 80, sku: "b")
        ]
        let sut = DayLoadUseCase(plates: repo)

        let load = try await sut.run(dayKey: key)

        XCTAssertEqual(load.kcal, 500, accuracy: 0.01)
        XCTAssertEqual(load.protein, 50, accuracy: 0.01)
    }
}

final class CatalogCodeSplitterTests: XCTestCase {
    func test_givenOFFLink_whenSplit_thenExtractsDigits() {
        let raw = "https://world.openfoodfacts.org/product/3017620422003"
        let codes = CatalogCodeSplitter.digits(in: raw)
        XCTAssertTrue(codes.contains("3017620422003"))
    }
}

final class StashWantedUseCaseTests: XCTestCase {
    func test_givenDuplicateSKU_whenStash_thenDoesNotDuplicate() async throws {
        let repo = FakePlateRepository()
        repo.wantedStock = [WantedStock(id: UUID(), packet: SamplePacket.whey)]
        let sut = StashWantedUseCase(plates: repo)

        try await sut.run(packet: SamplePacket.whey)

        XCTAssertEqual(repo.wantedStock.count, 1)
    }
}
