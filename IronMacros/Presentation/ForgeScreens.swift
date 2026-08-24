import SwiftUI
import UIKit

struct PunchDigits: View {
    let value: Int
    @State private var shown = 0
    var body: some View {
        Text("\(shown)")
            .font(.system(size: 72, weight: .black, design: .default))
            .foregroundStyle(ForgeInk.chalk)
            .contentTransition(.numericText())
            .onAppear {
                withAnimation(.easeOut(duration: 0.95)) { shown = value }
            }
            .onChange(of: value) { _, v in
                withAnimation(.easeOut(duration: 0.55)) { shown = v }
            }
    }
}

struct SlamBar: View {
    var title: String
    var value: Double
    var cap: Double
    var tall: Bool = false
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).font(.system(tall ? .title3 : .caption, weight: .heavy)).foregroundStyle(ForgeInk.chalk)
                Spacer()
                Text("\(Int(value)) / \(Int(cap))").font(.system(.caption, design: .monospaced)).foregroundStyle(ForgeInk.dust)
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Rectangle().fill(ForgeInk.slag)
                    Rectangle().fill(ForgeInk.ember)
                        .frame(width: g.size.width * min(cap == 0 ? 0 : value / cap, 1))
                }
            }
            .frame(height: tall ? 22 : 10)
        }
    }
}

struct TubFace: View {
    let url: String
    var body: some View {
        Color.clear.overlay {
            if url.hasPrefix("http"), let u = URL(string: url) {
                AsyncImage(url: u) { p in
                    switch p {
                    case .success(let i): i.resizable().scaledToFit()
                    default: Image("TubGhost").resizable().scaledToFit()
                    }
                }
            } else if let img = UIImage(named: url) {
                Image(uiImage: img).resizable().scaledToFit()
            } else {
                Image("TubGhost").resizable().scaledToFit()
            }
        }
        .clipped()
    }
}

@Observable
@MainActor
final class CaloriesForgeModel {
    var load = DayLoad(kcal: 0, protein: 0, carbs: 0, fat: 0)
    var goals = LiftGoals(kcal: 2400, protein: 180, carbs: 220, fat: 70)
    var week: [(String, Double)] = []

    func refresh() async {
        let key = IronDayKey.make(Date())
        load = (try? await IronFactory.dayLoad().run(dayKey: key)) ?? load
        goals = (try? await IronFactory.plates.goals()) ?? goals
        let days = (0..<7).compactMap { Calendar.current.date(byAdding: .day, value: -$0, to: Date()) }.reversed()
        let keys = days.map(IronDayKey.make)
        let map = (try? await IronFactory.plates.kcalByDay(keys)) ?? [:]
        week = keys.map { ($0, map[$0] ?? 0) }
    }
}

struct CaloriesForgeView: View {
    @Environment(IronCoordinator.self) private var coordinator
    @State private var model = CaloriesForgeModel()

    var body: some View {
        ZStack {
            ForgeInk.black.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    PunchDigits(value: Int(model.load.kcal.rounded()))
                    Text("/ \(Int(model.goals.kcal)) KCAL").font(.system(.caption, weight: .heavy)).foregroundStyle(ForgeInk.ember)
                    SlamBar(title: "PROTEIN", value: model.load.protein, cap: model.goals.protein, tall: true)
                    SlamBar(title: "CARBS", value: model.load.carbs, cap: model.goals.carbs)
                    SlamBar(title: "FAT", value: model.load.fat, cap: model.goals.fat)
                    HStack(alignment: .bottom, spacing: 8) {
                        ForEach(model.week, id: \.0) { item in
                            let h = max(8, min(90, (item.1 / max(model.goals.kcal, 1)) * 90))
                            VStack {
                                Rectangle().fill(ForgeInk.ember).frame(width: 14, height: h)
                                Text(IronDayKey.label(item.0).prefix(2)).font(.system(size: 9, weight: .bold)).foregroundStyle(ForgeInk.dust)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .frame(height: 120)
                    .padding(.top, 8)
                    if model.load.kcal == 0 {
                        Image("EmptyRack").resizable().scaledToFit().padding(.top, 8)
                        Text("NO SETS LOGGED").font(.system(.headline, weight: .black)).foregroundStyle(ForgeInk.dust)
                    }
                }
                .padding(18)
            }
        }
        .navigationTitle("CALORIES")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { coordinator.open(.scanner) } label: { Image(systemName: "barcode.viewfinder").foregroundStyle(ForgeInk.ember) }
            }
        }
        .task(id: coordinator.rackTick) { await model.refresh() }
    }
}

@Observable
@MainActor
final class EatenRackModel {
    var plates: [LoggedPlate] = []
    var open: PlateSlot? = .am
    func refresh() async {
        plates = (try? await IronFactory.plates.logged(on: IronDayKey.make(Date()))) ?? []
    }
    func drop(_ id: UUID) async {
        try? await IronFactory.plates.dropLogged(id)
        await refresh()
    }
}

