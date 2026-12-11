# Dennō shared shell helpers. Sourced by install.sh, rollback.sh, verify.sh.
# shellcheck shell=bash

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
# backups live with the project, so nothing is scattered through the home directory
STATE_ROOT="$ROOT/backups"
SLUG="$(jq -r .slug "$ROOT/design/tokens.json")"
PLUGINS=(denno-masthead denno-spec denno-deck denno-index)
SCHEME_DIR="$DATA/ryoku/themes/$SLUG"
# the left screen's plate is kept inside the project (it is derived from a
# Wallhaven photo that is not ours to redistribute, so it is git-ignored)
PLATES="$ROOT/plates"
MARK_BEGIN="# >>> denno-rice (managed by Dennō; its scripts/rollback.sh removes this block) >>>"
MARK_END="# <<< denno-rice <<<"
LUA_BEGIN="-- >>> denno-rice (managed by Dennō; its scripts/rollback.sh removes this block) >>>"
LUA_END="-- <<< denno-rice <<<"
# the begin markers written by earlier versions; strip_block removes these too
LEGACY_MARK_BEGIN="# >>> denno-rice (managed by ~/Ryoku/denno; scripts/rollback.sh removes this block) >>>"
LEGACY_LUA_BEGIN="-- >>> denno-rice (managed by ~/Ryoku/denno; scripts/rollback.sh removes this block) >>>"
# a sibling rice installed by the same kind of scripts in the parent folder
# (the author keeps Dennō inside a larger rice project); only one at a time
SIBLING_STAMP="$ROOT/../backups/installed"

if [[ -t 1 ]]; then
    c_amb=$'\e[38;2;201;150;46m'; c_dim=$'\e[38;2;138;133;123m'; c_red=$'\e[38;2;224;122;108m'; c_off=$'\e[0m'
else
    c_amb=""; c_dim=""; c_red=""; c_off=""
fi
step() { printf '%s■%s %s\n' "$c_amb" "$c_off" "$*"; }
note() { printf '  %s%s%s\n' "$c_dim" "$*" "$c_off"; }
warn() { printf '  %s!%s %s\n' "$c_red" "$c_off" "$*" >&2; }
die()  { printf '%s✕%s %s\n' "$c_red" "$c_off" "$*" >&2; exit 1; }

DRY=0
run() {
    if (( DRY )); then note "would run: $*" >&2; return 0; fi
    "$@"
}

strip_block() {
    local file="$1" begin="$2" end="$3"
    [[ -f $file ]] || return 0
    local tmp
    tmp="$(mktemp "$file.XXXXXX")"
    awk -v b="$begin" -v e="$end" -v l1="$LEGACY_MARK_BEGIN" -v l2="$LEGACY_LUA_BEGIN" '
        $0 == b || $0 == l1 || $0 == l2 { skip = 1; next }
        $0 == e { skip = 0; next }
        !skip { print }' "$file" > "$tmp"
    sed -i -e :a -e '/^\n*$/{$d;N;ba' -e '}' "$tmp"
    cat "$tmp" > "$file"
    rm -f "$tmp"
}
put_block() {
    local file="$1" begin="$2" end="$3" body="$4"
    mkdir -p "$(dirname "$file")"
    touch "$file"
    strip_block "$file" "$begin" "$end"
    { [[ -s $file ]] && printf '\n'; printf '%s\n%s\n%s\n' "$begin" "$body" "$end"; } >> "$file"
}

active_rice() { cat "$CFG/ryoku/rices/.active" 2>/dev/null || true; }
active_lock() { ryoku-hub lock list 2>/dev/null | jq -r '.active // empty'; }
latest_backup() { ls -1d "$STATE_ROOT"/*/ 2>/dev/null | sort | tail -1 | sed 's:/$::'; }
plugin_installed() { ryoku plugin list --json 2>/dev/null | jq -e --arg id "$1" 'any(.[]?; .id == $id)' >/dev/null; }
shared_wallpaper() { head -1 "$HOME/.local/state/ryoku-wallpaper" 2>/dev/null || true; }
