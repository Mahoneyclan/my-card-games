# My Card Games: Deal Me In

## About the app

My Card Games is a free app for iPhone and iPad with a handful of classic card games to play against the computer.

- Six games so far: Hearts (with its Black Lady version), Gin Rummy, Five Hundred, Euchre, Canasta and Oh Hell.
- Every game uses the same table, cards and buttons, so once you know one you can find your way around the rest.
- Each game has a Rules page that explains how to play and score.
- The computer players only know what a person in their seat could see. They play sensibly, but they're not experts.
- No ads, no account, no betting and no internet needed. Your games are saved as you play.

## Get help

Questions, problems or ideas? Email **[mahoneyclanapps+mycardgames@gmail.com](mailto:mahoneyclanapps+mycardgames@gmail.com)**.

If you're reporting a problem, please include:

- which game you were playing, what you did and what happened
- your iPhone or iPad model and its iOS or iPadOS version
- the app version (tap About on the app's first screen)
- a screenshot, if it helps

**Please note:** I'm a novice developer and make this app as a hobby, in my spare time. I'm happy to help and I read every message, but replies and fixes may take a while, and some problems may be beyond what I can fix.

## Privacy

The app collects nothing and doesn't use the internet. See the [privacy policy](PRIVACY.md).

---

# How it works (for developers)

A SwiftUI app for iOS and iPadOS 26 or later, in Swift 6, with no third-party code. [ARCHITECTURE.md](ARCHITECTURE.md) has the map and [SECURITY.md](SECURITY.md) covers what the app stores.

## Building

You need Xcode 27 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
xcodegen generate        # after adding or removing files; project.yml is the source of truth
open CardGames.xcodeproj
```

Set your own signing team in `project.yml` (`DEVELOPMENT_TEAM`) before installing it on a device.

## Tests

- `CardGamesTests`: the rules, scoring, computer players and saved games of every game.
- `CardGamesUITests`: one screen test that opens Hearts and plays a card. Run it before a release.

## Licence

© 2026 Mahoneyclan. This is free software, released under the [GNU General Public License v3.0](LICENSE)
(GPL-3.0). You may share and change it under that licence; it comes with no warranty.
