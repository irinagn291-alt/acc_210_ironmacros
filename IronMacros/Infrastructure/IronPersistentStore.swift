import CoreData
import Foundation

final class IronPersistentStore: @unchecked Sendable {
    let container: NSPersistentContainer

    init(inMemory: Bool = false) {
        let model = Self.buildModel()
        container = NSPersistentContainer(name: "IronGymStore", managedObjectModel: model)
        if inMemory {
            let d = NSPersistentStoreDescription()
            d.type = NSInMemoryStoreType
            container.persistentStoreDescriptions = [d]
        }
        container.loadPersistentStores { desc, error in
            guard error != nil else { return }
            URLCache.shared.removeAllCachedResponses()
            if let url = desc.url {
                let path = url.path
                for suffix in ["", "-wal", "-shm"] {
                    try? FileManager.default.removeItem(atPath: path + suffix)
                }
            }
        }
        container.viewContext.mergePolicy = NSMergePolicy.mergeByPropertyObjectTrump
        container.viewContext.automaticallyMergesChangesFromParent = true
        seedGoalsIfNeeded()
        seedSimulatorRack()
    }

    var ctx: NSManagedObjectContext { container.viewContext }

    private func seedGoalsIfNeeded() {
        let req = NSFetchRequest<NSManagedObject>(entityName: "CDLiftGoals")
        if (try? ctx.count(for: req)) == 0 {
            let o = NSEntityDescription.insertNewObject(forEntityName: "CDLiftGoals", into: ctx)
            o.setValue(2400.0, forKey: "kcal")
            o.setValue(180.0, forKey: "protein")
            o.setValue(220.0, forKey: "carbs")
            o.setValue(70.0, forKey: "fat")
            try? ctx.save()
        }
    }

    private func seedSimulatorRack() {
        #if targetEnvironment(simulator)
        guard !UserDefaults.standard.bool(forKey: "iron.demo.v2") else { return }
        for name in ["CDLoggedPlate", "CDPlannedPlate", "CDWantedStock"] {
            let wipe = NSFetchRequest<NSManagedObject>(entityName: name)
            (try? ctx.fetch(wipe))?.forEach { ctx.delete($0) }
        }
        let cal = Calendar.current
        let today = Date()
        let yesterday = cal.date(byAdding: .day, value: -1, to: today) ?? today
        let tomorrow = cal.date(byAdding: .day, value: 1, to: today) ?? today
        let later = cal.date(byAdding: .day, value: 2, to: today) ?? today

        func log(_ title: String, _ slot: String, _ kcal: Double, _ p: Double, _ c: Double, _ f: Double, _ grams: Double, _ day: Date) {
            let o = NSEntityDescription.insertNewObject(forEntityName: "CDLoggedPlate", into: ctx)
            o.setValue(UUID(), forKey: "id")
            o.setValue(IronDayKey.make(day), forKey: "dayKey")
            o.setValue(slot, forKey: "slot")
            o.setValue(title, forKey: "title")
            o.setValue(kcal, forKey: "kcal")
            o.setValue(p, forKey: "protein")
            o.setValue(c, forKey: "carbs")
            o.setValue(f, forKey: "fat")
            o.setValue(grams, forKey: "grams")
            o.setValue(title, forKey: "sku")
        }
        func plan(_ title: String, _ slot: String, _ kcal: Double, _ p: Double, _ c: Double, _ f: Double, _ grams: Double, _ day: Date) {
            let o = NSEntityDescription.insertNewObject(forEntityName: "CDPlannedPlate", into: ctx)
            o.setValue(UUID(), forKey: "id")
            o.setValue(IronDayKey.make(day), forKey: "dayKey")
            o.setValue(slot, forKey: "slot")
            o.setValue(title, forKey: "title")
            o.setValue(kcal, forKey: "kcal")
            o.setValue(p, forKey: "protein")
            o.setValue(c, forKey: "carbs")
            o.setValue(f, forKey: "fat")
            o.setValue(grams, forKey: "grams")
            o.setValue(title, forKey: "sku")
        }
        func wish(_ sku: String, _ title: String, _ art: String, _ kcal: Double, _ p: Double, _ c: Double, _ f: Double) {
            let packet = MacroPacket(sku: sku, title: title, brand: "FORGE", kcal100: kcal, protein100: p, carbs100: c, fat100: f, fiber100: 2, sugar100: 3, salt100: 0.3, artURL: art)
            let o = NSEntityDescription.insertNewObject(forEntityName: "CDWantedStock", into: ctx)
            o.setValue(UUID(), forKey: "id")
            o.setValue(try? JSONEncoder().encode(packet), forKey: "payload")
        }

        log("OAT SLAM", "am", 380, 14, 62, 8, 110, today)
        log("CHICKEN PLATE", "mid", 540, 48, 22, 18, 280, today)
        log("RICE LOAD", "pm", 610, 18, 92, 12, 350, today)
        log("WHEY SHAKE", "extra", 180, 32, 8, 2, 80, today)
        log("EGG SET", "am", 290, 20, 2, 22, 140, yesterday)
        plan("TOAST SET", "am", 320, 10, 48, 10, 90, tomorrow)
        plan("STEAK PLATE", "pm", 620, 52, 8, 42, 220, tomorrow)
        plan("PASTA LOAD", "mid", 580, 20, 86, 14, 320, later)
        wish("bar", "IRON BAR", "TubBar", 390, 28, 32, 14)
        wish("tonic", "EMBER TONIC", "TubTonic", 15, 0, 2, 0)
        wish("nuts", "NUT BAG", "TubNuts", 580, 18, 22, 48)
        wish("oats", "OAT SLAM", "TubOats", 380, 14, 62, 8)
        wish("rice", "RICE LOAD", "TubRice", 360, 8, 78, 2)
        wish("chicken", "CHICKEN PLATE", "TubChicken", 165, 31, 0, 4)
        try? ctx.save()
        UserDefaults.standard.set(true, forKey: "iron.demo.v2")
        #endif
    }

