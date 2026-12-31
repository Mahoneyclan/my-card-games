# My Card Games security and privacy

Last reviewed: 31 December 2026. Covers version 1.0.

## Summary
My Card Games has no server, accounts, analytics or third-party code. It only goes online through Apple's own App Store service, for the optional tips. It stores only your unfinished games and a count of wins and losses.

## What it stores
| Data | Where | Protection |
|---|---|---|
| Unfinished games: cards, scores and whose turn it is | One small JSON file per game, in the app's own folder (`Shared/GameStorage.swift`) | The iPhone's or iPad's standard file encryption. No personal information. Removed when the app is deleted |
| Games won, lost and tied, and winning streaks | One small file in the same folder (`Shared/Records.swift`) | The same. Can also be cleared with Reset scores |

Saved games may be included in the owner's own device backup.

## How it's protected
- **Permissions:** none are requested. No URL schemes, web views or background work.
- **Network:** the app makes no requests of its own. Apple's StoreKit fetches the tip prices when About is opened. App Transport Security has no exceptions.
- **Purchases:** three optional tips that unlock nothing (`Tips/TipStore.swift`). Apple confirms, charges and signs each one, and the app stores nothing about them.
- **Links:** the About page opens this project's pages on GitHub in the browser, or starts an email. The addresses are fixed in the code.
- **Damaged saves:** a file that can't be read gives a plain message and a new deal instead of a crash. Saves are written in one step, so a half-written file can't replace a good one.
- **Logging:** nothing is logged.
- **Secrets:** the app needs no keys or tokens, and none are in the source.
- **Test mode:** `-ui-testing` keeps saves in a temporary folder. It exists only in Debug builds.
- **Privacy file:** `PrivacyInfo.xcprivacy` declares no tracking, no collected data and no restricted system features.

## Remaining risks
| Risk | Severity | Why it's accepted |
|---|---|---|
| Someone with access to an unlocked device's files could change a saved game | Very low | It would only change their own game |

## Reporting a problem
Email mahoneyclanapps+mycardgames@gmail.com.
