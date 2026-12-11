# 電脳 Dennō

A rough, noisy late-90s Japanese PC-magazine desktop: a rice for
[Ryoku Linux](https://ryoku.dev) on Hyprland. 電脳 (dennō, "electric brain") is
what the 90s Japanese press called the computer, and Akihabara was 電脳街.
This rice is one of those magazines' spreads, running live.

![Dennō on the main screen: two-plate clock, spec sheet, cassette deck with spectrum analyser, mixer and contents page over a Tokyo side street at night](docs/screenshot.webp)

> **Built for Ryoku.** Dennō is a rice for
> [Ryoku](https://github.com/Ryoku-dev/ryoku), the desktop made by
> [Ryoku-dev](https://github.com/Ryoku-dev) and
> [@neur0map](https://github.com/neur0map). It uses Ryoku's rice catalogue,
> plugin system, shell and tools. It is a community rice, not an official
> part of Ryoku.

- **Main screen:** plate 01, a Tokyo side street at night, graded toward sumi
  with film grain, 1px red misregistration, scanlines, crop marks and a colour bar.
- **Left screen:** plate 02, sake barrels at Meiji Jingu as a worn photocopy
  on aged paper, stamped 複写 電脳.
- **Desktop widgets** (Quickshell plugins, all live data, no network):

| plugin | what it is |
|---|---|
| `denno-masthead` | two-plate clock, date, 和風月名, ISO week, day of year, days left, barcode |
| `denno-spec` | 仕様書 spec sheet: CPU (per core), GPU (RX 9070 load, VRAM, temps, power, fan), memory, disk, network graph (+VPN), uptime/load/procs |
| `denno-deck` | 再生 cassette J-card for MPRIS media (play/pause/prev/next) with a 周波数分析 spectrum analyser (24-band teal VFD with peak hold, fed by cava, only while playing), and 音量 mixer (click/drag/scroll volume, mute) |
| `denno-index` | 目次 contents launcher (terminal, browser, files, search, settings, lock), month calendar, colophon |

- **Bar:** QS Bar as one strip with kanji workspaces and short readouts. Waybar
  isn't installed, and a second bar would compete with the widgets.
- **Hyprland:** square corners, 2px amber focus border, hard offset shadow,
  no blur, quick "snap" animations, window rules for tools, pickers and PiP.
- **Kitty:** aged palette, amber block cursor, red selection, numbered tabs.
- **Launcher:** Ryoku's hero launcher over a strip of plate 02.
- **Lock screen:** left on the stock Orbital skin.

## Install, verify, undo

```bash
git clone https://github.com/AverageCodeNerd/denno
cd denno
# put the two wallpapers in wallpaper/src/ first (see Prerequisites)
scripts/install.sh            # --dry-run to preview, --no-hypr to leave user.lua alone
scripts/verify.sh             # checks the running desktop
scripts/rollback.sh           # back to the rice you had before (--purge also deletes the rice)
```

The installer:
- backs up every file it touches to `backups/<time>/`;
- logs each change to `backups/<time>/changes.log`;
- checks each widget with `ryoku plugin validate` first.

Rollback removes only its own marked blocks from `hypr/user.lua` and
`kitty/user.conf`, so your later edits survive. It was tested to leave every
file byte-identical to the backup.

### Prerequisites
- **Wallpaper sources:** `wallpaper/src/3qq8jd.jpg` and `8o3v8o.jpg`, downloaded
  from <https://wallhaven.cc/w/3qq8jd> and <https://wallhaven.cc/w/8o3v8o>.
- **Licence:** neither image has a stated licence. Use them on your own desktop
  only. `wallpaper/src/`, `plates/` and `build/` are git-ignored; never publish
  them (to Ryostore, for example).
- **Fonts:** Noto Sans/Serif CJK JP, IBM Plex Sans/Sans Condensed/Mono.
- **Cursor:** Bibata-Modern-Classic.

## Customising
- **Colours, fonts, gaps, widget positions:** edit `design/tokens.json`, then
  run `scripts/install.sh` again.
- **Widget settings** (seconds, GPU name, sample interval, max volume,
  calendar): Ryoku Hub > Add-ons > the widget.
- **Moving a widget:** drag it in the shell's desktop edit mode, or change
  `layout` in the tokens.
- **Designing:** run `tests/shot.sh /tmp/x.png` to render all four widgets
  over the plate in a harness, without installing anything (`ONLY=denno-spec`
  renders one).

## Known quirks
- **A screen comes back blank after a shell restart:** Ryoku repaints only the
  screens that have their own assignment, so the installer gives every screen
  one. If a screen is ever blank, pick the plate again with Super+W, or run:
  `ryogami wallpaper set --screen <output> ~/Pictures/Wallpapers/denno.webp`.
- **Cost:** the spec sheet samples every 2 s; raise its interval in the Hub to
  lower that. While music plays, the spectrum adds about 3% of one core to the
  shell plus about 2% for its `cava` process. When playback stops, cava stops
  too. Turn the spectrum off in Ryoku Hub > Add-ons > Dennō Deck.
- **Widgets on one screen:** Ryoku draws every desktop widget on every monitor.
  Dennō's widgets show only on the main one, named at build time from the
  monitor at the origin. Their hidden copies on other monitors do no work.
- **State folder:** the desktop host gives widgets no `stateDir`, so the deck
  falls back to `~/.local/state/ryoku/plugins/denno-deck/` for cava's config.

## Licence and credits

- **Code and configuration:** MIT, © Eddie
  ([AverageCodeNerd](https://github.com/AverageCodeNerd)). See `LICENSE`.
- **Desktop:** [Ryoku](https://github.com/Ryoku-dev/ryoku) by Ryoku-dev (GPL-3.0).
  Ryoku is not included here; Dennō needs a Ryoku install.
- **Wallpapers:** photos from Wallhaven, not included and not covered by the
  MIT licence. Download them yourself, for personal use. The screenshot shows
  the main plate only as a preview of the rice.
- **Fonts:** IBM Plex and Noto CJK (both OFL), installed from your
  distribution, not bundled.

## Files

| path | what |
|---|---|
| `design/tokens.json` | the design system: ink, accents, ANSI, type, shape, layout |
| `wallpaper/render.py` | turns the two photos into the plates plus grain/scan tiles |
| `build.py` | tokens → rice, scheme, kitty, fontconfig, Hyprland module, plugins |
| `common/` | shared QML: `Pal`, `Sheet`, `Leader`, `Meter`, `DotGraph`, `Barcode` |
| `plugins/` | the four widgets (service + content) |
| `scripts/` | install, rollback, verify |
| `tests/` | the desk harness |
| `CONCEPT.md` | research, wallpaper shortlist and the approved direction |