    static func buildModel() -> NSManagedObjectModel {
        let model = NSManagedObjectModel()
        let logged = entity("CDLoggedPlate", attrs: [
            ("id", .UUIDAttributeType),
            ("dayKey", .stringAttributeType),
            ("slot", .stringAttributeType),
            ("title", .stringAttributeType),
            ("kcal", .doubleAttributeType),
            ("protein", .doubleAttributeType),
            ("carbs", .doubleAttributeType),
            ("fat", .doubleAttributeType),
            ("grams", .doubleAttributeType),
            ("sku", .stringAttributeType)
        ])
        let planned = entity("CDPlannedPlate", attrs: [
            ("id", .UUIDAttributeType),
            ("dayKey", .stringAttributeType),
            ("slot", .stringAttributeType),
            ("title", .stringAttributeType),
            ("kcal", .doubleAttributeType),
            ("protein", .doubleAttributeType),
            ("carbs", .doubleAttributeType),
            ("fat", .doubleAttributeType),
            ("grams", .doubleAttributeType),
            ("sku", .stringAttributeType)
        ])
        let wanted = entity("CDWantedStock", attrs: [
            ("id", .UUIDAttributeType),
            ("payload", .binaryDataAttributeType)
        ])
        let goals = entity("CDLiftGoals", attrs: [
            ("kcal", .doubleAttributeType),
            ("protein", .doubleAttributeType),
            ("carbs", .doubleAttributeType),
            ("fat", .doubleAttributeType)
        ])
        model.entities = [logged, planned, wanted, goals]
        return model
    }

    private static func entity(_ name: String, attrs: [(String, NSAttributeType)]) -> NSEntityDescription {
        let e = NSEntityDescription()
        e.name = name
        e.managedObjectClassName = "NSManagedObject"
        e.properties = attrs.map { n, t in
            let a = NSAttributeDescription()
            a.name = n
            a.attributeType = t
            a.isOptional = t == .UUIDAttributeType || t == .binaryDataAttributeType || t == .stringAttributeType
            return a
        }
        return e
    }
}

