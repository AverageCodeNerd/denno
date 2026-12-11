#!/usr/bin/env python3
"""Dennō build: render every generated artefact from design/tokens.json.

    ./build.py            build everything into build/
    ./build.py --check    only run the palette contrast audit
    ./build.py --plugins  only assemble the widgets (fast loop while designing)

Everything under build/ is generated. The rice is layered over the user's live
Ryoku state (shell.json, Hub desktop settings, launcher.json), so keyboard,
input, autostart, keybinds and app overrides survive; only the look changes.
"""
from __future__ import annotations

import copy
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
OUT = ROOT / "build"
HOME = Path.home()
CFG = Path(os.environ.get("XDG_CONFIG_HOME", HOME / ".config"))
T = json.loads((ROOT / "design" / "tokens.json").read_text())
INK, ACC, ANSI, SHAPE = T["ink"], T["accent"], T["ansi"], T["shape"]
SLUG = T["slug"]
PLUGINS = ["denno-masthead", "denno-spec", "denno-deck", "denno-index"]


# --------------------------------------------------------------------------- type
def _families() -> set[str]:
    try:
        out = subprocess.run(["fc-list", ":", "family"], capture_output=True, text=True, timeout=30).stdout
    except (OSError, subprocess.SubprocessError):
        return set()
    return {f.strip() for line in out.splitlines() for f in line.split(",")}


FAMILIES = _families()


def face(role: str) -> str:
    options = T["type"][role]
    return next((f for f in options if f in FAMILIES), options[-1])


TYPE = {r: face(r) for r in ("ui", "uiJp", "display", "mincho", "numerals", "mono")}
TYPE["uiSize"], TYPE["monoSize"] = T["type"]["uiSize"], T["type"]["monoSize"]


# --------------------------------------------------------------------------- colour
def _lin(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def luminance(hex_: str) -> float:
    h = hex_.lstrip("#")
    r, g, b = (int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))
    return 0.2126 * _lin(r) + 0.7152 * _lin(g) + 0.0722 * _lin(b)


def contrast(a: str, b: str) -> float:
    la, lb = sorted((luminance(a), luminance(b)), reverse=True)
    return (la + 0.05) / (lb + 0.05)


def palette() -> dict:
    """The Material roles Ryoku paints with, plus the terminal 16.
    Primary is signage amber; tertiary is the deep red of the second plate;
    the neon teal is kept for focus and links (secondary container)."""
    roles = {
        "background": INK["sumi"], "surface": INK["sumi"],
        "surfaceContainerLowest": "#0A0909", "surfaceContainerLow": INK["coal"],
        "surfaceContainer": INK["dirt"], "surfaceContainerHigh": INK["dirtHi"],
        "surfaceContainerHighest": INK["ash"], "surfaceVariant": INK["dirt"],
        "onBackground": INK["paper"], "onSurface": INK["paper"], "onSurfaceVariant": INK["grey"],
        "inverseSurface": INK["paper"], "inverseOnSurface": INK["sumi"],
        "outline": INK["greyLo"], "outlineVariant": INK["ash"],
        "primary": ACC["amber"], "onPrimary": INK["sumi"], "surfaceTint": ACC["amber"],
        "primaryContainer": ACC["amberDeep"], "onPrimaryContainer": ACC["amberInk"],
        "secondary": ACC["teal"], "onSecondary": INK["sumi"],
        "secondaryContainer": ACC["tealDeep"], "onSecondaryContainer": ACC["tealInk"],
        "tertiary": ACC["redInk"], "onTertiary": INK["sumi"],
        "tertiaryContainer": ACC["redDeep"], "onTertiaryContainer": ACC["redInk"],
        "error": ACC["redInk"], "onError": INK["sumi"],
        "errorContainer": ACC["redDeep"], "onErrorContainer": ACC["redInk"],
        "shadow": "#000000", "scrim": "#000000",
        "foreground": INK["paper"], "cursor": ACC["amber"],
    }
    roles.update(ANSI)
    return dict(sorted(roles.items()))


