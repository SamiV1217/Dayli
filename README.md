# Dayli

A luxurious journal for iPhone and iPad: free-form writing and drawing with
the iOS pencil tools, plus mood, habit, cycle, workout and finance tracking
across the year.

This repository is the **iOS app**. The backend will live in its own
repository (and Android in a third), tied together by a versioned API
contract. See [CLAUDE.md](CLAUDE.md) for architecture and decisions.

## Requirements

- Xcode 15 or later, iOS 17+ deployment target
- [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`

## Getting started

```sh
xcodegen generate      # creates Dayli.xcodeproj from project.yml
open Dayli.xcodeproj
```

Pick your team under Signing & Capabilities, then run on a simulator or
device. Dayli syncs through iCloud: see "iCloud setup" in
[CLAUDE.md](CLAUDE.md) for the container and the production schema step. Add the brand fonts as described in
`Packages/DayliKit/Sources/DayliDesignSystem/Resources/Fonts/README.md`
(the app falls back to the system font until you do).

## Tests

Open `Packages/DayliKit/Package.swift` in Xcode and press ⌘U, or:

```sh
cd Packages/DayliKit
xcodebuild test -scheme DayliKit-Package -destination 'platform=iOS Simulator,name=iPhone 16'
```

## Layout

```
App/                      Thin app target: entry point, entitlements, assets
Packages/DayliKit/
  Sources/DayliCore/          Models, persistence, assets, sync seam (no UI)
  Sources/DayliDesignSystem/  Colors, fonts, shared components
  Sources/DayliDrawing/       PencilKit canvas + drawing storage
  Sources/DayliFeatures/      Screens, grouped by feature
  Tests/DayliCoreTests/
project.yml               XcodeGen spec (the .xcodeproj is generated)
```
