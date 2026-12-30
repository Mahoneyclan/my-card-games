# My Card Games security and privacy

Last reviewed: 24 December 2026. Covers version 1.0.

## Summary
My Card Games has no server, accounts, analytics, purchases or third-party code, and it makes no network requests. The only thing it stores is your unfinished games.

## What it stores
| Data | Where | Protection |
|---|---|---|
| Unfinished games: cards, scores and whose turn it is | One small JSON file per game, in the app's own folder (`Shared/GameStorage.swift`) | The iPhone's or iPad's standard file encryption. No personal information. Removed when the app is deleted |

Saved games may be included in the owner's own device backup.

## How it's protected
- **Permissions:** none are requested. No URL schemes, web views or background work.
- **Network:** none used. App Transport Security has no exceptions.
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
