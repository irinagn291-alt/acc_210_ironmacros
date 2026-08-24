import SwiftUI

enum IronShelf {
    static let stock: [MacroPacket] = [
        pack("whey", "WHEY BRICK", "TubBar", 410, 80, 6, 5),
        pack("pre", "PRE-LIFT SHOT", "TubTonic", 8, 0, 2, 0),
        pack("mix", "LIFT MIX", "TubNuts", 540, 22, 16, 42),
        pack("oats", "OAT SLAM", "TubOats", 355, 13, 59, 7),
        pack("rice", "RICE LOAD", "TubRice", 348, 7, 77, 1),
        pack("chicken", "CHICKEN PLATE", "TubChicken", 171, 32, 0, 4)
    ]

    static func match(_ q: String) -> [MacroPacket] {
        let n = q.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !n.isEmpty else { return stock }
        return stock.filter { $0.title.lowercased().contains(n) || $0.sku.lowercased().contains(n) }
    }

    private static func pack(_ sku: String, _ title: String, _ art: String, _ kcal: Double, _ p: Double, _ c: Double, _ f: Double) -> MacroPacket {
        MacroPacket(sku: sku, title: title, brand: "FORGE", kcal100: kcal, protein100: p, carbs100: c, fat100: f, fiber100: 2, sugar100: 3, salt100: 0.4, artURL: art)
    }
}

@Observable
@MainActor
final class CatalogSearchModel {
    var query = ""
    var hits: [MacroPacket] = IronShelf.stock
    var busy = false
    var miss = ""
    func seek() async {
        miss = ""
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if q.isEmpty {
            hits = IronShelf.stock
            return
        }
        busy = true
        defer { busy = false }
        do {
            let remote = try await IronFactory.catalog.search(q)
            hits = remote.isEmpty ? IronShelf.match(q) : remote
            if hits.isEmpty { miss = "NO HITS"; hits = IronShelf.stock }
        } catch {
            miss = "MISSED REP"
            hits = IronShelf.match(q)
        }
    }
}

struct CatalogSearchView: View {
    @Environment(IronCoordinator.self) private var coordinator
    @State private var model = CatalogSearchModel()

