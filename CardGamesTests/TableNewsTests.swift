// What VoiceOver is told as play goes round the table.
import Testing
@testable import CardGames

struct TableNewsTests {
    private func news(_ status: String, cards: [Card?] = [nil, nil, nil, nil], turn: Int) -> TableNews {
        TableNews(status: status, seats: Seats.names.indices.map {
            SeatInfo(id: $0, name: Seats.names[$0], detail: "", card: cards[$0], isTurn: $0 == turn)
        })
    }

    private let queen = Card(rank: .queen, suit: .hearts)
    private let two = Card(rank: .two, suit: .hearts)

    @Test func saysWhatOthersPlayAndWhenItIsYourTurn() {
        let waiting = news("Ann is playing", turn: 1)
        let annPlayed = news("Ben is playing", cards: [nil, queen, nil, nil], turn: 2)
        #expect(annPlayed.spoken(since: waiting) == "Ann played Queen of hearts")
        let camPlayed = news("Your turn", cards: [nil, queen, nil, two], turn: 0)
        #expect(camPlayed.spoken(since: annPlayed) == "Cam played 2 of hearts. Your turn")
    }

    @Test func staysQuietWhenYouPlayOrTheTableIsCleared() {
        let before = news("Your turn", turn: 0)
        let played = news("Ann is playing", cards: [queen, nil, nil, nil], turn: 1)
        #expect(played.spoken(since: before) == nil)
        #expect(news("Ann is playing", turn: 1).spoken(since: played) == nil)
    }
}
