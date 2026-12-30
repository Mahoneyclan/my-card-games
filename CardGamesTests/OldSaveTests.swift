// Checks games saved by older versions of the app still open. The text below was saved by the real app code
// before players made their own Gin Rummy sets, before the joker was added, or as noted below.
import Foundation
import Testing
@testable import CardGames

struct OldSaveTests {
    @Test func ginRummyOpensWithNoSetsMade() throws {
        var game = try JSONDecoder().decode(GinRummyGame.self, from: Data(Self.ginRummy.utf8))
        #expect(game.isConsistent)
        #expect(game.melds.isEmpty)
        #expect(game.activeHand.count == 11)
        try game.makeMeld(cards("4H 4C 4S"))
        #expect(game.activeHand.count == 8)
    }

    @Test func heartsOpens() throws {
        let game = try JSONDecoder().decode(HeartsGame.self, from: Data(Self.hearts.utf8))
        #expect(game.isConsistent)
        #expect(game.turn == 0)
    }

    /// Saved before the rules for trumps were shared with Euchre.
    @Test func fiveHundredOpens() throws {
        let game = try JSONDecoder().decode(FiveHundredGame.self, from: Data(Self.fiveHundred.utf8))
        #expect(game.isConsistent)
        #expect(game.turn == 0)
        #expect(game.contract == Bid(tricks: 7, strain: .diamonds))
    }

    private static let fiveHundred = """
    {"calls":[{"bid":{"strain":"diamonds","tricks":6},"seat":2},{"bid":{"strain":"diamonds","tricks":7},"seat":3},\
    {"seat":0},{"seat":1},{"seat":2}],"dealer":1,"discarded":[{"rank":4,"suit":"spades"},{"rank":4,"suit":"hearts"\
    },{"rank":12,"suit":"hearts"}],"handNumber":2,"hands":[[{"rank":6,"suit":"spades"},{"rank":10,"suit":"spades"}\
    ,{"rank":13,"suit":"hearts"}],[{"rank":11,"suit":"spades"},{"rank":12,"suit":"spades"},{"rank":13,"suit":"spad\
    es"}],[{"rank":10,"suit":"hearts"},{"rank":11,"suit":"hearts"}],[{"rank":9,"suit":"clubs"},{"rank":10,"suit":"\
    clubs"}]],"phase":"playing","played":[{"rank":15},{"rank":5,"suit":"diamonds"},{"rank":14,"suit":"diamonds"},{\
    "rank":6,"suit":"diamonds"},{"rank":7,"suit":"diamonds"},{"rank":11,"suit":"diamonds"},{"rank":5,"suit":"heart\
    s"},{"rank":8,"suit":"diamonds"},{"rank":14,"suit":"spades"},{"rank":8,"suit":"spades"},{"rank":7,"suit":"spad\
    es"},{"rank":10,"suit":"diamonds"},{"rank":14,"suit":"clubs"},{"rank":11,"suit":"clubs"},{"rank":6,"suit":"clu\
    bs"},{"rank":5,"suit":"clubs"},{"rank":7,"suit":"clubs"},{"rank":13,"suit":"clubs"},{"rank":12,"suit":"clubs"}\
    ,{"rank":7,"suit":"hearts"},{"rank":9,"suit":"hearts"},{"rank":6,"suit":"hearts"},{"rank":14,"suit":"hearts"},\
    {"rank":12,"suit":"diamonds"},{"rank":8,"suit":"clubs"},{"rank":5,"suit":"spades"},{"rank":8,"suit":"hearts"},\
    {"rank":9,"suit":"diamonds"}],"scores":[-100,60],"trick":{"cards":[{"rank":9,"suit":"spades"},{"rank":13,"suit\
    ":"diamonds"}],"leader":2},"tricksWon":[2,0,1,4],"voids":[["clubs"],["clubs","diamonds"],["clubs"],["spades","\
    hearts"]],"widow":[{"rank":9,"suit":"clubs"},{"rank":4,"suit":"hearts"},{"rank":7,"suit":"clubs"}]}
    """