def audit(p: dict) -> bool:
    pairs = [
        ("onSurface", "surface", 7.0), ("onSurface", "surfaceContainer", 4.5),
        ("onSurfaceVariant", "surface", 4.5), ("onSurfaceVariant", "surfaceContainer", 4.0),
        ("primary", "surface", 4.5), ("onPrimary", "primary", 4.5),
        ("onPrimaryContainer", "primaryContainer", 4.5), ("onSecondaryContainer", "secondaryContainer", 4.5),
        ("onTertiary", "tertiary", 4.5), ("onTertiaryContainer", "tertiaryContainer", 4.5),
        ("onErrorContainer", "errorContainer", 4.5), ("outline", "surface", 2.5),
    ] + [(f"color{i}", "background", 3.0) for i in range(1, 16) if i != 8] + [("color8", "background", 2.5)]
    ok = True
    for fg, bg, need in pairs:
        c = contrast(p[fg], p[bg])
        ok &= c >= need
        print(f"  {'ok ' if c >= need else 'LOW'} {fg:>22} on {bg:<18} {c:5.2f} (>= {need})")
    # the widgets' own pairs
    for fg, bg, need in [(INK["paper"], INK["coal"], 7), (INK["grey"], INK["coal"], 4.5),
                         (ACC["amberInk"], INK["coal"], 4.5), (INK["sumi"], INK["paper"], 7),
                         (INK["sumi"], ACC["amber"], 4.5), (INK["paperHi"], ACC["red"], 4.5),
                         (ACC["tealInk"], INK["coal"], 4.5), (ACC["redInk"], INK["coal"], 4.5)]:
        c = contrast(fg, bg)
        ok &= c >= need
        print(f"  {'ok ' if c >= need else 'LOW'} {fg} on {bg}  {c:5.2f} (>= {need})")
    return ok


# --------------------------------------------------------------------------- live state
def read_json(path: Path, default=None):
    try:
        return json.loads(path.read_text())
    except (OSError, ValueError):
        return copy.deepcopy(default) if default is not None else {}


def hub_desktop() -> dict:
    try:
        out = subprocess.run(["ryoku-hub", "desktop", "get"], capture_output=True, text=True, timeout=20)
        return json.loads(out.stdout).get("desktop", {})
    except (OSError, ValueError, subprocess.SubprocessError):
        return {}


def has_battery() -> bool:
    ps = Path("/sys/class/power_supply")
    try:
        return any((d / "type").read_text().strip() == "Battery" for d in ps.iterdir())
    except OSError:
        return False


def monitors() -> list[dict]:
    try:
        mons = json.loads(subprocess.run(["hyprctl", "monitors", "-j"], capture_output=True, text=True,
                                         timeout=10).stdout)
        return [m for m in mons if not m.get("disabled")]
    except (OSError, ValueError, subprocess.SubprocessError):
        return []


# --------------------------------------------------------------------------- rice
# The bar: a compact strip that indexes the desktop and does not compete with
# the widgets. The widgets carry CPU/GPU/memory/network/media in detail, so the
# bar keeps only short readouts; everything else stays in the layout, hidden.
BAR_LAYOUT = {
    "left": ["launcher", "workspaces"],
    "center": ["clock"],
    "right": ["cpu", "gpu", "memory", "network", "volume", "battery", "status", "quick",
              "media", "cputemp", "storage", "brightness", "bluetooth", "power", "ai", "layout"],
    "version": 1,
}
BAR_SHOWN = {"cpu", "gpu", "memory", "network", "volume", "status", "quick"}
BAR_TOGGLES = ["battery", "bluetooth", "brightness", "cpu", "cpuTemperature", "gpu", "layout",
               "media", "memory", "mpris", "network", "power", "quick", "status", "storage",
               "volume", "weather", "claude"]


def look_shell(p: dict) -> dict:
    s = read_json(CFG / "ryoku" / "shell.json")
    s.update({
        "fontFamily": TYPE["ui"],
        "roundness": 0, "frameCorner": 0, "frameRadius": 0, "osdRadius": 0,
        "frameBorder": 1, "osdOpacity": 1,
        "deckFrostEnabled": False, "surfaceColor": INK["sumi"],
        "showJapaneseGloss": True,
        "themePalette": {k: v for k, v in p.items() if not k.startswith("color") and k not in ("foreground", "cursor")},
    })
    qs = s.setdefault("qsbar", {})
    shown = set(BAR_SHOWN) | ({"battery"} if has_battery() else set())
    widgets = dict(qs.get("widgets", {}))
    alias = {"cputemp": "cpuTemperature", "ai": "claude"}
    for key in BAR_TOGGLES:
        widgets[key] = False
    for wid in shown:
        widgets[alias.get(wid, wid)] = True
    qs.update({
        "barShellStyle": "full", "barCornerRadius": 0, "barFrostEnabled": False,
        "barShadowEnabled": False, "barBorderEnabled": True, "barColor": "accent",
        "barGapTop": 0, "barGapLeft": 0, "barGapRight": 0, "barGapBottom": 0,
        "barPosition": "top", "barScale": 0.84, "barAutoHide": False,
        "panelTooltipBorderEnabled": True, "widgetColorStyles": "-",
        "workspaceStyle": "kanji", "workspaceMode": "5",
        "launcherLogoMode": "icon",
        "layout": BAR_LAYOUT, "widgets": widgets,
    })
    th = s.setdefault("theme", {})
    attrs = th.setdefault("attributes", {})
    attrs.setdefault("sizing", {}).update({"border_width": 1, "radius_widget": 0, "radius_window": 0})
    attrs["font"] = {"primary": TYPE["ui"], "secondary": TYPE["display"], "tertiary": TYPE["mono"]}
    attrs["window_opacity"] = 1
    th["theme"] = SLUG
    s.setdefault("notifications", {}).update({"show_images": True})
    return s


