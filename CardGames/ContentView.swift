// The home screen: a colourful tile for each game, sized so ten fit on an iPhone screen.
import SwiftUI

struct ContentView: View {
    // Kept here so leaving a game and coming back carries on with the same one.
    @State private var hearts: HeartsModel
    @State private var ginRummy: GinRummyModel
    @State private var fiveHundred: FiveHundredModel
    @State private var euchre: EuchreModel
    @State private var canasta: CanastaModel
    @State private var ohHell: OhHellModel
    @State private var isShowingAbout = false
    @Environment(\.dynamicTypeSize) private var textSize

    init(storage: any GameStorage) {
        _hearts = State(initialValue: HeartsModel(storage: storage))
        _ginRummy = State(initialValue: GinRummyModel(storage: storage))
        _fiveHundred = State(initialValue: FiveHundredModel(storage: storage))
        _euchre = State(initialValue: EuchreModel(storage: storage))
        _canasta = State(initialValue: CanastaModel(storage: storage))
        _ohHell = State(initialValue: OhHellModel(storage: storage))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 12) {
                    tile(HeartsView.title, HeartsView.summary, "suit.heart.fill", TileColour.red) { HeartsView(model: hearts) }
                    tile(GinRummyView.title, GinRummyView.summary, "rectangle.on.rectangle.angled", TileColour.teal) { GinRummyView(model: ginRummy) }
                    tile(FiveHundredView.title, FiveHundredView.summary, "suit.diamond.fill", TileColour.violet) { FiveHundredView(model: fiveHundred) }
                    tile(EuchreView.title, EuchreView.summary, "suit.club.fill", TileColour.blue) { EuchreView(model: euchre) }
                    tile(CanastaView.title, CanastaView.summary, "7.square.fill", TileColour.coral) { CanastaView(model: canasta) }
                    tile(OhHellView.title, OhHellView.summary, "flame.fill", TileColour.plum) { OhHellView(model: ohHell) }
                }
                .padding()
            }
            .navigationTitle("My Card Games")
            // The big title doesn't fit a small iPhone at very large text sizes.
            .navigationBarTitleDisplayMode(textSize.isAccessibilitySize ? .inline : .large)
            .toolbar {
                Button("About", systemImage: "info.circle.fill") { isShowingAbout = true }
                    .sheet(isPresented: $isShowingAbout) { AboutView() }
            }
        }
    }

    /// Two across on an iPhone and more where there's room. Very large text gets one across.
    private var columns: [GridItem] {
        textSize.isAccessibilitySize ? [GridItem(.flexible())] : [GridItem(.adaptive(minimum: 150), spacing: 12)]
    }

    private func tile(_ title: String, _ summary: String, _ symbol: String, _ colour: Color,
                      @ViewBuilder screen: () -> some View) -> some View {
        NavigationLink(destination: screen) {
            VStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 34, weight: .bold))
                    .frame(height: 40)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.system(.title3, design: .rounded, weight: .heavy))
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.7)
            }
            .foregroundStyle(.white)
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 100)
            .background(colour.gradient, in: .rect(cornerRadius: 24))
            .contentShape(.rect(cornerRadius: 24))
        }
        .buttonStyle(.plain)
        .accessibilityHint(summary)
    }
}

/// Tile colours, deep enough for white text. Teal to coral match My Word Games.
private enum TileColour {
    static let red = Color(red: 0.76, green: 0.10, blue: 0.22)
    static let teal = Color(red: 0.03, green: 0.50, blue: 0.50)
    static let violet = Color(red: 0.49, green: 0.30, blue: 0.85)
    static let blue = Color(red: 0.13, green: 0.36, blue: 0.70)
    static let coral = Color(red: 0.85, green: 0.30, blue: 0.18)
    static let plum = Color(red: 0.66, green: 0.14, blue: 0.48)
}
