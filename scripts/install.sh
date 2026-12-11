#!/usr/bin/env bash
# 電脳 Dennō installer for a Ryoku Linux (Hyprland) desktop.
#
#   scripts/install.sh [--dry-run] [--no-apply] [--no-hypr]
#
#   --dry-run   print every change, make none
#   --no-apply  install everything but leave the current rice active
#   --no-hypr   leave hypr/user.lua alone (no window rules, groupbar colours
#               or misc background; the rice's own borders, gaps and
#               animations still apply through Ryoku)
#
# What it touches, and how each piece is undone (scripts/rollback.sh):
#   rice                 imported into Ryoku's catalogue and applied with
#                        `ryoku-hub rice apply` (Ryoku snapshots the prior look)
#   colour scheme        ~/.local/share/ryoku/themes/denno
#   widgets              four plugins via `ryoku plugin add`
#   left-screen plate    plates/side.png, set with `ryogami wallpaper set --screen`
#   kitty                denno.conf + a marked include block in user.conf
#   fontconfig           ~/.config/fontconfig/conf.d/60-denno.conf
#   Hyprland             hypr/denno.lua + a marked block in hypr/user.lua
#   cursor               gsettings (old value saved)
#   Qt fonts             the qt6ct overlay fork (old file saved)
# The lock screen is left as it is (stock Orbital). Every prior file and value
# goes to backups/<time>/ in this folder, and every step is logged there.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

APPLY=1 WITH_HYPR=1
for a in "$@"; do
    case "$a" in
        --dry-run) DRY=1 ;;
        --no-apply) APPLY=0 ;;
        --no-hypr) WITH_HYPR=0 ;;
        -h|--help) sed -n '2,25p' "$0"; exit 0 ;;
        *) die "unknown option: $a" ;;
    esac
done

# ------------------------------------------------------------------ preflight
step "Preflight"
for c in ryoku ryoku-hub ryoku-shell ryoku-plugins-place ryogami jq python3 fc-list fc-cache gsettings luac; do
    command -v "$c" >/dev/null || die "missing command: $c"
done
python3 -c 'import PIL, numpy' 2>/dev/null || die "python3 needs PIL and numpy (python-pillow, python-numpy)"
[[ -f $SIBLING_STAMP ]] && die "a sibling rice from the parent folder is installed ($SIBLING_STAMP). Roll it back first, so each rice keeps a clean backup."
for s in 3qq8jd 8o3v8o; do
    [[ -f $ROOT/wallpaper/src/$s.jpg ]] || die "wallpaper source missing: wallpaper/src/$s.jpg (download it from https://wallhaven.cc/w/$s)"
done
provider="$(ryoku wm status 2>/dev/null | awk -F': ' '/^Provider/{print $2}')"
[[ $provider == hyprland ]] || { warn "compositor is '${provider:-unknown}', not Hyprland: the Hyprland module is skipped"; WITH_HYPR=0; }
families="$(fc-list : family)"
for f in "Noto Sans CJK JP" "Noto Serif CJK JP" "IBM Plex Sans Condensed" "IBM Plex Mono"; do
    grep -qF "$f" <<<"$families" || die "font not installed: $f"
done
[[ -d /usr/share/icons/Bibata-Modern-Classic || -d $DATA/icons/Bibata-Modern-Classic ]] || die "cursor theme Bibata-Modern-Classic is not installed"
pre="$(ryoku-hub rice preflight 2>&1 || true)"
if printf '%s' "$pre" | jq -e '(.ok // .safe // true) == false' >/dev/null 2>&1; then
    die "Ryoku says the desktop cannot safely apply a rice right now: $pre"
fi

# ------------------------------------------------------------------ build
step "Building from design/tokens.json"
if (( DRY )); then note "would run: python3 build.py"; else python3 "$ROOT/build.py" | tail -2; fi
B="$ROOT/build"
[[ -f $B/type.env ]] && source "$B/type.env"
for p in "${PLUGINS[@]}"; do
    (( DRY )) || ryoku plugin validate "$B/plugins/$p" >/dev/null 2>&1 \
        || die "plugin $p does not validate: ryoku plugin validate $B/plugins/$p"
done

# ------------------------------------------------------------------ backup
# A reinstall over a live Dennō keeps the ORIGINAL backup: backing up the
# Dennō state again would make rollback "restore" Dennō.
REINSTALL=0
if [[ -f $STATE_ROOT/installed && $(active_rice) == "$SLUG" && -n $(latest_backup) ]]; then
    REINSTALL=1
    BK="$(latest_backup)"
    step "Reinstalling over Dennō; keeping the original backup ${BK/#$HOME/\~}"
else
    BK="$STATE_ROOT/$(date +%Y%m%d-%H%M%S)"
    step "Backing up the current state to ${BK/#$HOME/\~}"
