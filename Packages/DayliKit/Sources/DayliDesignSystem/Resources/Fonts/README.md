# Fonts

Drop these static TTF files here (all SIL Open Font License, free to bundle).
Download each family from Google Fonts and take the files from its `static/`
folder:

| Family | Files |
|---|---|
| Dancing Script | `DancingScript-SemiBold.ttf`, `DancingScript-Bold.ttf` |
| Quicksand | `Quicksand-Regular.ttf`, `Quicksand-Medium.ttf`, `Quicksand-SemiBold.ttf`, `Quicksand-Bold.ttf` |
| Caveat | `Caveat-Medium.ttf`, `Caveat-SemiBold.ttf` |

Also add each family's `OFL.txt` here. `FontRegistry.registerBundledFonts()`
picks the files up automatically, so no Info.plist entry is needed. Until the
files are added, the app falls back to the system font.