struct CoreDataPlateRepository: PlateRepository, @unchecked Sendable {
    let store: IronPersistentStore

    func logged(on dayKey: String) async throws -> [LoggedPlate] {
        try await onCtx {
            let req = NSFetchRequest<NSManagedObject>(entityName: "CDLoggedPlate")
            req.predicate = NSPredicate(format: "dayKey == %@", dayKey)
            return try store.ctx.fetch(req).compactMap(Self.mapLogged)
        }
    }

    func planned(on dayKey: String) async throws -> [PlannedPlate] {
        try await onCtx {
            let req = NSFetchRequest<NSManagedObject>(entityName: "CDPlannedPlate")
            req.predicate = NSPredicate(format: "dayKey == %@", dayKey)
            return try store.ctx.fetch(req).compactMap(Self.mapPlanned)
        }
    }

    func wanted() async throws -> [WantedStock] {
        try await onCtx {
            let req = NSFetchRequest<NSManagedObject>(entityName: "CDWantedStock")
            return try store.ctx.fetch(req).compactMap { o in
                guard let id = o.value(forKey: "id") as? UUID,
                      let data = o.value(forKey: "payload") as? Data,
                      let packet = try? JSONDecoder().decode(MacroPacket.self, from: data) else { return nil }
                return WantedStock(id: id, packet: packet)
            }
        }
    }

    func goals() async throws -> LiftGoals {
        try await onCtx {
            let req = NSFetchRequest<NSManagedObject>(entityName: "CDLiftGoals")
            guard let o = try store.ctx.fetch(req).first else {
                return LiftGoals(kcal: 2400, protein: 180, carbs: 220, fat: 70)
            }
            return LiftGoals(
                kcal: o.value(forKey: "kcal") as? Double ?? 2400,
                protein: o.value(forKey: "protein") as? Double ?? 180,
                carbs: o.value(forKey: "carbs") as? Double ?? 220,
                fat: o.value(forKey: "fat") as? Double ?? 70
            )
        }
    }

    func saveLogged(_ plate: LoggedPlate) async throws {
        try await onCtx {
            let o = NSEntityDescription.insertNewObject(forEntityName: "CDLoggedPlate", into: store.ctx)
            o.setValue(plate.id, forKey: "id")
            o.setValue(plate.dayKey, forKey: "dayKey")
            o.setValue(plate.slot.rawValue, forKey: "slot")
            o.setValue(plate.title, forKey: "title")
            o.setValue(plate.kcal, forKey: "kcal")
            o.setValue(plate.protein, forKey: "protein")
            o.setValue(plate.carbs, forKey: "carbs")
            o.setValue(plate.fat, forKey: "fat")
            o.setValue(plate.grams, forKey: "grams")
            o.setValue(plate.sku, forKey: "sku")
            try persist()
        }
    }

    func savePlanned(_ plate: PlannedPlate) async throws {
        try await onCtx {
            let o = NSEntityDescription.insertNewObject(forEntityName: "CDPlannedPlate", into: store.ctx)
            o.setValue(plate.id, forKey: "id")
            o.setValue(plate.dayKey, forKey: "dayKey")
            o.setValue(plate.slot.rawValue, forKey: "slot")
            o.setValue(plate.title, forKey: "title")
            o.setValue(plate.kcal, forKey: "kcal")
            o.setValue(plate.protein, forKey: "protein")
            o.setValue(plate.carbs, forKey: "carbs")
            o.setValue(plate.fat, forKey: "fat")
            o.setValue(plate.grams, forKey: "grams")
            o.setValue(plate.sku, forKey: "sku")
            try persist()
        }
    }

    func saveWanted(_ stock: WantedStock) async throws {
        try await onCtx {
            let o = NSEntityDescription.insertNewObject(forEntityName: "CDWantedStock", into: store.ctx)
            o.setValue(stock.id, forKey: "id")
            o.setValue(try JSONEncoder().encode(stock.packet), forKey: "payload")
            try persist()
        }
    }