def look_hypr() -> dict:
    d = hub_desktop()
    app = d.get("appearance", {})
    app.update({
        "activeBorder": ACC["amber"], "inactiveBorder": INK["dirt"],
        "borderFollowsPalette": False, "animatedBorder": False,
        "borderSize": SHAPE["border"], "gapsIn": SHAPE["gapsIn"], "gapsOut": SHAPE["gapsOut"],
        "rounding": SHAPE["radius"], "activeOpacity": 1, "inactiveOpacity": 1, "fullscreenOpacity": 1,
        # no glass: blur off everywhere
        "blurEnabled": False, "blurPopups": False, "blurSpecial": False, "blurXray": False,
        "glowEnabled": False, "wobblyWindows": False, "dimInactive": False,
        # a hard paste-up shadow: offset, no softness
        "shadowEnabled": True, "shadowColor": "#000000", "shadowRange": 2, "shadowPower": 4,
        "shadowOffsetX": 6, "shadowOffsetY": 6, "shadowSpread": 0, "animations": True,
    })
    cur = d.get("cursor", {})
    cur.update({"theme": T["cursor"]["theme"], "size": T["cursor"]["size"]})
    # Motion is mechanical: short, quick, nearly linear, like an old window
    # manager redrawing. Nothing bounces, nothing zooms far.
    curves = [
        {"name": "dennoSnap", "x0": 0.25, "y0": 0.0, "x1": 0.10, "y1": 1.0},
        {"name": "dennoLine", "x0": 0.30, "y0": 0.0, "x1": 0.70, "y1": 1.0},
    ]
    a = lambda leaf, speed, bez, style="": {"leaf": leaf, "enabled": True, "speed": speed, "bezier": bez, "style": style}
    items = [
        a("windowsIn", 2.2, "dennoSnap", "popin 96%"),
        a("windowsOut", 1.6, "dennoLine", "popin 98%"),
        a("windowsMove", 2.4, "dennoSnap"),
        a("fadeIn", 1.8, "dennoLine"),
        a("fadeOut", 1.6, "dennoLine"),
        a("fadeSwitch", 2.0, "dennoLine"),
        a("fadeDim", 2.0, "dennoLine"),
        a("border", 1.0, "dennoLine"),
        a("layersIn", 1.8, "dennoSnap", "fade"),
        a("layersOut", 1.4, "dennoLine", "fade"),
        a("workspaces", 2.6, "dennoSnap", "slide"),
        a("specialWorkspace", 2.4, "dennoSnap", "slidevert"),
    ]
    return {"appearance": app, "cursor": cur, "anim": {"curves": curves, "items": items},
            "windows": d.get("windows", {"tameMaximizeOnOpen": False})}


def look_launcher() -> dict:
    l = read_json(CFG / "ryoku" / "launcher.json")
    l.update({"variant": "hero", "radius": 0, "bgBlur": 0, "heroStrength": 0.55,
              "horizonColor": ACC["amber"], "horizonMode": "fixed", "overlayOpacity": 0.96,
              "showGreeting": False})
    return l


