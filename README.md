# personal-football

A small native iOS app for football fixtures, live scores, match stats and league tables.
SwiftUI, Liquid Glass, no dependencies. Needs iOS 26 or later.

## Get the IPA

Every push that changes the app builds it. You can also run it by hand:
**Actions → Build IPA → Run workflow**. Open the finished run and download **Football-ipa**;
GitHub wraps it in a zip, with `Football.ipa` inside.

The IPA is **unsigned**, so iOS won't install it directly. Sign it with your own Apple ID using a
sideloading tool such as AltStore or Sideloadly, or open `Football.xcodeproj` in Xcode 26, pick your
team and run it on your phone.

## Change things

- Competitions: `League.all` in `App/Models.swift`
- Data: `App/API.swift`, which reads ESPN's public JSON endpoints. They are undocumented and could
  change. Broadcaster listings are for the US.
- Crests: `App/Crest.swift`, from ESPN's image library. They remain the clubs' trademarks.