    func saveGoals(_ goals: LiftGoals) async throws {
        try await onCtx {
            let req = NSFetchRequest<NSManagedObject>(entityName: "CDLiftGoals")
            let o = try store.ctx.fetch(req).first ?? NSEntityDescription.insertNewObject(forEntityName: "CDLiftGoals", into: store.ctx)
            o.setValue(goals.kcal, forKey: "kcal")
            o.setValue(goals.protein, forKey: "protein")
            o.setValue(goals.carbs, forKey: "carbs")
            o.setValue(goals.fat, forKey: "fat")
            try persist()
        }
    }

    func dropLogged(_ id: UUID) async throws {
        try await onCtx { try drop("CDLoggedPlate", id) }
    }

    func dropPlanned(_ id: UUID) async throws {
        try await onCtx { try drop("CDPlannedPlate", id) }
    }

    func dropWanted(_ id: UUID) async throws {
        try await onCtx { try drop("CDWantedStock", id) }
    }

    func kcalByDay(_ keys: [String]) async throws -> [String: Double] {
        try await onCtx {
            let req = NSFetchRequest<NSManagedObject>(entityName: "CDLoggedPlate")
            req.predicate = NSPredicate(format: "dayKey IN %@", keys)
            var map: [String: Double] = [:]
            for o in try store.ctx.fetch(req) {
                guard let k = o.value(forKey: "dayKey") as? String else { continue }
                map[k, default: 0] += o.value(forKey: "kcal") as? Double ?? 0
            }
            return map
        }
    }

    private func drop(_ entity: String, _ id: UUID) throws {
        let req = NSFetchRequest<NSManagedObject>(entityName: entity)
        req.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        try store.ctx.fetch(req).forEach(store.ctx.delete)
        try persist()
    }

    private func persist() throws {
        do {
            try store.ctx.save()
        } catch {
            URLCache.shared.removeAllCachedResponses()
            try store.ctx.save()
        }
    }

    private func onCtx<T: Sendable>(_ work: @escaping @Sendable () throws -> T) async throws -> T {
        try await store.ctx.perform { try work() }
    }

    private static func mapLogged(_ o: NSManagedObject) -> LoggedPlate? {
        guard let id = o.value(forKey: "id") as? UUID,
              let day = o.value(forKey: "dayKey") as? String,
              let slotRaw = o.value(forKey: "slot") as? String,
              let slot = PlateSlot(rawValue: slotRaw),
              let title = o.value(forKey: "title") as? String else { return nil }
        return LoggedPlate(
            id: id, dayKey: day, slot: slot, title: title,
            kcal: o.value(forKey: "kcal") as? Double ?? 0,
            protein: o.value(forKey: "protein") as? Double ?? 0,
            carbs: o.value(forKey: "carbs") as? Double ?? 0,
            fat: o.value(forKey: "fat") as? Double ?? 0,
            grams: o.value(forKey: "grams") as? Double ?? 0,
            sku: o.value(forKey: "sku") as? String ?? ""
        )
    }

    private static func mapPlanned(_ o: NSManagedObject) -> PlannedPlate? {
        guard let id = o.value(forKey: "id") as? UUID,
              let day = o.value(forKey: "dayKey") as? String,
              let slotRaw = o.value(forKey: "slot") as? String,
              let slot = PlateSlot(rawValue: slotRaw),
              let title = o.value(forKey: "title") as? String else { return nil }
        return PlannedPlate(
            id: id, dayKey: day, slot: slot, title: title,
            kcal: o.value(forKey: "kcal") as? Double ?? 0,
            protein: o.value(forKey: "protein") as? Double ?? 0,
            carbs: o.value(forKey: "carbs") as? Double ?? 0,
            fat: o.value(forKey: "fat") as? Double ?? 0,
            grams: o.value(forKey: "grams") as? Double ?? 0,
            sku: o.value(forKey: "sku") as? String ?? ""
        )
    }
}
