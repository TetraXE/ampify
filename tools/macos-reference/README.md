# macOS 27 reference

Reads macOS 27's own Liquid Glass and the layout of its Music app on GitHub's macOS 27 runner (`xcode-27`), as the
reference for Ampify's Golden Gate theme. Each push to this branch runs `.github/workflows/macos27-reference.yml`.

| Piece | What it does |
| --- | --- |
| `AXDump.swift` | Reads and drives an app through the Accessibility API: element frames, the font and colour of each text, presses, selection, the search field, the window's size |
| `GlassRef.swift` | Shows AppKit's glass (NSGlassEffectView in both styles, a glass button, a sidebar with a source list, a toolbar) over a test pattern and writes every layer with its filters' inputs |
| `music.sh` | Music in one appearance: Home, New, Search, an album, a selected song, a narrow window |
| `glass.sh` | GlassRef in light and dark, each window captured |

The results are an artifact kept for one day. Neither Apple's files nor the captures are kept in the repository.