    private static let ginRummy = """
    {"dealer":1,"discards":[{"rank":3,"suit":"spades"}],"drawnCard":{"rank":4,"suit":"spades"},"drewFromDiscards":\
    false,"handNumber":1,"hands":[[{"rank":4,"suit":"hearts"},{"rank":7,"suit":"spades"},{"rank":6,"suit":"diamond\
    s"},{"rank":9,"suit":"hearts"},{"rank":13,"suit":"clubs"},{"rank":4,"suit":"clubs"},{"rank":5,"suit":"spades"}\
    ,{"rank":3,"suit":"diamonds"},{"rank":2,"suit":"hearts"},{"rank":6,"suit":"hearts"},{"rank":4,"suit":"spades"}\
    ],[{"rank":12,"suit":"diamonds"},{"rank":3,"suit":"clubs"},{"rank":13,"suit":"spades"},{"rank":10,"suit":"club\
    s"},{"rank":11,"suit":"clubs"},{"rank":14,"suit":"clubs"},{"rank":13,"suit":"hearts"},{"rank":13,"suit":"diamo\
    nds"},{"rank":4,"suit":"diamonds"},{"rank":11,"suit":"hearts"}]],"handsWon":[0,0],"phase":"discard","pickedUp"\
    :[[],[]],"scores":[0,0],"stock":[{"rank":7,"suit":"hearts"},{"rank":7,"suit":"diamonds"},{"rank":10,"suit":"he\
    arts"},{"rank":12,"suit":"hearts"},{"rank":3,"suit":"hearts"},{"rank":9,"suit":"spades"},{"rank":10,"suit":"sp\
    ades"},{"rank":9,"suit":"diamonds"},{"rank":6,"suit":"clubs"},{"rank":9,"suit":"clubs"},{"rank":8,"suit":"diam\
    onds"},{"rank":11,"suit":"diamonds"},{"rank":2,"suit":"diamonds"},{"rank":5,"suit":"clubs"},{"rank":14,"suit":\
    "spades"},{"rank":14,"suit":"hearts"},{"rank":7,"suit":"clubs"},{"rank":5,"suit":"hearts"},{"rank":8,"suit":"c\
    lubs"},{"rank":5,"suit":"diamonds"},{"rank":10,"suit":"diamonds"},{"rank":2,"suit":"clubs"},{"rank":8,"suit":"\
    hearts"},{"rank":12,"suit":"spades"},{"rank":8,"suit":"spades"},{"rank":2,"suit":"spades"},{"rank":14,"suit":"\
    diamonds"},{"rank":6,"suit":"spades"},{"rank":12,"suit":"clubs"},{"rank":11,"suit":"spades"}],"turn":0}
    """

    private static let hearts = """
    {"collected":[{"rank":2,"suit":"clubs"},{"rank":3,"suit":"clubs"},{"rank":6,"suit":"clubs"},{"rank":11,"suit":\
    "clubs"},{"rank":2,"suit":"diamonds"},{"rank":4,"suit":"diamonds"},{"rank":5,"suit":"diamonds"},{"rank":3,"sui\
    t":"diamonds"}],"dealer":1,"handNumber":1,"handPenalties":[0,0,0,0],"hands":[[{"rank":10,"suit":"clubs"},{"ran\
    k":12,"suit":"clubs"},{"rank":11,"suit":"diamonds"},{"rank":13,"suit":"diamonds"},{"rank":14,"suit":"diamonds"\
    },{"rank":2,"suit":"spades"},{"rank":5,"suit":"spades"},{"rank":3,"suit":"hearts"},{"rank":9,"suit":"hearts"},\
    {"rank":12,"suit":"hearts"},{"rank":14,"suit":"hearts"}],[{"rank":6,"suit":"diamonds"},{"rank":7,"suit":"diamo\
    nds"},{"rank":8,"suit":"diamonds"},{"rank":9,"suit":"diamonds"},{"rank":3,"suit":"spades"},{"rank":7,"suit":"s\
    pades"},{"rank":13,"suit":"spades"},{"rank":14,"suit":"spades"},{"rank":5,"suit":"hearts"},{"rank":8,"suit":"h\
    earts"},{"rank":11,"suit":"hearts"}],[{"rank":5,"suit":"clubs"},{"rank":8,"suit":"clubs"},{"rank":9,"suit":"cl\
    ubs"},{"rank":13,"suit":"clubs"},{"rank":10,"suit":"diamonds"},{"rank":12,"suit":"diamonds"},{"rank":4,"suit":\
    "spades"},{"rank":6,"suit":"spades"},{"rank":12,"suit":"spades"},{"rank":10,"suit":"hearts"},{"rank":13,"suit"\
    :"hearts"}],[{"rank":4,"suit":"clubs"},{"rank":7,"suit":"clubs"},{"rank":14,"suit":"clubs"},{"rank":8,"suit":"\
    spades"},{"rank":9,"suit":"spades"},{"rank":10,"suit":"spades"},{"rank":11,"suit":"spades"},{"rank":4,"suit":"\
    hearts"},{"rank":6,"suit":"hearts"},{"rank":7,"suit":"hearts"}]],"phase":"playing","scores":[0,0,0,0],"trick":\
    {"cards":[{"rank":2,"suit":"hearts"}],"leader":3},"variant":"blackLady"}
    """
}
