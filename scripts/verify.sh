#!/usr/bin/env bash
# 電脳 Dennō verification: checks the live desktop, not the files on disk.
#   scripts/verify.sh       exit 0 when every check passes
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
[[ -f $ROOT/build/type.env ]] && source "$ROOT/build/type.env"
fails=0
ok()   { printf '  %sok%s   %s\n' "$c_amb" "$c_off" "$1"; }
bad()  { printf '  %sFAIL%s %s  %s(%s)%s\n' "$c_red" "$c_off" "$1" "$c_dim" "$2" "$c_off"; fails=$((fails+1)); }
check() { local name="$1" got="$2" want="$3"; [[ $got == "$want" ]] && ok "$name" || bad "$name" "got '$got', want '$want'"; }
lc() { tr '[:upper:]' '[:lower:]'; }
tok() { jq -r "$1" "$ROOT/design/tokens.json" | lc; }
SH="$CFG/ryoku/shell.json"

step "Ryoku"
check "active rice"           "$(active_rice)" "$SLUG"
check "palette primary"       "$(jq -r .primary ~/.cache/ryoku/colors.json | lc)" "$(tok .accent.amber)"
check "palette surface"       "$(jq -r .surface ~/.cache/ryoku/colors.json | lc)" "$(tok .ink.sumi)"
check "palette text"          "$(jq -r .onSurface ~/.cache/ryoku/colors.json | lc)" "$(tok .ink.paper)"
check "colour scheme"         "$(jq -r .theme.theme "$SH")" "$SLUG"
check "shell font"            "$(jq -r .fontFamily "$SH")" "${TYPE_UI:-IBM Plex Sans}"
check "bar: one full strip"   "$(jq -r .qsbar.barShellStyle "$SH")" "full"
check "bar: no frost"         "$(jq -r .qsbar.barFrostEnabled "$SH")" "false"
check "bar: kanji workspaces" "$(jq -r .qsbar.workspaceStyle "$SH")" "kanji"

step "Hyprland"
if [[ $(ryoku wm status 2>/dev/null | awk -F': ' '/^Provider/{print $2}') == hyprland ]]; then
    check "border size" "$(hyprctl getoption general:border_size -j | jq .int)" "$(tok .shape.border)"
    check "rounding"    "$(hyprctl getoption decoration:rounding -j | jq .int)" "0"
    check "gaps in"     "$(hyprctl getoption general:gaps_in -j | jq -r .css | awk '{print $1}')" "$(tok .shape.gapsIn)"
    check "gaps out"    "$(hyprctl getoption general:gaps_out -j | jq -r .css | awk '{print $1}')" "$(tok .shape.gapsOut)"
    check "blur off"    "$(hyprctl getoption decoration:blur:enabled -j | jq -r 'if has("bool") then .bool else .int end')" "false"
    border="$(hyprctl getoption general:col.active_border -j | jq -r '.gradient // .custom // .str')"
    [[ ${border,,} == *"$(tok .accent.amber | tr -d '#')"* ]] && ok "active border amber" || bad "active border amber" "$border"
    if grep -qxF -e "$LUA_BEGIN" "$CFG/hypr/user.lua" 2>/dev/null; then
        luac -p "$CFG/hypr/user.lua" && ok "user.lua parses" || bad "user.lua parses" "luac"
        check "background" "$(hyprctl getoption misc:background_color -j | jq .int)" "$((0xff$(tok .ink.sumi | tr -d '#')))"
    else
        note "user.lua block not installed (--no-hypr)"
    fi
    errs="$(hyprctl configerrors 2>/dev/null | grep -v '^$' | grep -vi 'no errors' || true)"
    [[ -z $errs ]] && ok "no Hyprland config errors" || bad "no Hyprland config errors" "$errs"
fi

step "Widgets and wallpaper"
for p in "${PLUGINS[@]}"; do
    plugin_installed "$p" && ok "$p installed" || bad "$p installed" "ryoku plugin list"
    check "$p on the desktop" "$(jq -r --arg p "$p" '.[$p] | "\(.enabled) \(.host)"' "$CFG/ryoku/plugins.json")" "true desktopWidget"
done
[[ -f $PLATES/side.png ]] && ok "left-screen plate kept" || bad "left-screen plate kept" "$PLATES/side.png"

step "Apps and type"
grep -qxF "include denno.conf" "$CFG/kitty/user.conf" 2>/dev/null && ok "kitty includes denno.conf" || bad "kitty includes denno.conf" "user.conf"
check "kitty background" "$(awk '$1=="background"{print tolower($2)}' "$CFG/kitty/denno.conf")" "$(tok .ink.sumi)"
check "kitty cursor"     "$(awk '$1=="cursor"{print tolower($2)}' "$CFG/kitty/denno.conf")" "$(tok .accent.amber)"
check "monospace"        "$(fc-match -f '%{family[0]}' monospace)" "${TYPE_MONO:-IBM Plex Mono}"
check "kanji glyph source" "$(fc-match -f '%{family[0]}' 'sans-serif:charset=7d99')" "Noto Sans CJK JP"
check "cursor"           "$(gsettings get org.gnome.desktop.interface cursor-theme)" "'Bibata-Modern-Classic'"

echo
(( fails == 0 )) && step "All checks pass" || { warn "$fails check(s) failed"; exit 1; }