def rice(p: dict) -> dict:
    return {
        "schema": 1, "slug": SLUG, "name": T["riceName"], "author": "Ryoku",
        "blurb": T["kanji"] + "  " + T["blurb"],
        "tags": ["dark", "japanese", "analog", "grain", "editorial", "retro", "dense"],
        "createdWith": "ryoku-rice " + T["version"],
        "color": {"mode": "fixed", "palette": "palette.json", "themeApps": True},
        "assets": {"wallpaper": "wall.png", "hero": "hero.jpg", "cursor": T["cursor"]["theme"],
                   "lock": "clockwork/orbital"},
        "layers": None,
        "look": {
            "decor": {}, "ryogami": {},
            "hypr": look_hypr(),
            "shell": look_shell(p),
            "launcher": look_launcher(),
            "plugins": {},
            "theme": {"followWallpaper": False, "themeApps": True},
        },
    }


def scheme() -> dict:
    a = ANSI
    names = ["black", "red", "green", "yellow", "blue", "magenta", "cyan", "white"]
    return {"dark": {
        "mPrimary": ACC["amber"], "mOnPrimary": INK["sumi"],
        "mSecondary": ACC["teal"], "mOnSecondary": INK["sumi"],
        "mTertiary": ACC["redInk"], "mOnTertiary": INK["sumi"],
        "mError": ACC["redInk"], "mOnError": INK["sumi"],
        "mSurface": INK["sumi"], "mOnSurface": INK["paper"],
        "mSurfaceVariant": INK["dirt"], "mOnSurfaceVariant": INK["grey"],
        "mHover": ACC["amberDeep"], "mOnHover": ACC["amberInk"],
        "mOutline": INK["greyLo"], "mShadow": "#000000",
        "terminal": {
            "normal": {n: a[f"color{i}"] for i, n in enumerate(names)},
            "bright": {n: a[f"color{i + 8}"] for i, n in enumerate(names)},
            "foreground": INK["paper"], "background": INK["sumi"], "cursor": ACC["amber"],
            "selectionFg": INK["paperHi"], "selectionBg": ACC["redDeep"],
        },
    }}


# --------------------------------------------------------------------------- app configs
def kitty_conf() -> str:
    ansi = "\n".join(f"color{i:<3} {ANSI[f'color{i}']}" for i in range(16))
    return f"""# Dennō for kitty. Generated by Dennō build.py from design/tokens.json.
# Included last (from user.conf), so it wins over current-theme.conf.

background {INK['sumi']}
foreground {INK['paper']}
{ansi}

font_family      family="{TYPE['mono']}"
bold_font        auto
italic_font      auto
bold_italic_font auto
font_size        {TYPE['monoSize']}.0
modify_font      cell_height 108%
disable_ligatures always

window_padding_width 10 14
placement_strategy   top-left
hide_window_decorations yes
confirm_os_window_close 0

# an amber block, like a phosphor terminal; it stops blinking after a while
cursor_shape            block
cursor_blink_interval   0.6
cursor_stop_blinking_after 10
cursor                  {ACC['amber']}
cursor_text_color       {INK['sumi']}
cursor_trail            0

# selection is the red plate
selection_background {ACC['redDeep']}
selection_foreground {INK['paperHi']}
url_color            {ACC['tealInk']}
url_style            straight
mark1_background     {ACC['amber']}

dynamic_background_opacity no
background_opacity 1.0

# tabs read like an index: number, title
tab_bar_edge          top
tab_bar_style         separator
tab_separator         " │ "
tab_title_template    "{{fmt.fg._C9962E}}{{index:02d}}{{fmt.fg.tab}} {{title}}"
active_tab_foreground   {INK['sumi']}
active_tab_background   {ACC['amber']}
active_tab_font_style   bold
inactive_tab_foreground {INK['grey']}
inactive_tab_background {INK['coal']}
tab_bar_background      {INK['coal']}
tab_bar_margin_height   0 4

active_border_color   {ACC['amber']}
inactive_border_color {INK['dirt']}
window_border_width   1px
draw_minimal_borders  yes
"""


def fontconfig() -> str:
    return f"""<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
<!-- Dennō typography. Generated by Dennō build.py; removed by its rollback.sh. -->
<fontconfig>
  <alias binding="same">
    <family>sans-serif</family>
    <prefer><family>{TYPE['ui']}</family><family>{TYPE['uiJp']}</family></prefer>
  </alias>
  <alias binding="same">
    <family>serif</family>
    <prefer><family>{TYPE['mincho']}</family></prefer>
  </alias>
  <alias binding="same">
    <family>monospace</family>
    <prefer><family>{TYPE['mono']}</family><family>Noto Sans Mono CJK JP</family></prefer>
  </alias>
  <match target="pattern">
    <test name="lang" compare="contains"><string>ja</string></test>
    <edit name="family" mode="prepend"><string>{TYPE['uiJp']}</string></edit>
  </match>
  <alias><family>{TYPE['ui']}</family><default><family>{TYPE['uiJp']}</family></default></alias>
  <alias><family>{TYPE['mono']}</family><default><family>Noto Sans Mono CJK JP</family></default></alias>
</fontconfig>
"""


