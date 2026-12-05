# Generated assets

Images made by Claude Code or by scripts, kept apart from hand-made files. Screenshots of real products are in `assets/images/`.

| File | Content | How it was made | Used in |
|---|---|---|---|
| `icons/sprite.svg` | Logo mark (`i-glyph`: a sun disc with sixteen tapered rays; `i-logo`: polished gold sun on a lacquered navy tile with a highlight, top gloss and lit gold edge), service and link icons, hero art (`art-sun`: the logo tile with a light sweep and an orbit), product art for the RPG, travel app and web cards | Hand-written SVG by Claude Code (no external images; LinkedIn is shown with a generic icon, not its logo) | `index.html` via `<use href="#…">`, inserted by `js/main.js` |
| `icons/favicon.svg` | Browser tab icon: the `i-logo` tile | Hand-written SVG by Claude Code | `index.html` `<link rel="icon">` |
| `icons/apple-touch-icon.png` | 180×180 home-screen icon, same logo as the favicon | `swift tools/make-icons.swift assets/generated/icons` | `index.html` `<link rel="apple-touch-icon">` |
| `icons/logo-512.png` | 512×512 logo tile with transparent corners, for the studio credit in other Helios Studio products | `swift tools/make-icons.swift assets/generated/icons` | Copied into wedding-app, JapanFootprints and IchigoIchie |
| `icons/og-image.png` | 1200×630 share image: logo tile, "Helios Studio", tagline, the three languages | `swift tools/make-icons.swift assets/generated/icons` (Avenir Next) | `index.html` `og:image` |
| `video/wedding-promo-{en,ja,zh}.mp4` | 36-second promo video for the wedding party app (web + Unity), 1280×720 H.264, no audio | `swift tools/make-promo.swift <en\|ja\|zh> tools/promo-shots assets/generated/video` from the screenshots in `tools/promo-shots/` (sample couple names; the Unity title's real names are covered by a label) | `index.html` case study `<video>` |
| `video/wedding-promo-{en,ja,zh}.jpg` | Poster frame for each video | Written by the same script | `index.html` `<video poster>` |
| `video/demonking-trailer-{en,ja,zh}.mp4` | Trailer for Hero of the Demon Realm (93–99 s by language), 1280×720 H.264 with AAC music (the game's prologue and title themes). The title key visual, a short story opening in the game's own dialogue, then companions, combat, the blade clash with the Hero, dungeon gimmicks, menus, the hideout and the world map in real play, with name and feature plates in the game's UI style; no later-story spoilers | Recorded in the game with `AutoPlay.Run trailer:beats`, `trailer:chars`, `trailer:play`, `trailer:menus` and `trailer:gimmicks`, then `swift Docs/Generated/Promo/make_trailer.swift Docs/Generated/Promo/trailer.json <frames> <lang> <out.mp4> 720 1500000` in the Heroes-of-the-Demon-King repository | `index.html` products section `<video id="trailer">` |
| `video/demonking-trailer-{en,ja,zh}.jpg` | Poster frame for each trailer (the game's title screen) | Written by the same script | `index.html` `<video poster>` |
