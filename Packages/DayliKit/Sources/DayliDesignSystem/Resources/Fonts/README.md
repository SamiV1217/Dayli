# Fonts

Static TTF files from Google Fonts (all SIL Open Font License, free to
bundle). To update one, take the file from the family's `static/` folder:

| Family | Files |
|---|---|
| Dancing Script | `DancingScript-SemiBold.ttf`, `DancingScript-Bold.ttf` |
| Quicksand | `Quicksand-Regular.ttf`, `Quicksand-Medium.ttf`, `Quicksand-SemiBold.ttf`, `Quicksand-Bold.ttf` |
| Caveat | `Caveat-Medium.ttf`, `Caveat-SemiBold.ttf` |

Each family's license is in `OFL-<Family>.txt`.
`FontRegistry.registerBundledFonts()` picks the files up automatically, so no
Info.plist entry is needed.
