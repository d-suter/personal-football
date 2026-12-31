# personal-football

A small native iOS app for football fixtures, live scores, match stats and league tables.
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

- Competitions: `League.all` in `App/Models.swift`
- Data: `App/API.swift`, which reads ESPN's public JSON endpoints. They are undocumented and could
  change. Broadcaster listings are for the US.
- Crests: `App/Crest.swift`, from ESPN's image library. They remain the clubs' trademarks.
