# Scoreboard for Mac

The same Xcode target now builds for iPhone and for macOS 14+ (a native Mac app, not Catalyst).

## Run it
1. Open app/Agate.xcodeproj in Xcode.
2. Select the Agate scheme and "My Mac" as the destination.
3. Signing & Capabilities: choose your Personal Team (same as on iPhone). Run.

## What the Mac app has
- Window with a sidebar (Don't Miss, Scores, Standings, Olympics), content centered up to 860 pt wide.
- Menu bar item: shows a live-game count, click for today's games with scores. Open / Refresh / Settings / Quit. It keeps refreshing (every 45 s with live games, every 5 min otherwise) with the window closed, so close-game and nightly alerts keep firing.
- Desktop notifications (turn them on in Settings; macOS will ask once).
- Settings window (Cmd+,), and keyboard shortcuts under View: Cmd+1-4 sections, Cmd+R refresh, Cmd+[ / Cmd+] previous/next day, Cmd+T today.
- Share cards: preview with Share, Copy and Save as PNG.
- App sandbox on (network access and save-file only); Mac icon set included.

## Not on the Mac
- Widgets (the widget target stays iPhone only) and Live Activities. Haptics are skipped.
- iPhone background refresh is replaced by the menu bar refresh loop.

## Not compiled yet
Written without Xcode. Build it and send me any errors. The "Build app" GitHub action only builds the iPhone scheme; add a second step with `-destination 'platform=macOS'` to check the Mac build.
- Mac fix: .toolbar(.hidden, for: .navigationBar) replaced by hideNavigationBar() (no-op on macOS).
