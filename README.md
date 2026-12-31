# personal-football

A small native iOS app for the Premier League and Champions League: fixtures, live scores, line-ups,
tables, top scorers and news.
SwiftUI, Liquid Glass, no dependencies. Needs iOS 26 or later.

## Install and update

Add this source URL in Feather once (Sources → add):

    https://github.com/d-suter/personal-football/releases/latest/download/source.json

Every push to `main` that changes the app builds it, raises the version by 0.01 and publishes a
release, so the update shows up in Feather. To do it by hand: **Actions → Build IPA → Run workflow**.
The source only works while this repository is public.

The IPA is unsigned; Feather signs it with your certificate. You can also open `Football.xcodeproj`
in Xcode 26 and run it on your phone.

## Change things

- Competitions: `League` in `App/Models.swift`, and the tabs in `App/FootballApp.swift`
- Settings: `App/SettingsView.swift`
- Data: `App/API.swift`, which reads ESPN's public JSON endpoints. They are undocumented and could
  change. Broadcaster listings are for the US.
- Crests: `App/Crest.swift`, from ESPN's image library. They remain the clubs' trademarks.