struct EatenRackView: View {
    @Environment(IronCoordinator.self) private var coordinator
    @State private var model = EatenRackModel()

    var body: some View {
        ZStack {
            ForgeInk.black.ignoresSafeArea()
            if model.plates.isEmpty {
                VStack {
                    Spacer()
                    Image("EmptyRack").resizable().scaledToFit().padding(40)
                    Text("NO SETS LOGGED").font(.system(.headline, weight: .black)).foregroundStyle(ForgeInk.dust)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(PlateSlot.allCases) { slot in
                        let rows = model.plates.filter { $0.slot == slot }
                        if !rows.isEmpty {
                            Section {
                                if model.open == slot {
                                    ForEach(rows) { row in
                                        HStack {
                                            VStack(alignment: .leading) {
                                                Text(row.title).font(.system(.body, weight: .bold)).foregroundStyle(ForgeInk.chalk)
                                                Text("\(Int(row.grams))g  \(Int(row.kcal)) kcal").font(.system(.caption, design: .monospaced)).foregroundStyle(ForgeInk.dust)
                                            }
                                            Spacer()
                                        }
                                        .listRowBackground(ForgeInk.steel)
                                    }
                                    .onDelete { idx in
                                        idx.map { rows[$0].id }.forEach { id in Task { await model.drop(id) } }
                                    }
                                }
                            } header: {
                                Button {
                                    withAnimation(.spring(response: 0.28, dampingFraction: 0.55)) {
                                        model.open = model.open == slot ? nil : slot
                                    }
                                } label: {
                                    HStack {
                                        Image(slot.art).resizable().scaledToFill().frame(width: 28, height: 28)
                                        Text(slot.stamp).font(.system(.headline, weight: .black)).foregroundStyle(ForgeInk.ember)
                                        Spacer()
                                        Text("\(Int(rows.reduce(0) { $0 + $1.kcal }))").foregroundStyle(ForgeInk.chalk)
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .scrollContentBackground(.hidden)
            }
        }
        .navigationTitle("EATEN")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { coordinator.open(.catalog) } label: { Image(systemName: "plus").foregroundStyle(ForgeInk.ember) }
            }
        }
        .task(id: coordinator.rackTick) { await model.refresh() }
    }
}

struct WeekPlatesView: View {
    @Environment(IronCoordinator.self) private var coordinator
    private var days: [Date] {
        (0..<7).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: Calendar.current.startOfDay(for: Date())) }
    }
    private let cols = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

    var body: some View {
        ZStack {
            ForgeInk.black.ignoresSafeArea()
            ScrollView {
                LazyVGrid(columns: cols, spacing: 10) {
                    ForEach(days, id: \.self) { d in
                        Button { coordinator.open(.day(IronDayKey.make(d))) } label: {
                            VStack(spacing: 8) {
                                Image("PlateAM").resizable().scaledToFit().frame(height: 72)
                                Text(IronDayKey.label(IronDayKey.make(d)))
                                    .font(.system(.caption, weight: .heavy))
                                    .foregroundStyle(ForgeInk.chalk)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(ForgeInk.steel)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(16)
            }
        }
        .navigationTitle("PLAN")
        .navigationBarTitleDisplayMode(.inline)
    }
}

@Observable
@MainActor
final class DayPlatesModel {
    var rows: [PlannedPlate] = []
    func load(_ key: String) async { rows = (try? await IronFactory.plates.planned(on: key)) ?? [] }
    func drop(_ id: UUID, key: String) async {
        try? await IronFactory.plates.dropPlanned(id)
        await load(key)
    }
}

struct DayPlatesView: View {
    let dayKey: String
    @Environment(IronCoordinator.self) private var coordinator
    @State private var model = DayPlatesModel()

    var body: some View {
        ZStack {
            ForgeInk.black.ignoresSafeArea()
            List {
                ForEach(PlateSlot.planned) { slot in
                    let chunk = model.rows.filter { $0.slot == slot }
                    Section(slot.stamp) {
                        ForEach(chunk) { row in
                            HStack {
                                Text(row.title).foregroundStyle(ForgeInk.chalk)
                                Spacer()
                                Text("\(Int(row.kcal))").foregroundStyle(ForgeInk.ember)
                            }
                            .listRowBackground(ForgeInk.steel)
                        }
                        .onDelete { idx in
                            idx.map { chunk[$0].id }.forEach { id in Task { await model.drop(id, key: dayKey) } }
                        }
                        Button("ADD") {
                            coordinator.seedDay = IronDayKey.date(dayKey)
                            coordinator.seedSlot = slot
                            coordinator.open(.catalog)
                        }
                        .foregroundStyle(ForgeInk.ember)
                        .listRowBackground(ForgeInk.steel)
                    }
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle(IronDayKey.label(dayKey))
        .navigationBarTitleDisplayMode(.inline)
        .task(id: coordinator.rackTick) { await model.load(dayKey) }
    }
}