def hypr_lua() -> str:
    def rgb(h): return f'rgb({h.lstrip("#")})'
    return f"""-- Dennō: the Hyprland settings a Ryoku rice cannot carry.
-- Generated by Dennō build.py. Loaded from user.lua (a marked block
-- the Dennō installer adds). Borders, gaps, shadow and animation curves live
-- in the rice and reach settings.lua through Ryoku Settings.

hl.config({{
  misc = {{
    background_color = 0xff{INK['sumi'].lstrip('#')},
    disable_hyprland_logo = true,
    disable_splash_rendering = true,
    font_family = "{TYPE['mono']}",
  }},
  binds = {{
    workspace_back_and_forth = true,
  }},
  dwindle = {{
    preserve_split = true,
  }},
  group = {{
    ["col.border_active"] = "{rgb(ACC['amber'])}",
    ["col.border_inactive"] = "{rgb(INK['dirt'])}",
    ["col.border_locked_active"] = "{rgb(ACC['red'])}",
    groupbar = {{
      enabled = true,
      font_family = "{TYPE['mono']}",
      font_size = 10,
      height = 16,
      gradients = true,
      rounding = 0,
      gradient_rounding = 0,
      indicator_height = 0,
      keep_upper_gap = false,
      text_color = "{rgb(INK['sumi'])}",
      ["col.active"] = "{rgb(ACC['amber'])}",
      ["col.inactive"] = "{rgb(INK['ash'])}",
    }},
  }},
}})

local function fit(w, h)
  return {{ "min(" .. w .. ", monitor_w * 0.9)", "min(" .. h .. ", monitor_h * 0.85)" }}
end

-- small tools float, centred, at a size that suits them
hl.window_rule({{
  name   = "denno-tools",
  match  = {{ class = "^(org\\\\.pulseaudio\\\\.pavucontrol|pavucontrol|com\\\\.saivert\\\\.pwvucontrol|nm-connection-editor|blueman-manager|qt6ct|nwg-look)$" }},
  float  = true,
  size   = fit(860, 560),
  center = true,
}})

hl.window_rule({{
  name   = "denno-file-pickers",
  match  = {{ title = "^(Open File|Save File|Save As|Choose Files|Open Folder|Select a File)$" }},
  float  = true,
  size   = fit(1100, 700),
  center = true,
}})

-- a terminal opened with class "denno-scratch" floats as a small console
hl.window_rule({{
  name   = "denno-console",
  match  = {{ class = "^(denno-scratch)$" }},
  float  = true,
  size   = fit(900, 520),
  center = true,
}})

hl.window_rule({{
  name   = "denno-pip",
  match  = {{ title = "^(Picture-in-Picture|Picture in picture)$" }},
  float  = true,
  pin    = true,
  size   = {{ "monitor_w * 0.24", "monitor_h * 0.24" }},
  move   = {{ "monitor_w * 0.74", "monitor_h * 0.72" }},
}})

hl.window_rule({{
  name       = "denno-auth-dim",
  match      = {{ class = "^(hyprpolkitagent|org\\\\.kde\\\\.polkit-kde-authentication-agent-1)$" }},
  dim_around = true,
}})
"""


# --------------------------------------------------------------------------- plugins
def assemble_plugins(plates: Path) -> None:
    """Copy each widget with the shared components and the grain tiles.
    The shared files are copied in (not imported) so every plugin is
    self-contained, as Ryoku's plugin rules require."""
    pal = (ROOT / "common" / "Pal.qml").read_text()
    for k, v in {**INK, **ACC}.items():
        pal = pal.replace(f"@{k}@", v)
    # Ryoku draws each desktop widget on every monitor; the widgets show only here
    pal = pal.replace("@primaryScreen@", screens().get("primary") or "")
    dest = OUT / "plugins"
    for pid in PLUGINS:
        d = dest / pid
        if d.exists():
            shutil.rmtree(d)
        shutil.copytree(ROOT / "plugins" / pid, d)
        for qml in (ROOT / "common").glob("*.qml"):
            (d / "content" / qml.name).write_text(pal if qml.name == "Pal.qml" else qml.read_text())
        (d / "assets").mkdir(exist_ok=True)
        for tile in ("grain.png", "scan.png"):
            shutil.copy(plates / tile, d / "assets" / tile)
        man = json.loads((d / "manifest.json").read_text())
        files = set(man.get("files", []))
        files |= {f"content/{q.name}" for q in (ROOT / "common").glob("*.qml")}
        files |= {"assets/grain.png", "assets/scan.png"}
        man["files"] = sorted(f for f in files if (d / f).exists())
        (d / "manifest.json").write_text(json.dumps(man, indent=2, ensure_ascii=False) + "\n")


