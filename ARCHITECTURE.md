# My Card Games architecture

A plain-language map of how the app fits together. File names are in `CardGames/`.

## The idea
Every game shares one table, one set of cards and one way of saving, in `Shared/`. A game adds only its own rules, computer player and words. A change to the shared part reaches every game.

## The parts of a game
Each game has its own folder with the same kinds of file:

| File | Job |
|---|---|
| `<Game>Game.swift` | The rules: the deal, whose turn it is, legal moves and scoring. Plain data with no screen code, so tests can play it directly |
| `<Game>ComputerPlayer.swift` or similar | Picks moves from what that seat could fairly see, never from hidden cards |
| `<Game>Model.swift` | Connects the rules to the screen: your taps, the computer players' turns and saving |
| `<Game>View.swift` | What goes on the table |
| `<Game>Rules.swift` | The words on the Rules page |

Black Lady is a version of Hearts, chosen when you start a new game. Solo Whist has its own rules, bidding (`SoloWhistAuction.swift`) and saved game, but shares the Whist tile through `WhistVersions.swift`. Five Hundred, Euchre and both kinds of Whist share `TrumpTrick.swift` and `TrumpComputerPlayer.swift`.

## What's shared
| File | Job |
|---|---|
| `Shared/GameScreen.swift` | The frame around every game: title, Rules, New, and the opening message |
| `Shared/CardTable.swift` | The table: message, scores, players and played cards. Players sit in a square; on a sideways iPhone the table goes beside your hand; with very large text each player gets a line |
| `Shared/HandView.swift`, `PilesView.swift`, `SetsView.swift`, `CardView.swift` | Your hand, the stock and discards, sets, and a single card |
| `Shared/GameSession.swift` | Opens the saved game, runs turns with pauses, and saves after every move |
| `Shared/GameStorage.swift` | One small file per game. Behind a protocol, so tests use a stand-in |
| `Shared/Records.swift` | Counts each finished game once, and keeps wins, losses and streaks |
| `Tips/` | The optional "Shout me a coffee" section on About. The App Store sits behind `TipShop` so it can be tested |
| `Shared/HandGrid.swift` | Lays out a hand in centred rows |
| `Shared/HandHeading.swift`, `Shared/SideBySideStack.swift` | Pieces that move beside each other on a sideways phone (`isSideBySide`, set by `CardTable`) |
| `Shared/TwoPlayers.swift` | The two seats in Cribbage, Pinochle and Casino |
| `Shared/OverlappedCards.swift` | A row of overlapped cards, for Cribbage's count and Casino's builds |
| `Shared/VersionButtons.swift` | Swaps between versions of a game: Hearts and Black Lady, Whist and Solo Whist |
| `Shared/ResultPanel.swift`, `Notice.swift` | Hand and game results, and plain-language problem messages |

`ContentView.swift` is the home screen and `ScoresView.swift` shows wins and losses, and `AboutView.swift` has the version, help and privacy links.

## Saved games
Each game saves under a permanent name: `hearts`, `gin-rummy`, `five-hundred`, `euchre`, `canasta`, `oh-hell`, `whist`, `solo-whist`, `cribbage`, `pinochle` and `casino`. `whist-version` remembers which kind of Whist was played last. These names, and the names of suits and ranks inside the files, must never change, or people would lose their games. New saved fields must be optional or have a default. `OldSaveTests.swift` checks that older saves still open.

Wins and losses are in their own file, `records`. The names inside it come from `GameKind` and must never change either.

## Adding a game
1. Add a folder with the files above, using the shared table and hand.
2. Give it a new permanent save name, a `GameKind` for its wins and losses, and a tile in `ContentView.swift`.
3. Test its rules and scoring, then run `xcodegen generate`.