fi
if (( ! DRY && ! REINSTALL )); then
    mkdir -p "$BK/files"
    {
        printf 'prev_rice=%q\n' "$(active_rice)"
        printf 'prev_lock=%q\n' "$(active_lock)"
        printf 'prev_scheme=%q\n' "$(jq -r '.theme.theme // "Default"' "$CFG/ryoku/shell.json" 2>/dev/null)"
        printf 'prev_wallpaper=%q\n' "$(shared_wallpaper)"
        printf 'gs_cursor_theme=%q\n' "$(gsettings get org.gnome.desktop.interface cursor-theme)"
        printf 'had_kitty_user=%d\n' "$([[ -f $CFG/kitty/user.conf ]] && echo 1 || echo 0)"
        for p in "${PLUGINS[@]}"; do
            printf 'plugin_%s_was_installed=%d\n' "${p//-/_}" "$(plugin_installed "$p" && echo 1 || echo 0)"
        done
        printf 'applied=%d\nwith_hypr=%d\n' "$APPLY" "$WITH_HYPR"
    } > "$BK/state.env"
    for f in hypr/user.lua kitty/user.conf ryoku/user_edits/qt6ct/qt6ct.conf qt6ct/qt6ct.conf \
             ryoku/plugins.json ryoku/shell.json ryoku/launcher.json ryoku/theme.json \
             ryoku/hub.toml ryoku/desktop.json ryoku/stage.json; do
        [[ -f $CFG/$f ]] && install -D -m 0644 "$CFG/$f" "$BK/files/$f"
    done
    [[ -f $HOME/.local/state/ryoku-wallpaper ]] && install -D -m 0644 "$HOME/.local/state/ryoku-wallpaper" "$BK/files/state/ryoku-wallpaper"
    note "previous rice: $(active_rice)   wallpaper: $(shared_wallpaper)"
fi
LOG="$BK/changes.log"
log() { (( DRY )) || printf '%s  %s\n' "$(date +%H:%M:%S)" "$*" >> "$LOG"; }
log "install start (reinstall=$REINSTALL apply=$APPLY hypr=$WITH_HYPR)"

# ------------------------------------------------------------------ rice
step "Importing the rice '$SLUG'"
if ryoku-hub rice list 2>/dev/null | jq -e --arg s "$SLUG" 'any(.[]?; .slug == $s)' >/dev/null; then
    run ryoku-hub rice delete "$SLUG" >/dev/null || warn "could not remove the old rice; importing over it"
fi
# an absolute path: ryoku-hub resolves relative ones against its own folder
run ryoku-hub rice import "$B/rice" >/dev/null
if (( ! DRY )) && ! ryoku-hub rice list 2>/dev/null | jq -e --arg s "$SLUG" 'any(.[]?; .slug == $s)' >/dev/null; then
    die "the rice was not imported as '$SLUG' (check riceName in design/tokens.json); nothing has been applied"
fi
log "rice imported: $SLUG"

step "Installing the colour scheme"
run mkdir -p "$SCHEME_DIR"
run cp -a "$B/scheme/$SLUG/." "$SCHEME_DIR/"
log "scheme: $SCHEME_DIR"

step "Keeping the plates in ${PLATES/#$HOME/\~}"
run mkdir -p "$PLATES"
run install -m 0644 "$B/plates/wall.png" "$B/plates/side.png" "$PLATES/"
log "plates: $PLATES/{wall,side}.png"

# ------------------------------------------------------------------ plugins
step "Installing the widgets: ${PLUGINS[*]}"
for p in "${PLUGINS[@]}"; do
    plugin_installed "$p" && run ryoku plugin remove "$p" >/dev/null
    run ryoku plugin add "$B/plugins/$p" --yes >/dev/null
    log "plugin added: $p"
done

# ------------------------------------------------------------------ kitty
step "Kitty: aged palette, amber block cursor, red selection"
run install -D -m 0644 "$B/kitty/denno.conf" "$CFG/kitty/denno.conf"
(( DRY )) || put_block "$CFG/kitty/user.conf" "$MARK_BEGIN" "$MARK_END" "include denno.conf"
log "kitty: denno.conf + include block in user.conf"

# ------------------------------------------------------------------ fontconfig
step "Fontconfig: the Dennō families and Japanese glyph forms"
run install -D -m 0644 "$B/fontconfig/60-denno.conf" "$CFG/fontconfig/conf.d/60-denno.conf"
run fc-cache -f >/dev/null
log "fontconfig: conf.d/60-denno.conf"

# ------------------------------------------------------------------ Hyprland
if (( WITH_HYPR )); then
    step "Hyprland: window rules, groupbar, background"
    run install -D -m 0644 "$B/hypr/denno.lua" "$CFG/hypr/denno.lua"
    if (( ! DRY )); then
        put_block "$CFG/hypr/user.lua" "$LUA_BEGIN" "$LUA_END" \
