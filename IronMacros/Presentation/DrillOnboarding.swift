import SwiftUI

struct DrillOnboarding: View {
    var coordinator: IronCoordinator
    @State private var step = 0
    @State private var protein = 180.0
    @State private var kcal = 2400.0

    var body: some View {
        ZStack {
            ForgeInk.black.ignoresSafeArea()
            VStack(spacing: 18) {
                content
                Spacer()
                Button {
                    Task { await advance() }
                } label: {
                    Text(step == 5 ? "Start logging" : "Next drill")
                        .font(.system(.headline, design: .default).weight(.heavy))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(ForgeInk.ember)
                        .foregroundStyle(.black)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 16)
                .padding(.bottom, 20)
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch step {
        case 0:
            poster("DrillOne", "PROTEIN IS THE LIFT.", "Calories are volume. We track both. Protein stays on top.")
        case 1:
            VStack(spacing: 16) {
                poster("DrillTwo", "SET PROTEIN.", "Drag the bar. This is today’s protein target.")
                Text("\(Int(protein)) g").font(.system(size: 42, weight: .black, design: .default)).foregroundStyle(ForgeInk.ember)
                Slider(value: $protein, in: 80...250, step: 5).tint(ForgeInk.ember).padding(.horizontal, 24)
            }
        case 2:
            VStack(spacing: 16) {
                poster("DrillTwo", "SET CALORIES.", "Volume target. Hit it or come under — your call.")
                Text("\(Int(kcal))").font(.system(size: 48, weight: .black)).foregroundStyle(ForgeInk.chalk)
                Slider(value: $kcal, in: 1400...4000, step: 50).tint(ForgeInk.ember).padding(.horizontal, 24)
            }
        case 3:
            poster("DrillThree", "SCAN THE LABEL.", "Lock a barcode, then log the set.")
        case 4:
            poster("DrillFour", "PLAN AM / MID / PM.", "Seven plates. Tap a day. Park breakfast, lunch, dinner.")
        default:
            poster("DrillFive", "WISHLIST A PRODUCT.", "Want it later? Tag it. Then start logging.")
        }
    }

    private func poster(_ art: String, _ title: String, _ body: String) -> some View {
        VStack(spacing: 16) {
            Image(art).resizable().scaledToFit().padding(.horizontal, 24)
            Text(title).font(.system(.title, design: .default).weight(.black)).foregroundStyle(ForgeInk.chalk).multilineTextAlignment(.center).padding(.horizontal)
            Text(body).font(.system(.body)).foregroundStyle(ForgeInk.dust).multilineTextAlignment(.center).padding(.horizontal, 28)
        }
        .padding(.top, 28)
    }

    private func advance() async {
        if step < 5 {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { step += 1 }
        } else {
            try? await IronFactory.plates.saveGoals(LiftGoals(kcal: kcal, protein: protein, carbs: 220, fat: 70))
            coordinator.finishDrill()
        }
    }
}
