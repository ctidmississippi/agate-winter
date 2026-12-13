# Scoreboard (formerly Agate), restyled after Basket Under Review

All Agate features and data are unchanged; only the look changed:
- Theme.swift: charcoal/crimson/gold palette (cream newsprint in light mode), Fira Sans (Condensed / Extra Condensed) fonts, crimson+gold rules, HeatChip stat chip.
- AgateViews.swift: retro crimson masthead with gold drop shadow, uppercase condensed section headers.
- Default appearance is now Dark (Settings > Appearance still switches).
- Resources/Fonts: Fira Sans fonts (SIL OFL) replace Chomsky / Frank Ruhl / Roboto / Libre Franklin.
Not compiled here (no Xcode on this machine): push to GitHub and the "Build app" action will check it, then run in Xcode.
Widget (AgateWidget) still uses its own system fonts and colors.

## Scores screen rebuild
- Header: round share and settings buttons around the "SCOREBOARD" wordmark, coral bar on top.
- Seven-day strip with a coral selected pill; filter row with a coral By league / By time pill, date picker and amber TODAY pill.
- Game cards: rounded cards, status line, large logos, team names and scores, coral arrow on the winner.
- Tab bar: card-colored, uppercase condensed labels, coral tint.
- Home-screen name is now "Scoreboard" (bundle ID unchanged).

## Round 2
- Every non-head-to-head block (golf, F1, NASCAR, tennis, winter and summer lists) now sits in a rounded card.
- Don't Miss: "Today / Next big ones" strip and each event are cards, BIG tag is a coral chip.
- Standings tables are cards with a coral rule; league, sport and week pickers are coral pills; segmented controls are coral.
- Widget: new charcoal/coral palette and system sans instead of serif (the app's Fira fonts are not bundled into the widget target).

## Round 3
- Fixed the TodayBrief "unable to type-check" error (body split into small helpers, explicit types) and the `var group` / RatingsView warnings.
- Bundle IDs are now com.nicholas.scoreboard and com.nicholas.scoreboard.widget, so Scoreboard installs next to the old Agate app instead of replacing it. Home-screen names: "Scoreboard" and "Scoreboard Widget"; share cards say SCOREBOARD.
- Left as "Agate" on purpose: the Xcode project/target/scheme and folder names (the GitHub build action uses `-scheme Agate`), the `agate://` URL scheme and the background-task id.
- Round 3b: rewrote TodayBrief.slate, tomorrowRows, eventRows and topResults as typed loops (the reported type-check error was in slate).
- Round 4: new app icon (charcoal, crimson band, gold-shadow S).
- Icon: SCORE/BOARD wordmark, coral background, white letters, charcoal base.
- Icon: SCORE/BOARD in Green Monster green (dark green wall panels, white letters).

## Round 5: polish
- Game cards: pulsing coral dot on live games, amber CLOSE chip for tight games, gold star when a favorite team is playing.
- Ratings (FPI, BPI): numeric columns drawn as green-to-orange heat chips.
- Loading: shimmering skeleton cards on first load instead of a blank page. Empty days get an icon and help text.
- Day strip: selection haptic and a quick snap animation.
- Settings: dark form with the coral accent.
