#!/usr/bin/env bash
# 電脳 Dennō rollback: return the desktop to how it was before install.sh.
#
#   scripts/rollback.sh [--dry-run] [--backup <dir>] [--purge]
#
#   --backup <dir>  which backup to restore (default: the latest)
#   --purge         also delete the Dennō rice and colour scheme from Ryoku's
#                   catalogues (kept by default, so the look can be re-applied
#                   from Ryoku Hub without reinstalling)
#
# Order: the look first (Ryoku's own restore), then the left screen's
# wallpaper, then each file and value the installer changed. Marked blocks are
# removed from user.lua and kitty/user.conf rather than the files being
# replaced, so edits made after the install survive.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

PURGE=0 BK=""
while (( $# )); do
    case "$1" in
        --dry-run) DRY=1 ;;
        --purge) PURGE=1 ;;
        --backup) BK="${2:?--backup needs a directory}"; shift ;;
        -h|--help) sed -n '2,15p' "$0"; exit 0 ;;
        *) die "unknown option: $1" ;;
    esac
    shift
done
BK="${BK:-$(latest_backup)}"
[[ -n $BK && -f $BK/state.env ]] || die "no Dennō backup found under ${STATE_ROOT/#$HOME/\~}"
# shellcheck disable=SC1091
source "$BK/state.env"
LOG="$BK/changes.log"
log() { (( DRY )) || printf '%s  %s\n' "$(date +%H:%M:%S)" "$*" >> "$LOG"; }
step "Rolling back from ${BK/#$HOME/\~}"
note "restoring rice '${prev_rice:-?}', wallpaper '${prev_wallpaper:-?}'"
log "rollback start"

# ------------------------------------------------------------------ the look
step "Restoring the previous rice"
if [[ $(active_rice) == "$SLUG" ]]; then
    # `rice restore previous` replays the snapshot Ryoku took right before this
    # rice was applied. Bare `rice restore` resets to Ryoku's fresh-install
    # baseline (keyboard layout included): never use it here.
    if [[ -d $BK/rice-previous ]] && (( ! DRY )); then
        rm -rf "$CFG/ryoku/rices/.previous"
        cp -a "$BK/rice-previous" "$CFG/ryoku/rices/.previous"
    fi
    if ! run ryoku-hub rice restore previous >/dev/null; then
        warn "ryoku-hub rice restore previous failed; applying '${prev_rice}' instead"
        [[ -n ${prev_rice:-} ]] && run ryoku-hub rice apply "$prev_rice" >/dev/null
    fi
    if [[ -n ${prev_rice:-} ]] && (( ! DRY )); then
        printf '%s' "$prev_rice" > "$CFG/ryoku/rices/.active"
    fi
    log "rice restored: ${prev_rice:-}"
else
    note "$SLUG is not the active rice ($(active_rice)); the look is left as it is"
fi
if [[ -n ${prev_scheme:-} && $(jq -r '.theme.theme // ""' "$CFG/ryoku/shell.json") == "$SLUG" ]]; then
    run ryoku-shell theme "$prev_scheme"
    log "scheme: $prev_scheme"
fi

# ------------------------------------------------------------------ wallpaper
# the restore puts the shared wallpaper back; each screen had its own
# assignment, so each is pointed back at the shared picture explicitly
if [[ -n ${prev_wallpaper:-} && -f ${prev_wallpaper:-/nonexistent} ]]; then
    step "Wallpaper"
    (( DRY )) || sleep 2
    for out in $(jq -r '.primary // empty, .secondary[]?' "$ROOT/build/screens.json" 2>/dev/null); do
        run ryogami wallpaper set --screen "$out" "$prev_wallpaper" >/dev/null || warn "could not reset $out"
        log "wallpaper: $out -> $prev_wallpaper"
    done
    if [[ $(shared_wallpaper) != "$prev_wallpaper" ]]; then
        run ryogami wallpaper set "$prev_wallpaper" >/dev/null || warn "could not restore the shared wallpaper"
        log "wallpaper: all -> $prev_wallpaper"
    fi
fi

