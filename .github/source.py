"""Writes source.json, the AltStore-format listing that Feather reads.

Usage: source.py <releases.json> <version> <ipa> <notes>
"""
import datetime, json, os, sys

releases, version, ipa, notes = sys.argv[1:]
repo = os.environ["GITHUB_REPOSITORY"]
download = f"https://github.com/{repo}/releases/download"
raw = f"https://raw.githubusercontent.com/{repo}/main"


def entry(version, date, size, notes):
    return {
        "version": version,
        "date": date,
        "size": size,
        "downloadURL": f"{download}/v{version}/Football.ipa",
        "localizedDescription": notes,
        "minOSVersion": "26.0",
    }


now = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
versions = [entry(version, now, os.path.getsize(ipa), notes)]
for release in json.load(open(releases)):
    sizes = [a["size"] for a in release["assets"] if a["name"] == "Football.ipa"]
    if sizes and not release["draft"]:
        versions.append(entry(
            release["tag_name"].removeprefix("v"), release["published_at"], sizes[0],
            release["body"] or ""))

icon = f"{raw}/App/Assets.xcassets/AppIcon.appiconset/icon-1024.png"
screenshots = [f"{raw}/design/listing/{n}.jpg" for n in (1, 2, 3, 4)]
latest = versions[0]
json.dump({
    "name": "Football",
    "identifier": "app.personal.football.source",
    "subtitle": "Premier League and Champions League.",
    "iconURL": icon,
    "tintColor": "#6E6E73",
    "apps": [{
        "name": "Football",
        "bundleIdentifier": "app.personal.football",
        "developerName": "Personal",
        "subtitle": "Premier League and Champions League.",
        "localizedDescription": (
            "Fixtures, live scores, goals, stats and line-ups for the Premier League and "
            "Champions League, plus tables, top scorers, top assists and news.\n\n"
            "Native, with no account, no ads and no tracking. Data comes from ESPN's public feeds.\n\n"
            "The IPA is unsigned: Feather signs it with your own certificate. Needs iOS 26 or later."),
        "category": "sports",
        "iconURL": icon,
        "tintColor": "#6E6E73",
        "screenshots": screenshots,
        "screenshotURLs": screenshots,
        "appPermissions": {"entitlements": [], "privacy": {}},
        "versions": versions,
        # Older readers take the latest version from here.
        "version": latest["version"],
        "versionDate": latest["date"],
        "versionDescription": latest["localizedDescription"],
        "downloadURL": latest["downloadURL"],
        "size": latest["size"],
    }],
}, open("source.json", "w"), indent=2)
