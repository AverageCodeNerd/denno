# 電脳 Dennō: concept (approved 2026-12-11: 3qq8jd + 8o3v8o)

> 電脳 (dennō, "electric brain") is the 1990s Japanese word for the computer:
> 電脳街 was Akihabara, 電脳 magazines were the PC press. This rice is a
> late-90s Japanese PC magazine spread running as a live desktop.

## Ryoku's visual language (from ryoku.dev showroom)

What makes Ryoku recognisable, and what Dennō keeps:

- **Type as image:** oversized numerals for the clock, laid straight over the
  wallpaper, sometimes with a giant ghosted kanji or one serif word behind.
- **Editorial density:** a left-hand column of system readouts, each a label,
  dot leaders and a value, separated by hairlines.
- **Small technical marginalia:** issue-style labels, barcodes, version strings.
- **The wallpaper carries the mood; the chrome stays thin.**

What Dennō changes: Ryoku's shots are clean and glossy. Dennō makes the same
structure rough: halftone, grain, misregistration, photocopy contrast.

## Wallpaper shortlist (Wallhaven; none downloaded)

| id | what | size | fit |
|---|---|---|---|
| **3qq8jd** (recommended) | Japanese side street at night, kanji signboards, one lit shop | 5120×2880 | real signage as type, deep blacks, amber/teal/red light; dense like a magazine page; location given |
| **8o3v8o** | B&W stacked sake barrels, Meiji Jingu | 3947×2220 | pure photocopy texture, real brewery calligraphy; ideal second monitor |
| **o3ey37** | teal night under an elevated track, snow, film grain | 7127×4754 | grain is in the photo; cold electric-blue palette |
| **jx7kdp** | Tokyo shopfronts at night, mopeds | 4963×3263 | warm amber shop light, curry-shop sign, everyday Japan |
| **9m6ve8** | B&W Tokyo night skyline | 5758×3239 | high-contrast, quiet, lets widgets dominate |
| **jelrzq** | dark room, CRT terminal glowing amber | 3840×2160 | the "old machine" itself; not Japanese |

Rejected: 5d2yx5 (Macau, Chinese text), g87v93 (a page from a published
manga, copyrighted art), k9emy7 (Commodore 64, not Japanese).

Licensing: Wallhaven lists no licence or source for most of these, so use them
only on your own desktop and never redistribute them (e.g. to Ryostore).

## Palette (provisional; final values sampled from the chosen wallpaper)

| role | hex |
|---|---|
| sumi ink | `#0E0D0C` |
| charcoal | `#1C1A17` |
| dirty charcoal | `#2A2723` |
| aged paper (text) | `#D9CFB8` |
| paper highlight | `#EDE4CC` |
| faded grey | `#8A857B` |
| deep red (signal, alerts, active) | `#A3362A` |
| forest (OK / online) | `#566F4B` |
| electric blue (focus only) | `#3F7FC4` |
| amber (signage, warnings, values) | `#C9962E` |

## Desktop layout (one 1920×1080 main screen)

- **Masthead, top left:** a huge condensed clock (`23:41`), the date as
  `2026.12.11 (金)`, and an issue line such as `VOL.26 No.345 · 第50週`. A
  misregistered red duplicate of the numerals sits 2px off, like a cheap
  two-colour print.
- **Spec sheet, left column:** CPU, GPU (RX 9070: busy, temperature, VRAM of
  16 GB), memory, disk and uptime as dot-leader rows with ASCII/halftone meters,
  in mixed Japanese and English labels (`処理 CPU`, `画像 GPU`, `記憶 MEM`).
- **Signal box:** network up and down as a dot-matrix sparkline with the
  interface name and IP, like a modem log.
- **Now playing:** media as a cassette J-card: title, artist, a tape-counter
  position and play/pause/skip controls.
- **Mixer strip:** volume as a VU-style segmented meter, clickable, with mute.
- **Index tabs:** quick-access controls as a magazine's index column
  (`01 端末 TERMINAL`, `02 閲覧 BROWSER` …), numbered and keyboard-reachable.
- **Overlap:** the panels deliberately overlap each other and the wallpaper,
  with hard 1px borders, offset paper-coloured shadows, no rounded corners and
  no blur.

## Components

- **Quickshell:** all of the above as Ryoku desktop-widget plugins, which is
  how Ryoku runs custom Quickshell UI safely.
- **Bar:** Waybar is not installed. The plan restyles QS Bar into a compact
  strip. If you want real Waybar, it is one `pacman -S waybar` away, but it
  would duplicate QS Bar.
- **Kitty:** aged palette, paper-coloured text, an amber block cursor, a red
  selection, Plex Mono.
- **Hyprland:**
  - 2px borders: amber when focused, charcoal otherwise.
  - Gaps of 6 inside and 14 outside, with no rounding and no blur.
  - Quick linear animations: windows "snap" rather than float in, like an old
    window manager.
- **Launcher:** Ryoku's launcher restyled as a catalogue: square, mono,
  numbered results, a halftone hero strip.
- **Texture:**
  - One static, pre-rendered grain/halftone tile used inside the widgets.
    There's no live shader, so it costs no GPU time.
  - Optional (off by default): a very light full-screen grain/scanline shader
    through Ryoku's screen-shader setting.
- **Fonts, all installed except one:**
  - Noto Sans CJK JP Black for headline kanji
  - Noto Serif CJK JP for mincho captions
  - Space Grotesk for the condensed numerals
  - IBM Plex Mono for technical labels
  - Optional: DotGothic16 (OFL, Google Fonts) for a PC-98 dot-matrix touch.

## Safety

Built as its own project with its own backups and rollback. The Hyprland
config is touched only through the
same marked block in `user.lua`, and only after you approve it.