'do
  local f = (os.getenv("HOME") or "") .. "/.config/hypr/denno.lua"
  local h = io.open(f, "r")
  if h then h:close(); local ok, err = pcall(dofile, f); if not ok then print("denno-rice: " .. tostring(err)) end end
end'
        if ! luac -p "$CFG/hypr/user.lua" || ! luac -p "$CFG/hypr/denno.lua"; then
            if [[ -f $BK/files/hypr/user.lua ]]; then cp "$BK/files/hypr/user.lua" "$CFG/hypr/user.lua"; fi
            rm -f "$CFG/hypr/denno.lua"
            die "the Hyprland module failed to parse; user.lua restored from the backup"
        fi
    fi
    log "hypr: denno.lua + block in user.lua"
else
    note "Hyprland: user.lua left alone"
fi

# ------------------------------------------------------------------ Qt fonts
step "Qt fonts"
QTO="$CFG/ryoku/user_edits/qt6ct/qt6ct.conf"
if [[ -f $QTO ]] && (( ! DRY )); then
    sed -i \
        -e "s/^general=.*/general=\"${TYPE_UI:-IBM Plex Sans},10,-1,5,50,0,0,0,0,0\"/" \
        -e "s/^fixed=.*/fixed=\"${TYPE_MONO:-IBM Plex Mono},10,-1,5,50,0,0,0,0,0\"/" "$QTO"
    install -D -m 0644 "$QTO" "$CFG/qt6ct/qt6ct.conf"
    log "qt6ct fonts"
elif [[ ! -f $QTO ]]; then
    note "no qt6ct overlay fork; Qt keeps Ryoku's fonts (colours still follow the palette)"
fi

# ------------------------------------------------------------------ apply
if (( APPLY )); then
    step "Applying the rice (Ryoku saves the current look first)"
    run ryoku-hub rice apply "$SLUG" >/dev/null
    log "rice applied"
    if (( REINSTALL && ! DRY )) && [[ -d $BK/rice-previous ]]; then
        sleep 2
        rm -rf "$CFG/ryoku/rices/.previous"
        cp -a "$BK/rice-previous" "$CFG/ryoku/rices/.previous"
    fi
    step "Applying the colour scheme"
    run ryoku-shell theme "$SLUG"
    # the rice rewrites plugins.json, so the widgets are placed after it
    step "Placing the widgets"
    for p in "${PLUGINS[@]}"; do
        run ryoku-plugins-place "$p" seed
        run ryoku-plugins-place "$p" host desktopWidget
        run ryoku-plugins-place "$p" enabled true
        x="$(jq -r --arg p "$p" '.[$p].x' "$B/plugins/placement.json")"
        y="$(jq -r --arg p "$p" '.[$p].y' "$B/plugins/placement.json")"
        run ryoku-plugins-place "$p" desktopWidget "$x" "$y" 1 false
    done
    log "widgets placed"
    # Each screen gets its own explicit assignment: a screen that only follows
    # the shared wallpaper comes back blank after a shell restart, one with its
    # own assignment is repainted. Main plate on the primary, photocopy on the rest.
    (( DRY )) || sleep 2
    main="$(shared_wallpaper)"; [[ -f $main ]] || main="$PLATES/wall.png"
    prim="$(jq -r '.primary // empty' "$B/screens.json")"
    if [[ -n $prim ]]; then
        step "Main plate on $prim"
        run ryogami wallpaper set --screen "$prim" "$main" >/dev/null
        log "wallpaper: $prim -> $main"
    fi
    for out in $(jq -r '.secondary[]?' "$B/screens.json"); do
        step "Left-screen plate on $out"
        run ryogami wallpaper set --screen "$out" "$PLATES/side.png" >/dev/null
        log "wallpaper: $out -> $PLATES/side.png"
    done
    run gsettings set org.gnome.desktop.interface cursor-theme "Bibata-Modern-Classic"
    [[ $provider == hyprland ]] && run hyprctl setcursor Bibata-Modern-Classic 24 >/dev/null || true
    [[ $provider == hyprland ]] && run ryoku wm act config.reload >/dev/null || true
    log "cursor + compositor reload"
else
    note "--no-apply: '$SLUG' is in Ryoku's rice catalogue; apply it from the Hub or with: ryoku-hub rice apply $SLUG"
fi

if (( APPLY && ! DRY && ! REINSTALL )) && [[ -d $CFG/ryoku/rices/.previous ]]; then
    sleep 2
    cp -a "$CFG/ryoku/rices/.previous" "$BK/rice-previous"
fi
(( DRY )) || date -Is > "$STATE_ROOT/installed"
log "install done"
step "Done. Verify with scripts/verify.sh; undo with scripts/rollback.sh"
