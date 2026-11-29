# Monster (iPhone, iPad and Mac app)

Live scores, standings and rankings from the same ESPN, NHL and MLB feeds as Agate, drawn as a hand-operated
ballpark scoreboard. One app, two looks: the Green Monster at Fenway Park and the center field board at
Wrigley Field. Switch under the header on any screen or in Settings.

Three tabs: **Scores** (any date, every league in `Data/Leagues.swift`, league chips, swipe between days, live
refresh, tap a game for the box score), **Standings** (every league with a table, clinch codes, L10, MLB magic
number, F1 championships), **Ranks** (AP/coaches polls plus ESPN's FPI and BPI).

## Run it
1. Open `Monster.xcodeproj` in Xcode.
2. Monster target > Signing & Capabilities: choose your Personal Team. If the bundle identifier is taken, change
   `com.nicholas.monster` to something unique.
3. Pick an iPhone simulator (or "My Mac (Mac Catalyst)") and press Run.

Free Apple ID builds expire after 7 days, same as Agate: delete the icon and reinstall from Xcode.

## Layout
- `Monster/Data/` is copied from Agate unchanged except `ScoresStore.swift`, which drops the alert and Live Activity
  calls. To add a league, add one line to `Data/Leagues.swift`.
- `Monster/Views/Park.swift` holds the two looks (colors, names) and the fonts. Add a third park by adding a case.
- `Monster/Views/Wall.swift` draws the wall, plates, clock, ivy and flags-free header.
- Fonts in `Resources/Fonts` are Oswald and Barlow Condensed (SIL Open Font License), converted to TTF with set names.

## Not in yet (Agate has them)
Widgets, Live Activities, alerts, team schedules, share cards, the Don't Miss calendar, the Olympics tabs.
