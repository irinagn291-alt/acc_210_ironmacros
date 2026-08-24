import SwiftUI
@preconcurrency import Alamofire

enum IronTab: Hashable {
    case calories, eaten, plan, wish, more
}

enum IronRoute: Hashable {
    case catalog
    case scanner
    case facts(MacroPacket)
    case assign(MacroPacket)
    case wanted(UUID)
    case day(String)
}

@Observable
final class IronCoordinator {
    var tab: IronTab = .calories
    var caloriesPath: [IronRoute] = []
    var eatenPath: [IronRoute] = []
    var planPath: [IronRoute] = []
    var wishPath: [IronRoute] = []
    var morePath: [IronRoute] = []
    var rackTick = 0
    var drillDone = UserDefaults.standard.bool(forKey: "iron.drill.done")
    var seedDay = Date()
    var seedSlot: PlateSlot = .mid

    func finishDrill() {
        drillDone = true
        UserDefaults.standard.set(true, forKey: "iron.drill.done")
    }

    func open(_ route: IronRoute) {
        switch tab {
        case .calories: caloriesPath.append(route)
        case .eaten: eatenPath.append(route)
        case .plan: planPath.append(route)
        case .wish: wishPath.append(route)
        case .more: morePath.append(route)
        }
    }

    func slam(to next: IronTab) {
        switch tab {
        case .calories: caloriesPath.removeAll()
        case .eaten: eatenPath.removeAll()
        case .plan: planPath.removeAll()
        case .wish: wishPath.removeAll()
        case .more: morePath.removeAll()
        }
        tab = next
        rackTick += 1
    }
}

struct IronRoot: View {
    @State private var coordinator = IronCoordinator()

    var body: some View {
        Group {
            if coordinator.drillDone {
                TabView(selection: $coordinator.tab) {
                    stack(path: $coordinator.caloriesPath) { CaloriesForgeView() }
                        .tabItem { Label("Calories", systemImage: "flame.fill") }.tag(IronTab.calories)
                    stack(path: $coordinator.eatenPath) { EatenRackView() }
                        .tabItem { Label("Eaten", systemImage: "list.bullet.rectangle") }.tag(IronTab.eaten)
                    stack(path: $coordinator.planPath) { WeekPlatesView() }
                        .tabItem { Label("Plan", systemImage: "circle.grid.3x3.fill") }.tag(IronTab.plan)
                    stack(path: $coordinator.wishPath) { WantedRackView() }
                        .tabItem { Label("Wish", systemImage: "tag.fill") }.tag(IronTab.wish)
                    stack(path: $coordinator.morePath) { MoreForgeView() }
                        .tabItem { Label("More", systemImage: "slider.horizontal.3") }.tag(IronTab.more)
                }
                .tint(ForgeInk.ember)
            } else {
                DrillOnboarding(coordinator: coordinator)
            }
        }
        .environment(coordinator)
        .preferredColorScheme(.dark)
        .task { await fillSimulatorRack() }
    }

    private func fillSimulatorRack() async {
        #if targetEnvironment(simulator)
        guard !UserDefaults.standard.bool(forKey: "iron.demo.v2") else { return }
        let today = Date()
        let cal = Calendar.current
        let yesterday = cal.date(byAdding: .day, value: -1, to: today) ?? today
        let tomorrow = cal.date(byAdding: .day, value: 1, to: today) ?? today
        let later = cal.date(byAdding: .day, value: 2, to: today) ?? today
        let shelf = IronShelf.stock
        try? await IronFactory.logPlate().run(packet: shelf[3], grams: 110, slot: .am, day: today)
        try? await IronFactory.logPlate().run(packet: shelf[5], grams: 280, slot: .mid, day: today)
        try? await IronFactory.logPlate().run(packet: shelf[4], grams: 350, slot: .pm, day: today)
        try? await IronFactory.logPlate().run(packet: shelf[0], grams: 80, slot: .extra, day: today)
        try? await IronFactory.logPlate().run(packet: shelf[1], grams: 40, slot: .am, day: yesterday)
        try? await IronFactory.planPlate().run(packet: shelf[3], grams: 90, slot: .am, day: tomorrow)
        try? await IronFactory.planPlate().run(packet: shelf[5], grams: 220, slot: .pm, day: tomorrow)
        try? await IronFactory.planPlate().run(packet: shelf[4], grams: 320, slot: .mid, day: later)
        for p in shelf.prefix(6) { try? await IronFactory.stashWanted().run(packet: p) }
        UserDefaults.standard.set(true, forKey: "iron.demo.v2")
        #endif
    }

    private func stack<V: View>(path: Binding<[IronRoute]>, @ViewBuilder root: () -> V) -> some View {
        NavigationStack(path: path) {
            root()
                .navigationDestination(for: IronRoute.self) { route in
                    switch route {
                    case .catalog: CatalogSearchView()
                    case .scanner: RackScanView()
                    case .facts(let p): SupplementFactsView(packet: p)
                    case .assign(let p): AssignPlateView(packet: p)
                    case .wanted(let id): WantedDetailView(id: id)
                    case .day(let key): DayPlatesView(dayKey: key)
                    }
                }
        }
    }
}

@main
struct IronMacrosApp: App {
    @UIApplicationDelegateAdaptor(ForgeLaunch.self) var forgeLaunch
    @State private var heating = true
    @State private var forgeMode: Alamofire.DisplayMode = .loading
    @State private var rackURL: String?

    var body: some Scene {
        WindowGroup {
            rootView
                .onAppear { rackIn() }
        }
    }

    @ViewBuilder
    private var rootView: some View {
        ZStack {
            if heating {
                ZStack {
                    ForgeInk.black.ignoresSafeArea()
                    ProgressView().tint(ForgeInk.ember)
                }
            } else if forgeMode == .webContent, let url = rackURL {
                let fullURL = url.hasPrefix("http") ? url : "https://\(url)"
                ZStack {
                    Color.black.ignoresSafeArea()
                    Alamofire.WebContentView(url: fullURL)
                }
                .preferredColorScheme(.dark)
            } else {
                IronRoot()
            }
        }
    }

    private func rackIn() {
        let cached = Alamofire.DataCache.shared.contentURL
        if let cached, !cached.isEmpty {
            lockForge(mode: .webContent, url: cached)
            return
        }
        Alamofire.NetworkService.shared.performRegistration(pushToken: "") { mode, url in
            DispatchQueue.main.async { lockForge(mode: mode, url: url) }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.8) {
            lockForge(mode: .nativeInterface, url: nil)
        }
    }

    private func lockForge(mode: Alamofire.DisplayMode, url: String?) {
        guard heating else { return }
        forgeMode = mode
        rackURL = url
        heating = false
    }
}
