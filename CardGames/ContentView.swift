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
    @State private var whist: WhistVersions
    @State private var cribbage: CribbageModel
    @State private var pinochle: PinochleModel
    @State private var casino: CasinoModel
    @State private var records: RecordBook
    @State private var tips = TipStore(shop: AppStoreTipShop())
    @State private var isShowingScores = false
    @State private var isShowingAbout = false
    @Environment(\.dynamicTypeSize) private var textSize

    init(storage: any GameStorage) {
        let records = RecordBook(storage: storage)
        _records = State(initialValue: records)
        _hearts = State(initialValue: HeartsModel(storage: storage, records: records))
        _ginRummy = State(initialValue: GinRummyModel(storage: storage, records: records))
        _fiveHundred = State(initialValue: FiveHundredModel(storage: storage, records: records))
        _euchre = State(initialValue: EuchreModel(storage: storage, records: records))
        _canasta = State(initialValue: CanastaModel(storage: storage, records: records))
        _ohHell = State(initialValue: OhHellModel(storage: storage, records: records))
        _whist = State(initialValue: WhistVersions(storage: storage, records: records))
        _cribbage = State(initialValue: CribbageModel(storage: storage, records: records))
        _pinochle = State(initialValue: PinochleModel(storage: storage, records: records))
        _casino = State(initialValue: CasinoModel(storage: storage, records: records))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 12) {
                    tile(HeartsView.title, HeartsView.summary, "suit.heart.fill", TileColour.red, [.hearts, .blackLady]) { HeartsView(model: hearts) }
                    tile(GinRummyView.title, GinRummyView.summary, "rectangle.on.rectangle.angled", TileColour.teal, [.ginRummy]) { GinRummyView(model: ginRummy) }
                    tile(FiveHundredView.title, FiveHundredView.summary, "suit.diamond.fill", TileColour.violet, [.fiveHundred]) { FiveHundredView(model: fiveHundred) }
                    tile(EuchreView.title, EuchreView.summary, "suit.club.fill", TileColour.blue, [.euchre]) { EuchreView(model: euchre) }
                    tile(CanastaView.title, CanastaView.summary, "7.square.fill", TileColour.coral, [.canasta]) { CanastaView(model: canasta) }
                    tile(OhHellView.title, OhHellView.summary, "flame.fill", TileColour.plum, [.ohHell]) { OhHellView(model: ohHell) }
                    tile(WhistScreen.title, WhistScreen.summary, "suit.spade.fill", TileColour.green, [.whist, .soloWhist]) { WhistScreen(versions: whist) }
                    tile(CribbageView.title, CribbageView.summary, "31.square.fill", TileColour.brown, [.cribbage]) { CribbageView(model: cribbage) }
                    tile(PinochleView.title, PinochleView.summary, "crown.fill", TileColour.indigo, [.pinochle]) { PinochleView(model: pinochle) }
                    tile(CasinoView.title, CasinoView.summary, "plus.square.fill", TileColour.slate, [.casino]) { CasinoView(model: casino) }
                }
                .padding()
            }
            .navigationTitle("My Card Games")
            // The big title doesn't fit a small iPhone at very large text sizes.
            .navigationBarTitleDisplayMode(textSize.isAccessibilitySize ? .inline : .large)
            .toolbar {
                Button("Scores", systemImage: "trophy.fill") { isShowingScores = true }
                    .sheet(isPresented: $isShowingScores) { ScoresView(records: records) }
                Button("About", systemImage: "info.circle.fill") { isShowingAbout = true }
                    .sheet(isPresented: $isShowingAbout) { AboutView(tips: tips) }
            }
        }
        .task { await records.open() }
    }

    /// Two across on an iPhone and more where there's room. Very large text gets one across.
    private var columns: [GridItem] {
        textSize.isAccessibilitySize ? [GridItem(.flexible())] : [GridItem(.adaptive(minimum: 150), spacing: 12)]
    }

    private func tile(_ title: String, _ summary: String, _ symbol: String, _ colour: Color, _ kinds: [GameKind],
                      @ViewBuilder screen: () -> some View) -> some View {
        let record = recordText(kinds)
        return NavigationLink(destination: screen) {
            VStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 34, weight: .bold))
                    .frame(height: 40)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.system(.title3, design: .rounded, weight: .heavy))
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.7)
                if let record { Text(record).font(.footnote.weight(.semibold)).accessibilityHidden(true) }
            }
            .foregroundStyle(.white)
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 120)
            .background(colour.gradient, in: .rect(cornerRadius: 24))
            .contentShape(.rect(cornerRadius: 24))
        }
        .buttonStyle(.plain)
        .accessibilityValue(record ?? "No finished games yet")
        .accessibilityHint(summary)
    }

    /// Wins on a tile. Hearts adds in Black Lady, and Whist adds in Solo Whist. Each has its own line on the Scores page.
    private func recordText(_ kinds: [GameKind]) -> String? {
        let all = kinds.map(records.record(for:))
        let played = all.reduce(0) { $0 + $1.played }
        return played == 0 ? nil : "Won \(all.reduce(0) { $0 + $1.won }) of \(played)"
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
    static let green = Color(red: 0.13, green: 0.45, blue: 0.22)
    static let brown = Color(red: 0.52, green: 0.32, blue: 0.14)
    static let indigo = Color(red: 0.27, green: 0.22, blue: 0.62)
    static let slate = Color(red: 0.27, green: 0.36, blue: 0.43)
}