    var body: some View {
        ZStack {
            ForgeInk.black.ignoresSafeArea()
            VStack {
                HStack {
                    TextField("SEARCH LABEL", text: $model.query)
                        .textInputAutocapitalization(.characters)
                        .padding(10)
                        .background(ForgeInk.steel)
                        .foregroundStyle(ForgeInk.chalk)
                    Button { Task { await model.seek() } } label: {
                        Text("GO")
                            .font(.system(.headline, weight: .black))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(ForgeInk.ember)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .padding()
                if model.busy { ProgressView().tint(ForgeInk.ember) }
                else if !model.miss.isEmpty { Text(model.miss).font(.system(.caption, weight: .black)).foregroundStyle(ForgeInk.ember) }
                else if model.hits.isEmpty {
                    Spacer()
                    Image("EmptyRack").resizable().scaledToFit().padding(48)
                    Text("NO HITS").font(.system(.caption, weight: .black)).foregroundStyle(ForgeInk.dust)
                    Spacer()
                } else {
                    ScrollView {
                        VStack(spacing: 8) {
                            ForEach(model.hits) { p in
                                Button { coordinator.open(.facts(p)) } label: {
                                    HStack {
                                        TubFace(url: p.artURL).frame(width: 52, height: 52)
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(p.title).font(.system(.body, weight: .bold)).foregroundStyle(ForgeInk.chalk).lineLimit(2)
                                            Text("\(Int(p.kcal100)) KCAL / 100G").font(.system(.caption2, weight: .heavy)).foregroundStyle(ForgeInk.dust)
                                        }
                                        Spacer(minLength: 0)
                                    }
                                    .padding(12)
                                    .background(ForgeInk.steel)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal)
                        .padding(.bottom, 20)
                    }
                }
            }
        }
        .navigationTitle("LOG")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { if model.hits.isEmpty { model.hits = IronShelf.stock } }
    }
}

struct RackScanView: View {
    @Environment(IronCoordinator.self) private var coordinator
    @State private var typed = ""
    @State private var miss = ""
    @State private var busy = false
    @State private var snap = 0

    var body: some View {
        ZStack {
            ForgeInk.black.ignoresSafeArea()
            VStack {
                ZStack {
                    if RackOptics.live {
                        RackLens(snapTick: $snap, hit: { raw in Task { await lock(raw) } }, miss: { miss = $0 })
                    } else {
                        ForgeInk.steel
                        VStack(spacing: 10) {
                            Text("HOLD THE BARCODE IN FRAME").font(.system(.caption, weight: .black)).foregroundStyle(ForgeInk.ember)
                            Text("NO LENS — TAP A RACK SAMPLE").font(.system(.caption2, weight: .heavy)).foregroundStyle(ForgeInk.dust)
                            HStack {
                                ForEach(RackChips.plates, id: \.code) { row in
                                    Button { Task { await lock(row.code) } } label: {
                                        Text(row.name)
                                            .font(.system(.caption2, weight: .black))
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 8)
                                            .background(ForgeInk.ember)
                                            .foregroundStyle(.black)
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    Rectangle().stroke(ForgeInk.ember, lineWidth: 4).padding(18)
                }
                .padding()
                .frame(maxHeight: 380)
                HStack {
                    TextField("EAN", text: $typed)
                        .padding(8)
                        .background(ForgeInk.steel)
                        .keyboardType(.numberPad)
                        .onSubmit { Task { await lock(typed) } }
                    if RackOptics.live {
                        Button { snap += 1 } label: {
                            Text("SNAP")
                                .font(.system(.caption, weight: .black))
                                .foregroundStyle(.black)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .background(ForgeInk.ember)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    Button("LOCK") { Task { await lock(typed) } }
                        .foregroundStyle(ForgeInk.ember)
                        .disabled(busy)
                }
                .padding()
                if busy { ProgressView().tint(ForgeInk.ember) }
                if !miss.isEmpty { Text(miss).foregroundStyle(ForgeInk.ember) }
                Spacer()
            }
        }
        .navigationTitle("SCAN")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func lock(_ raw: String) async {
        guard !busy else { return }
        busy = true
        miss = ""
        defer { busy = false }
        do {
            let p = try await IronFactory.catalog.barcode(raw)
            coordinator.open(.facts(p))
        } catch {
            miss = "MISSED REP"
        }
    }
}

struct SupplementFactsView: View {
    let packet: MacroPacket
    @Environment(IronCoordinator.self) private var coordinator

    var body: some View {
        ZStack {
            ForgeInk.black.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    TubFace(url: packet.artURL).frame(height: 220)
                    Text(packet.title).font(.system(.title2, weight: .black)).foregroundStyle(ForgeInk.chalk)
                    Text(packet.brand).foregroundStyle(ForgeInk.dust)
                    fact("CALORIES", "\(Int(packet.kcal100))")
                    fact("PROTEIN", String(format: "%.1f g", packet.protein100))
                    fact("CARBS", String(format: "%.1f g", packet.carbs100))
                    fact("FAT", String(format: "%.1f g", packet.fat100))
                    fact("FIBER", String(format: "%.1f g", packet.fiber100))
                    fact("SUGAR", String(format: "%.1f g", packet.sugar100))
                    fact("SALT", String(format: "%.1f g", packet.salt100))
                    Button { coordinator.open(.assign(packet)) } label: {
                        Text("LOG THIS SET")
                            .font(.system(.headline, weight: .black))
                            .frame(maxWidth: .infinity)
                            .padding(14)
                            .background(ForgeInk.ember)
                            .foregroundStyle(.black)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Button("PLAN A PLATE") { coordinator.open(.assign(packet)) }.foregroundStyle(ForgeInk.ember)
                    Button("TAG WISHLIST") { coordinator.open(.assign(packet)) }.foregroundStyle(ForgeInk.dust)
                }
                .padding(16)
            }
        }
        .navigationTitle("FACTS")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func fact(_ k: String, _ v: String) -> some View {
        HStack {
            Text(k).font(.system(.caption, weight: .black)).foregroundStyle(ForgeInk.dust)
            Spacer()
            Text(v).font(.system(.body, weight: .heavy)).foregroundStyle(ForgeInk.chalk)
        }
        .padding(.vertical, 6)
        .overlay(alignment: .bottom) { Rectangle().fill(ForgeInk.slag).frame(height: 2) }
    }
}

struct AssignPlateView: View {
    let packet: MacroPacket
    @Environment(IronCoordinator.self) private var coordinator
    @State private var grams = 100.0
    @State private var slot: PlateSlot = .mid
    @State private var day = Date()
    @State private var slam = ""

    var body: some View {
        ZStack {
            ForgeInk.black.ignoresSafeArea()
            VStack(spacing: 16) {
                Text(packet.title).font(.system(.title3, weight: .black)).foregroundStyle(ForgeInk.chalk).multilineTextAlignment(.center)
                Slider(value: $grams, in: 40...500, step: 10).tint(ForgeInk.ember)
                Text("\(Int(grams)) G").font(.system(.headline, weight: .black)).foregroundStyle(ForgeInk.ember)
                Picker("SLOT", selection: $slot) {
                    ForEach(PlateSlot.allCases) { Text($0.stamp).tag($0) }
                }
                .pickerStyle(.segmented)
                DatePicker("DAY", selection: $day, displayedComponents: .date).tint(ForgeInk.ember)
                Button {
                    Task {
                        try? await IronFactory.logPlate().run(packet: packet, grams: grams, slot: slot, day: day)
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.45)) { slam = "LOGGED" }
                        coordinator.slam(to: .eaten)
                    }
                } label: {
                    Text("LOG SET")
                        .font(.system(.headline, weight: .black))
                        .frame(maxWidth: .infinity)
                        .padding(14)
                        .background(ForgeInk.ember)
                        .foregroundStyle(.black)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Button("PLAN PLATE") {
                    Task {
                        try? await IronFactory.planPlate().run(packet: packet, grams: grams, slot: slot, day: day)
                        slam = "PLANNED"
                        coordinator.slam(to: .plan)
                    }
                }
                .foregroundStyle(ForgeInk.ember)
                Button("TAG WISH") {
                    Task {
                        try? await IronFactory.stashWanted().run(packet: packet)
                        slam = "TAGGED"
                        coordinator.slam(to: .wish)
                    }
                }
                .foregroundStyle(ForgeInk.dust)
                if !slam.isEmpty {
                    Text(slam).font(.system(.largeTitle, weight: .black)).foregroundStyle(ForgeInk.ember).rotationEffect(.degrees(-8))
                }
                Spacer()
            }
            .padding(18)
        }
        .navigationTitle("ASSIGN")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            slot = coordinator.seedSlot
            day = coordinator.seedDay
        }
    }
}

@Observable
@MainActor
final class WantedRackModel {
    var stocks: [WantedStock] = []
    func refresh() async { stocks = (try? await IronFactory.plates.wanted()) ?? [] }
    func drop(_ id: UUID) async {
        try? await IronFactory.plates.dropWanted(id)
        await refresh()
    }
}

struct WantedRackView: View {
    @Environment(IronCoordinator.self) private var coordinator
    @State private var model = WantedRackModel()

    var body: some View {
        ZStack {
            ForgeInk.black.ignoresSafeArea()
            if model.stocks.isEmpty {
                VStack {
                    Spacer()
                    Image("EmptyRack").resizable().scaledToFit().padding(40)
                    Text("NOTHING TAGGED").font(.system(.headline, weight: .black)).foregroundStyle(ForgeInk.dust)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(model.stocks) { s in
                    Button { coordinator.open(.wanted(s.id)) } label: {
                        HStack {
                            TubFace(url: s.packet.artURL).frame(width: 40, height: 40)
                            Text(s.packet.title).font(.system(.body, weight: .bold)).foregroundStyle(ForgeInk.chalk)
                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(ForgeInk.steel)
                }
                .scrollContentBackground(.hidden)
            }
        }
        .navigationTitle("WISH")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { coordinator.open(.catalog) } label: { Image(systemName: "plus").foregroundStyle(ForgeInk.ember) }
            }
        }
        .task(id: coordinator.rackTick) { await model.refresh() }
    }
}

struct WantedDetailView: View {
    let id: UUID
    @Environment(IronCoordinator.self) private var coordinator
    @State private var stock: WantedStock?

    var body: some View {
        ZStack {
            ForgeInk.black.ignoresSafeArea()
            if let stock {
                VStack(spacing: 16) {
                    TubFace(url: stock.packet.artURL).frame(width: 160, height: 160)
                    Text(stock.packet.title).font(.system(.title3, weight: .black)).foregroundStyle(ForgeInk.chalk).multilineTextAlignment(.center)
                    Button { coordinator.open(.assign(stock.packet)) } label: {
                        Text("ASSIGN")
                            .font(.system(.headline, weight: .black))
                            .frame(maxWidth: .infinity)
                            .padding(14)
                            .background(ForgeInk.ember)
                            .foregroundStyle(.black)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Button("DROP TAG") {
                        Task {
                            try? await IronFactory.plates.dropWanted(id)
                            coordinator.slam(to: .wish)
                        }
                    }
                        .foregroundStyle(ForgeInk.ember)
                    Spacer()
                }
                .padding(20)
            } else {
                Text("TAG GONE").font(.system(.caption, weight: .black)).foregroundStyle(ForgeInk.dust)
            }
        }
        .navigationTitle("TAG")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            stock = try? await IronFactory.plates.wanted().first { $0.id == id }
        }
    }
}

struct MoreForgeView: View {
    @State private var goals = LiftGoals(kcal: 2400, protein: 180, carbs: 220, fat: 70)

    var body: some View {
        Form {
            Section("TARGETS") {
                stepper("KCAL", $goals.kcal, 1400...4000)
                stepper("PROTEIN", $goals.protein, 80...250)
                stepper("CARBS", $goals.carbs, 40...420)
                stepper("FAT", $goals.fat, 20...150)
            }
            Section("SUPPORT") {
                Link("CONTACT US", destination: ForgeGate.desk)
                    .foregroundStyle(ForgeInk.ember)
                    .listRowBackground(ForgeInk.steel)
            }
        }
        .scrollContentBackground(.hidden)
        .background(ForgeInk.black)
        .navigationTitle("MORE")
        .navigationBarTitleDisplayMode(.inline)
        .task { goals = (try? await IronFactory.plates.goals()) ?? goals }
        .onChange(of: goals) { _, g in
            Task { try? await IronFactory.plates.saveGoals(g) }
        }
    }

    private func stepper(_ name: String, _ value: Binding<Double>, _ range: ClosedRange<Double>) -> some View {
        Stepper("\(name) \(Int(value.wrappedValue))", value: value, in: range, step: 5)
            .foregroundStyle(ForgeInk.chalk)
            .listRowBackground(ForgeInk.steel)
    }
}