def placement() -> dict:
    """Widget positions on the primary (leftmost-at-origin) monitor."""
    mons = monitors()
    prim = next((m for m in mons if m.get("x", 0) == 0 and m.get("y", 0) == 0), mons[0] if mons else None)
    w = int(prim["width"] / (prim.get("scale") or 1)) if prim else 1920
    lay = T["layout"]
    return {
        "denno-masthead": lay["masthead"],
        "denno-spec": lay["spec"],
        "denno-deck": {"x": w - lay["deck"]["xFromRight"], "y": lay["deck"]["y"]},
        "denno-index": {"x": w - lay["index"]["xFromRight"], "y": lay["index"]["y"]},
    }


def screens() -> dict:
    """Which output gets which plate: the monitor at the origin is primary."""
    mons = monitors()
    prim = next((m["name"] for m in mons if m.get("x", 0) == 0 and m.get("y", 0) == 0), None)
    other = [m["name"] for m in mons if m["name"] != prim]
    return {"primary": prim, "secondary": other}


# --------------------------------------------------------------------------- main
def main() -> int:
    p = palette()
    print("Palette audit:")
    ok = audit(p)
    print("Type: " + ", ".join(f"{k}={v}" for k, v in TYPE.items() if not k.endswith("Size")))
    if "--check" in sys.argv:
        return 0 if ok else 1
    if not ok:
        print("palette audit failed; fix design/tokens.json", file=sys.stderr)
        return 1

    plates = OUT / "plates"
    if "--plugins" in sys.argv:
        if not (plates / "grain.png").exists():
            print("run a full ./build.py first", file=sys.stderr)
            return 1
        assemble_plugins(plates)
        (OUT / "plugins" / "placement.json").write_text(json.dumps(placement(), indent=2) + "\n")
        print("plugins assembled into build/plugins/")
        return 0

    if OUT.exists():
        shutil.rmtree(OUT)
    for sub in ("rice", "kitty", "fontconfig", "hypr", f"scheme/{SLUG}", "plugins", "plates"):
        (OUT / sub).mkdir(parents=True)

    r = subprocess.run([sys.executable, "-I", str(ROOT / "wallpaper" / "render.py"), str(plates)])
    if r.returncode != 0:
        return r.returncode
    for f in ("wall.png", "wall-preview.png", "hero.jpg"):
        shutil.copy(plates / f, OUT / "rice" / f)
    shutil.copy(plates / "wall-preview.png", OUT / "rice" / "preview.png")

    (OUT / "rice" / "palette.json").write_text(json.dumps(p, indent=2) + "\n")
    (OUT / "rice" / "rice.json").write_text(json.dumps(rice(p), indent=2, ensure_ascii=False) + "\n")
    (OUT / "kitty" / "denno.conf").write_text(kitty_conf())
    (OUT / "fontconfig" / "60-denno.conf").write_text(fontconfig())
    (OUT / "hypr" / "denno.lua").write_text(hypr_lua())
    sd = OUT / "scheme" / SLUG
    (sd / "scheme.json").write_text(json.dumps(scheme(), indent=2, ensure_ascii=False) + "\n")
    (sd / "meta.json").write_text(json.dumps({"label": "Dennō " + T["kanji"], "provider": "Ryoku"},
                                             indent=2, ensure_ascii=False) + "\n")
    shutil.copy(plates / "wall-preview.png", sd / "preview.png")

    assemble_plugins(plates)
    (OUT / "plugins" / "placement.json").write_text(json.dumps(placement(), indent=2) + "\n")
    (OUT / "screens.json").write_text(json.dumps(screens(), indent=2) + "\n")
    (OUT / "type.env").write_text("".join(f"TYPE_{k.upper()}={json.dumps(v)}\n" for k, v in TYPE.items()
                                          if not k.endswith("Size")))
    print(f"built into {OUT.relative_to(ROOT)}/")
    return 0


if __name__ == "__main__":
    sys.exit(main())
