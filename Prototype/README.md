# Dayli prototype

Run `python3 -m http.server 4173 --bind 127.0.0.1 --directory Prototype` from the
repo root, then open http://localhost:4173 (only this Mac can reach it). It needs internet for React (loaded from
jsDelivr by the design runtime); fonts, images and screens are local.

- `app/` – the screens changed since the design, rebuilt after the SwiftUI views:
  notebook and year pages, and the Cover, Mood, Finances, Thoughts, Week, Vacation, Gratitude,
  Trackers, Cycle and Goals month pages. `model.js` holds the sample journal,
  `money.js` the bill rules.
- `design/` – copy of the Design Artifact, untouched. Still used for
  Workouts, Schedule, Best of, Welcome, Calendar and Settings.
- `flow.js` – how screens connect and animate
- `shell.js` / `bridge.js` – the device frame and page strip / what runs inside each screen
- `build.mjs` – makes `screens/` and `screens.js` from `design/` and `app/`.
  Run `node Prototype/build.mjs` after changing either.

This folder lives on the `claude-prototype` branch, apart from the app's code.
