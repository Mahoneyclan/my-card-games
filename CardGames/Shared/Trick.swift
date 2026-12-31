// One trick: each player in turn plays a card. Shared by every trick-taking game.
import Foundation

/// Facts about the four seats, numbered clockwise from the person playing, who is seat 0. Partners face each other.
enum Seats {
    static let names = ["You", "Ann", "Ben", "Cam"]
    static let sideNames = ["You and Ben", "Ann and Cam"]

    static func left(of seat: Int) -> Int { (seat + 1) % Trick.seatCount }
    static func partner(of seat: Int) -> Int { (seat + 2) % Trick.seatCount }
    static func side(of seat: Int) -> Int { seat % 2 }
}

struct Trick: Codable, Equatable, Sendable {
    static let seatCount = 4

    let leader: Int
    private(set) var cards: [Card] = []
    /// A player who isn't playing this hand, because their partner is playing alone.
    let sittingOut: Int?

    init(leader: Int, cards: [Card] = [], sittingOut: Int? = nil) {
        self.leader = leader
        self.cards = cards
        self.sittingOut = sittingOut
    }

    /// Everyone playing, in the order they play.
    var seats: [Int] { (0..<Self.seatCount).map { (leader + $0) % Self.seatCount }.filter { $0 != sittingOut } }
    var isComplete: Bool { cards.count == seats.count }
    /// True when only one player is left to play.
    var isLastToPlay: Bool { cards.count == seats.count - 1 }
    var nextSeat: Int { seats[cards.count % seats.count] }
    var ledSuit: Suit? { cards.first?.suit }

    /// The highest card of the suit that was led.
    var winningCard: Card? {
        cards.filter { $0.suit == ledSuit }.max { $0.rank < $1.rank }
    }

    var winningSeat: Int? {
        winningCard.flatMap(seat(playing:))
    }

    /// The highest trump, or the highest card of the suit led if nobody has trumped. For games without bowers.
    func winningCard(trumps: Suit?) -> Card? {
        guard let trumps else { return winningCard }
        return cards.filter { $0.suit == trumps }.max { $0.rank < $1.rank } ?? winningCard
    }

    func seat(playing card: Card) -> Int? {
        cards.firstIndex(of: card).map { seats[$0] }
    }

    func card(from seat: Int) -> Card? {
        guard let index = seats.firstIndex(of: seat), cards.indices.contains(index) else { return nil }
        return cards[index]
    }

    /// Players must follow suit if they can; otherwise any card is allowed.
    func legalCards(in hand: [Card]) -> [Card] {
        let following = hand.filter { $0.suit == ledSuit }
        return following.isEmpty ? hand : following
    }

    mutating func play(_ card: Card) {
        cards.append(card)
    }
}