# ------------------------------------------------------------------ plugins
step "Removing the widgets"
for p in "${PLUGINS[@]}"; do
    was="plugin_${p//-/_}_was_installed"
    if [[ ${!was:-0} == 1 ]]; then note "$p was installed before Dennō; left in place"; continue; fi
    plugin_installed "$p" && run ryoku plugin remove "$p" >/dev/null
    run ryoku-plugins-place "$p" forget
    log "plugin removed: $p"
done

# ------------------------------------------------------------------ kitty
step "Kitty"
(( DRY )) || strip_block "$CFG/kitty/user.conf" "$MARK_BEGIN" "$MARK_END"
if [[ ${had_kitty_user:-1} == 0 && -f $CFG/kitty/user.conf && ! -s $CFG/kitty/user.conf ]]; then
    run rm -f "$CFG/kitty/user.conf"
fi
run rm -f "$CFG/kitty/denno.conf"
log "kitty block + denno.conf removed"

# ------------------------------------------------------------------ fontconfig
step "Fontconfig"
run rm -f "$CFG/fontconfig/conf.d/60-denno.conf"
rmdir "$CFG/fontconfig/conf.d" "$CFG/fontconfig" 2>/dev/null || true
run fc-cache -f >/dev/null
log "fontconfig removed"

# ------------------------------------------------------------------ Hyprland
step "Hyprland"
(( DRY )) || strip_block "$CFG/hypr/user.lua" "$LUA_BEGIN" "$LUA_END"
run rm -f "$CFG/hypr/denno.lua"
if [[ -f $CFG/hypr/user.lua ]] && ! luac -p "$CFG/hypr/user.lua" 2>/dev/null; then
    warn "user.lua does not parse after removing the block; restoring the pre-install copy"
    run cp "$BK/files/hypr/user.lua" "$CFG/hypr/user.lua"
fi
log "hypr block + denno.lua removed"

# ------------------------------------------------------------------ GTK / Qt
step "Cursor and Qt fonts"
[[ -n ${gs_cursor_theme:-} ]] && run gsettings set org.gnome.desktop.interface cursor-theme "$gs_cursor_theme"
if [[ -f $BK/files/ryoku/user_edits/qt6ct/qt6ct.conf ]]; then
    run install -m 0644 "$BK/files/ryoku/user_edits/qt6ct/qt6ct.conf" "$CFG/ryoku/user_edits/qt6ct/qt6ct.conf"
fi
if [[ -f $BK/files/qt6ct/qt6ct.conf ]]; then
    run install -m 0644 "$BK/files/qt6ct/qt6ct.conf" "$CFG/qt6ct/qt6ct.conf"
fi
log "cursor + qt restored"

# ------------------------------------------------------------------ purge
if (( PURGE )); then
    step "Purging the Dennō rice and colour scheme"
    [[ $(active_rice) != "$SLUG" ]] && run ryoku-hub rice delete "$SLUG" >/dev/null || true
    [[ $(jq -r '.theme.theme // ""' "$CFG/ryoku/shell.json") != "$SLUG" ]] && run rm -rf "$SCHEME_DIR" || true
    log "purged"
fi

# ------------------------------------------------------------------ safety net
if [[ -f $BK/files/ryoku/desktop.json ]] && (( ! DRY )); then
    want="$(jq -r '.desktop.input.kbLayout // empty' "$BK/files/ryoku/desktop.json")"
    got="$(ryoku-hub desktop get 2>/dev/null | jq -r '.desktop.input.kbLayout // empty')"
    if [[ -n $want && $want != "$got" ]]; then
        warn "keyboard layout is '$got' but was '$want' before Dennō."
        warn "Fix it in Ryoku Hub > Input, or: ryoku-hub rice restore previous"
    else
        note "keyboard layout: ${got:-default} (unchanged)"
    fi
fi

command -v ryoku >/dev/null && run ryoku wm act config.reload >/dev/null 2>&1 || true
(( DRY )) || rm -f "$STATE_ROOT/installed"
log "rollback done"
step "Rolled back. The backup stays at ${BK/#$HOME/\~} until you delete it."
