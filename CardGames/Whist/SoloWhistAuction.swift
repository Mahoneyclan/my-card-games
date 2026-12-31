// The bids in Solo Whist and who may make them (rulebook pages 154–156).

/// Lowest first; each outbids the one before. Raw values are used in saved games, so they must never change.
enum SoloBid: String, Codable, CaseIterable, Comparable, Sendable {
    case proposal, solo, misere, abondance
    case royalAbondance = "royal-abondance", misereOuverte = "misere-ouverte", abondanceDeclaree = "abondance-declaree"

    /// Tricks to win, or none at all in the two misères.
    var target: Int {
        switch self {
        case .proposal: 8
        case .solo: 5
        case .misere, .misereOuverte: 0
        case .abondance, .royalAbondance: 9
        case .abondanceDeclaree: 13
        }
    }

    /// What changes hands at each payment.
    var points: Int {
        switch self {
        case .proposal: 5
        case .solo: 10
        case .misere: 15
        case .abondance, .royalAbondance: 20
        case .misereOuverte: 30
        case .abondanceDeclaree: 40
        }
    }

    var isMisere: Bool { self == .misere || self == .misereOuverte }
    /// Whether tricks over or under the target are worth a point each.
    var countsExtraTricks: Bool { !isMisere && self != .abondanceDeclaree }

    static func < (lhs: SoloBid, rhs: SoloBid) -> Bool {
        guard let left = allCases.firstIndex(of: lhs), let right = allCases.firstIndex(of: rhs) else { return false }
        return left < right
    }
}

/// The bidding for one hand, from the first call to the last.
struct SoloAuction: Codable, Equatable, Sendable {
    struct Call: Codable, Equatable, Sendable {
        let seat: Int
        /// Nil for a pass or an acceptance.
        var bid: SoloBid?
        var isAcceptance = false

        var isPass: Bool { bid == nil && !isAcceptance }
    }

    /// What a player may do on their turn. They may always pass.
    struct Options: Equatable, Sendable {
        let canAccept: Bool
        let bids: [SoloBid]
    }

    /// The bid being played, who made it, and who accepted it if it was a proposal.
    struct Contract: Equatable, Sendable {
        let bid: SoloBid
        let bidder: Int
        let partner: Int?

        var bidders: Set<Int> { Set([bidder, partner].compactMap { $0 }) }
        /// Everyone on the same side as this player, leaving them out.
        func friends(of seat: Int) -> Set<Int> {
            let side = bidders.contains(seat) ? bidders : Set(0..<Trick.seatCount).subtracting(bidders)
            return side.subtracting([seat])
        }
    }

    enum CallError: Error { case notAllowed(Call) }

    /// The player to the dealer's left.
    let opener: Int
    private(set) var calls: [Call] = []

    init(opener: Int) { self.opener = opener }

    private var highest: Call? { calls.last { $0.bid != nil } }
    private var acceptor: Int? { highest?.bid == .proposal ? calls.last(where: \.isAcceptance)?.seat : nil }
    private var isProposalOpen: Bool { highest?.bid == .proposal && acceptor == nil }

    /// Whose turn it is, or nil when the bidding is over.
    var turn: Int? {
        let start = calls.last.map { Seats.left(of: $0.seat) } ?? opener
        return (0..<Trick.seatCount).map { (start + $0) % Trick.seatCount }.first { options(for: $0) != nil }
    }

    /// Nil if this player has nothing left to say.
    func options(for seat: Int) -> Options? {
        let higher = SoloBid.allCases.filter { bid in highest?.bid.map { bid > $0 } ?? true }
        let canAccept = isProposalOpen && highest?.seat != seat
        let own = calls.filter { $0.seat == seat }
        let options: Options
        if let last = own.last {
            if last.isPass {
                // Only the opener gets another chance after passing, and only to accept a proposal.
                guard seat == opener, own.count == 1, canAccept else { return nil }
                options = Options(canAccept: true, bids: [])
            } else if highest?.seat == seat || acceptor == seat {
                // Nobody has outbid them. A proposer nobody accepted may change to a higher bid.
                guard isProposalOpen, Set(calls.map(\.seat)).count == Trick.seatCount else { return nil }
                options = Options(canAccept: false, bids: higher)
            } else {
                options = Options(canAccept: false, bids: higher)
            }
        } else {
            options = Options(canAccept: canAccept, bids: higher)
        }
        return options.canAccept || !options.bids.isEmpty ? options : nil
    }

    mutating func add(_ call: Call) throws {
        guard call.seat == turn, let options = options(for: call.seat),
              call.isAcceptance ? options.canAccept && call.bid == nil : call.bid.map(options.bids.contains) ?? true
        else { throw CallError.notAllowed(call) }
        calls.append(call)
    }

    /// Nil until the bidding is over, or if there's nothing to play: everyone passed, or nobody accepted a proposal.
    var contract: Contract? {
        guard turn == nil, let highest, let bid = highest.bid, !isProposalOpen else { return nil }
        return Contract(bid: bid, bidder: highest.seat, partner: acceptor)
    }

    /// True if every call was allowed when it was made.
    var isConsistent: Bool {
        guard (0..<Trick.seatCount).contains(opener) else { return false }
        var replay = SoloAuction(opener: opener)
        return calls.allSatisfy { call in (try? replay.add(call)) != nil } // Only asks whether it's allowed.
    }
}
