// The table every game is played on: message, team scores, the players around the table, then your hand or the results.
import SwiftUI

/// What the table shows for one player. Seat 0 is you, and play goes clockwise from there.
struct SeatInfo: Identifiable {
    let id: Int
    let name: String
    /// Nil in partnership games, where the team has the score.
    var score: String?
    let detail: String
    /// The card in front of the player, in trick-taking games.
    var card: Card?
    let isTurn: Bool
    /// True once their card has won the trick.
    var isWinner = false
}

/// The two sides' scores in partnership games, with trumps between them once they're known.
struct TeamScores {
    let scores: [Int]
    var trumps: Strain?
}

/// What someone who can't see the table needs to hear as play goes on: the cards others play, and when you're needed.
struct TableNews: Equatable {
    let status: String
    let cards: [Card?]
    let names: [String]
    let isWaitingForOthers: Bool

    init(status: String, seats: [SeatInfo]) {
        self.status = status
        cards = seats.map(\.card)
        names = seats.map(\.name)
        isWaitingForOthers = seats.dropFirst().contains(where: \.isTurn)
    }

    func spoken(since old: TableNews) -> String? {
        var parts: [String] = []
        for seat in cards.indices.dropFirst() {
            guard let card = cards[seat], old.cards.count != cards.count || old.cards[seat] != card else { continue }
            parts.append("\(names[seat]) played \(card.name)")
        }
        if status != old.status, !isWaitingForOthers { parts.append(status) }
        return parts.isEmpty ? nil : parts.joined(separator: ". ")
    }
}

struct CardTable<Centre: View, Bottom: View>: View {
    let status: String
    let seats: [SeatInfo]
    var teams: TeamScores?
    /// False between hands, when there's nothing on the table.
    let isPlaying: Bool
    @Binding var notice: Notice?
    /// What's in the middle of the table. Nil in trick-taking games, which put the played cards there.
    let centre: Centre?
    /// The turned-up card and what's being played, in games that have one.
    var heading: HandHeading?
    @ViewBuilder let bottom: Bottom

    @Environment(\.verticalSizeClass) private var height
    @Environment(\.dynamicTypeSize) private var textSize

    /// Very large text gets one line per player, so nothing is cut short.
    private var isLargeText: Bool { textSize.isAccessibilitySize }
    /// A sideways phone is too short for a square: the table goes beside your hand, with the players in one row.
    private var isSideBySide: Bool { height == .compact && !isLargeText }

    private var spacing: CGFloat { isSideBySide ? 8 : 16 }
    /// Four players and their cards need less width than two players with piles between them.
    private var tableWidth: CGFloat { centre == nil ? 285 : 320 }

    var body: some View {
        ScrollView {
            VStack(spacing: spacing) {
                NoticeBanner(notice: $notice)
                let layout = isSideBySide ? AnyLayout(HStackLayout(alignment: .top, spacing: 16)) : AnyLayout(VStackLayout(spacing: 16))
                layout {
                    VStack(spacing: spacing) {
                        table
                        if isSideBySide, let heading { heading }
                    }
                    .frame(maxWidth: isSideBySide ? tableWidth : .infinity)
                    VStack(spacing: spacing) {
                        if !isSideBySide, let heading { heading }
                        bottom
                    }
                    .frame(maxWidth: .infinity)
                }
                .environment(\.isSideBySide, isSideBySide)
            }
            .padding(.horizontal, isSideBySide ? 4 : 16) // Sideways, the phone's own margins are wide already.
            .padding(.vertical, isSideBySide ? 4 : 16)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .foregroundStyle(.white)
        .background(Color(red: 0.05, green: 0.32, blue: 0.21).ignoresSafeArea())
        .toolbarColorScheme(.dark, for: .navigationBar) // White title and buttons on the green.
        .onChange(of: TableNews(status: status, seats: seats)) { old, new in
            // Spoken only when VoiceOver is on.
            if let words = new.spoken(since: old) { AccessibilityNotification.Announcement(words).post() }
        }
    }

    @ViewBuilder private var table: some View {
        Text(status)
            .font(.headline)
            .multilineTextAlignment(.center)
            .lineLimit(2, reservesSpace: true) // Always two lines tall, so the table never moves.
            .minimumScaleFactor(0.6)
            .accessibilityAddTraits(.updatesFrequently)
        if let teams { TeamStrip(teams: teams) }
        if isLargeText { list } else if isPlaying, !isSideBySide { square } else { row }
    }

    private var square: some View {
        VStack(spacing: 6) {
            SeatLabel(seat: seats[seats.count / 2], isWide: true)
            HStack(spacing: 4) {
                if seats.count == 4 { SeatLabel(seat: seats[1]) }
                if let centre { centre } else { PlayedCards(seats: seats) }
                if seats.count == 4 { SeatLabel(seat: seats[3]) }
            }
            SeatLabel(seat: seats[0], isWide: true)
        }
        .frame(maxWidth: 520)
    }

    private var row: some View {
        VStack(spacing: 8) {
            HStack(alignment: .top, spacing: 8) {
                ForEach(seats) { seat in
                    VStack(spacing: 4) {
                        SeatLabel(seat: seat)
                        if isPlaying, centre == nil { PlayedCard(seat: seat, isTrickWon: seats.contains(where: \.isWinner)).frame(maxWidth: 58) }
                    }
                }
            }
            .frame(maxWidth: 520)
            if isPlaying, let centre { centre }
        }
    }

    private var list: some View {
        VStack(spacing: 4) {
            ForEach(seats) { seat in
                HStack {
                    SeatLabel(seat: seat, isWide: true)
                    Spacer(minLength: 0)
                    if isPlaying, centre == nil { PlayedCard(seat: seat, isTrickWon: seats.contains(where: \.isWinner)).frame(width: 46) }
                }
            }
            if isPlaying, let centre { centre }
        }
    }
}

extension EnvironmentValues {
    /// True on a sideways phone, where your cards sit beside the table and there's little height to spare.
    @Entry var isSideBySide = false
}

extension CardTable where Centre == Never {
    /// A trick-taking game: the middle of the table holds the played cards.
    init(status: String, seats: [SeatInfo], teams: TeamScores? = nil, isPlaying: Bool, notice: Binding<Notice?>,
         heading: HandHeading? = nil, @ViewBuilder bottom: () -> Bottom) {
        self.init(status: status, seats: seats, teams: teams, isPlaying: isPlaying, notice: notice, centre: nil, heading: heading, bottom: bottom)
    }
}

/// A player's name and how they're doing. On one line above and below the table, stacked at the sides.
private struct SeatLabel: View {
    let seat: SeatInfo
    var isWide = false

    var body: some View {
        let layout = isWide ? AnyLayout(HStackLayout(spacing: 10)) : AnyLayout(VStackLayout(spacing: 2))
        layout {
            Text(seat.name)
                .font(.subheadline.weight(seat.isTurn ? .bold : .regular))
                .underline(seat.isTurn)
            if let score = seat.score { Text(score).font(.title3.monospacedDigit().bold()) }
            Text(seat.detail).font(.caption)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .padding(.horizontal, isWide ? 14 : 4)
        .padding(.vertical, 5)
        .frame(maxWidth: isWide ? nil : .infinity)
        .background(.white.opacity(seat.isTurn ? 0.18 : 0), in: .rect(cornerRadius: 10))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        var parts = [seat.name]
        if let score = seat.score { parts.append("\(score) points") }
        if !seat.detail.isEmpty { parts.append(seat.detail) }
        if let card = seat.card { parts.append("played \(card.name)\(seat.isWinner ? ", which wins the trick" : "")") }
        if seat.isTurn { parts.append("playing now") }
        return parts.joined(separator: ", ")
    }
}

/// Four cards in the middle of the table, each on its player's side.
private struct PlayedCards: View {
    let seats: [SeatInfo]
    private static let offsets = [CGSize(width: 0, height: 46), CGSize(width: -64, height: 0),
                                  CGSize(width: 0, height: -46), CGSize(width: 64, height: 0)]

    var body: some View {
        let isTrickWon = seats.contains(where: \.isWinner)
        ZStack {
            ForEach(Array(zip(seats, Self.offsets)), id: \.0.id) { seat, offset in
                PlayedCard(seat: seat, isTrickWon: isTrickWon).frame(width: 60).offset(offset)
            }
        }
        .frame(width: 188, height: 176)
        .accessibilityHidden(true) // Each player's label says what they played.
    }
}

/// The winning card gets a gold edge and the others darken.
private struct PlayedCard: View {
    let seat: SeatInfo
    let isTrickWon: Bool

    var body: some View {
        if let card = seat.card {
            CardView(card: card)
                .brightness(isTrickWon && !seat.isWinner ? -0.35 : 0)
                .overlay { if seat.isWinner { RoundedRectangle(cornerRadius: 6).stroke(.yellow, lineWidth: 4) } }
        } else {
            EmptyCardSpace()
        }
    }
}

private struct TeamStrip: View {
    let teams: TeamScores
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        let layout = textSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 10))
        layout {
            side(0)
            if let trumps = teams.trumps {
                Text(trumps.symbol)
                    .font(.title3.bold())
                    .foregroundStyle(trumps.suit?.colour ?? .black)
                    .frame(minWidth: 36, minHeight: 32)
                    .background(.white, in: .rect(cornerRadius: 8))
                    .accessibilityLabel(trumps.suit == nil ? "No trumps" : "Trumps are \(trumps.name)")
            }
            side(1)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .frame(maxWidth: 520, minHeight: 44)
        .background(.black.opacity(0.22), in: .rect(cornerRadius: 10))
    }

    private func side(_ side: Int) -> some View {
        HStack(spacing: 6) {
            Text(Seats.sideNames[side]).font(.subheadline)
            Text("\(teams.scores[side])").font(.title3.monospacedDigit().bold())
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
