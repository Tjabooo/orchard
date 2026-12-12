#!/usr/bin/env bash
# orchard installer: everything goes into your home directory, no root needed.
#
#   ./install.sh            install / update assets and link the configs
#   ./install.sh --links    only (re)link configs, skip downloads
#   ./install.sh --assets   only download / update themes, icons, cursor, fonts, Quickshell
#   ./install.sh --check    list what is missing
#
# Downloads (cached in ~/.cache/orchard/src):
#   - Quickshell from the Arch repos, unpacked into ~/.local/opt/quickshell when the
#     `quickshell` package is not installed
#   - MacTahoe GTK + icon themes and wallpapers (vinceliuice, GPL-3.0)
#   - the macOS cursor (ful1e5/apple_cursor, GPL-3.0)
#   - Apple's SF Pro / SF Mono / SF Compact fonts from developer.apple.com
#     (Apple's licence: for use on Apple platforms; they are not part of this repo)
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/orchard/src"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
CONF="${XDG_CONFIG_HOME:-$HOME/.config}"
BIN="$HOME/.local/bin"
MODE="${1:-all}"

say()  { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m==>\033[0m %s\n' "$*" >&2; }

need_cmds=(hyprctl hyprlock hypridle grim slurp wl-copy wpctl brightnessctl nmcli playerctl git curl 7z bsdtar python3 kitty)
check() {
    local missing=()
    for c in "${need_cmds[@]}"; do command -v "$c" >/dev/null || missing+=("$c"); done
    if ((${#missing[@]})); then
        warn "missing commands: ${missing[*]}"
        warn "on Arch: sudo pacman -S --needed hyprlock hypridle grim slurp wl-clipboard wireplumber brightnessctl networkmanager playerctl git curl 7zip libarchive python kitty"
    else
        say "all required commands are present"
    fi
    command -v bluetoothctl >/dev/null || warn "optional: bluez-utils (Bluetooth in Control Center)"
    command -v cliphist >/dev/null || warn "optional: cliphist (clipboard history in Spotlight)"
    command -v nautilus >/dev/null || warn "optional: nautilus (the Finder; thunar works too)"
}

# ---- Quickshell ------------------------------------------------------------------------------
install_quickshell() {
    if command -v quickshell >/dev/null && [[ "$(command -v quickshell)" == /usr/* ]]; then
        say "Quickshell: using the system package"; return
    fi
    local dest="$HOME/.local/opt/quickshell" mirror idx
    mirror="$(grep -m1 '^Server' /etc/pacman.d/mirrorlist 2>/dev/null | sed 's/Server = //;s/\$repo/extra/;s/\$arch/x86_64/')"
    [[ -n "$mirror" ]] || { warn "no pacman mirror found: install quickshell yourself (sudo pacman -S quickshell)"; return; }
    say "Quickshell: unpacking the Arch package into $dest"
    mkdir -p "$CACHE/pkg" "$dest"
    idx="$(curl -fsSL "$mirror/")"
    for p in quickshell cpptrace libdwarf; do
        local f
        f="$(grep -oE "[\"/>]$p-[0-9][^\"<>]*-x86_64\.pkg\.tar\.zst" <<<"$idx" | cut -c2- | sort -uV | tail -1 || true)"
        [[ -n "$f" ]] || { warn "  $p not found on $mirror"; continue; }
        [[ -f "$CACHE/pkg/$f" ]] || curl -fsSL -o "$CACHE/pkg/$f" "$mirror/$f"
        bsdtar -xf "$CACHE/pkg/$f" -C "$dest" usr
    done
}

# ---- themes, icons, cursor, fonts, wallpapers ------------------------------------------------
clone() { # url dir
    if [[ -d "$2/.git" ]]; then git -C "$2" pull -q --ff-only || true
    else git clone -q --depth 1 "$1" "$2"; fi
}

install_gtk() {
    clone https://github.com/vinceliuice/MacTahoe-gtk-theme "$CACHE/MacTahoe-gtk-theme"
    mkdir -p "$DATA/themes"
    for v in Light Dark; do
        rm -rf "$DATA/themes/MacTahoe-$v"
        tar -xJf "$CACHE/MacTahoe-gtk-theme/release/MacTahoe-$v.tar.xz" -C "$DATA/themes"
    done
    mkdir -p "$DATA/orchard/wallpapers"
    cp -f "$CACHE/MacTahoe-gtk-theme/wallpaper/"MacTahoe-{day,night}.jpeg "$DATA/orchard/wallpapers/"
    say "GTK: MacTahoe-Light / MacTahoe-Dark in $DATA/themes"
}

# Same layout as the upstream install.sh (MacTahoe + MacTahoe-dark), done with plain copies.
install_icons() {
    local src="$CACHE/MacTahoe-icon-theme" d="$DATA/icons" t
    clone https://github.com/vinceliuice/MacTahoe-icon-theme "$src"
    mkdir -p "$d"
    t="$d/MacTahoe"; rm -rf "$t"; mkdir -p "$t/status"
    cp -r "$src"/{COPYING,AUTHORS} "$src/src/index.theme" "$t/"
    cp -r "$src"/src/{actions,animations,apps,categories,devices,emotes,emblems,mimes,places,preferences} "$t/"
    cp -r "$src"/src/status/{16,22,24,32,symbolic} "$t/status/"
    rm -f "$t"/places/scalable/user-trash{,-full}-dark.svg
    cp -r "$src"/links/{actions,apps,categories,devices,emotes,emblems,mimes,places,status,preferences} "$t/"

    t="$d/MacTahoe-dark"; rm -rf "$t"; mkdir -p "$t"/{apps,categories,emblems,devices,mimes,places,status}
    cp -r "$src"/{COPYING,AUTHORS} "$src/src/index.theme" "$t/"
    sed -i 's/^Name=MacTahoe$/Name=MacTahoe-dark/; s/^Inherits=.*/Inherits=MacTahoe,hicolor/' "$t/index.theme"
    cp -r "$src/src/actions" "$t/"
    cp -r "$src"/src/apps/{16,22,32,symbolic} "$t/apps/"
    cp -r "$src"/src/categories/{22,symbolic} "$t/categories/"
    cp -r "$src/src/emblems/symbolic" "$t/emblems/"
    cp -r "$src/src/mimes/symbolic" "$t/mimes/"
    cp -r "$src"/src/devices/{16,22,24,32,symbolic} "$t/devices/"
    cp -r "$src"/src/places/{16,22,24,scalable,symbolic} "$t/places/"
    cp -r "$src/src/status/symbolic" "$t/status/"
    mv -f "$t/places/scalable/user-trash-dark.svg" "$t/places/scalable/user-trash.svg"
    mv -f "$t/places/scalable/user-trash-full-dark.svg" "$t/places/scalable/user-trash-full.svg"
    find "$t"/{actions,devices,places}/{16,22,24} "$t"/apps/{16,22,32} "$t/categories/22" "$t"/{actions,devices}/32 \
         "$t"/{actions,apps,categories,emblems,devices,mimes,places,status}/symbolic \
         -name '*.svg' -type f -exec sed -i 's/#363636/#dedede/g' {} + 2>/dev/null || true
    cp -r "$src"/links/actions/{16,22,24,32,symbolic} "$t/actions/"
    cp -r "$src"/links/devices/{16,22,24,32,symbolic} "$t/devices/"
    cp -r "$src"/links/places/{16,22,24,scalable,symbolic} "$t/places/"
    cp -r "$src"/links/apps/{16,22,32,symbolic} "$t/apps/"
    cp -r "$src"/links/categories/{22,symbolic} "$t/categories/"
    cp -r "$src/links/mimes/symbolic" "$t/mimes/"
    cp -r "$src/links/status/symbolic" "$t/status/"
    (cd "$t" && ln -sfn ../MacTahoe/animations animations && ln -sfn ../MacTahoe/emotes emotes && ln -sfn ../MacTahoe/preferences preferences)
    gtk-update-icon-cache -qf "$d/MacTahoe" 2>/dev/null || true
    gtk-update-icon-cache -qf "$d/MacTahoe-dark" 2>/dev/null || true
    say "icons: MacTahoe / MacTahoe-dark in $d"
}

install_cursor() {
    mkdir -p "$CACHE/cursor" "$DATA/icons"
    local f="$CACHE/cursor/macOS.tar.xz"
    [[ -f "$f" ]] || curl -fsSL -o "$f" https://github.com/ful1e5/apple_cursor/releases/download/v2.0.1/macOS.tar.xz
    rm -rf "$DATA/icons/macOS"
    tar -xJf "$f" -C "$DATA/icons"
    say "cursor: macOS in $DATA/icons"
}

install_fonts() {
    local out="$DATA/fonts/orchard-sf" f x
    if [[ -n "${ORCHARD_NO_SF:-}" ]]; then say "fonts: skipped (ORCHARD_NO_SF)"; return; fi
    if fc-list : family | grep -qx 'SF Pro Text' && fc-list : family | grep -qx 'SF Mono'; then
        say "fonts: SF Pro + SF Mono already installed"; return
    fi
    mkdir -p "$CACHE/fonts" "$out"
    for f in SF-Pro SF-Mono SF-Compact; do
        [[ -f "$CACHE/fonts/$f.dmg" ]] || curl -fsSL -o "$CACHE/fonts/$f.dmg" "https://devimages-cdn.apple.com/design/resources/download/$f.dmg"
        x="$CACHE/fonts/x-$f"; rm -rf "$x"; mkdir -p "$x"
        7z x -y -o"$x/dmg" "$CACHE/fonts/$f.dmg" >/dev/null
        7z x -y -o"$x/pkg" "$(find "$x/dmg" -name '*.pkg' | head -1)" >/dev/null
        mkdir -p "$x/payload"
        7z x -so "$(find "$x/pkg" -name 'Payload*' | head -1)" 2>/dev/null | bsdtar -xf - -C "$x/payload"
        find "$x/payload" \( -name '*.otf' -o -name '*.ttf' \) -exec cp -f {} "$out/" \;
    done
    fc-cache -f "$out" >/dev/null
    say "fonts: SF Pro / SF Mono / SF Compact in $out"
}

# ---- configs ---------------------------------------------------------------------------------
link() { mkdir -p "$(dirname "$2")"; ln -sfn "$1" "$2"; }

install_links() {
    mkdir -p "$BIN" "$CONF/orchard" "$CONF/systemd/user" "$DATA/rice"
    for b in rice orchard orchard-qs; do link "$REPO/bin/$b" "$BIN/$b"; done
    for u in "$REPO"/systemd/*; do link "$u" "$CONF/systemd/user/$(basename "$u")"; done
    link "$REPO/hypr/hook.lua" "$DATA/rice/hook.lua"
    cat > "$DATA/rice/orchard.rice" <<EOF
label=macOS Tahoe (orchard)
hypr=$REPO/hypr/orchard.lua
target=orchard-session.target
look=$REPO/bin/orchard look-apply
enter=$REPO/bin/orchard windows float
leave=$REPO/bin/orchard windows restore
EOF
    [[ -f "$CONF/orchard/host.lua" ]] || { cp "$REPO/hypr/host.example.lua" "$CONF/orchard/host.lua"; say "wrote $CONF/orchard/host.lua: set your monitors there"; }
    [[ -f "$CONF/rice/rice.conf" ]] || { mkdir -p "$CONF/rice"; cp "$REPO/rices/rice.conf.example" "$CONF/rice/rice.conf"; say "wrote $CONF/rice/rice.conf: name your current desktop there"; }
    systemctl --user daemon-reload 2>/dev/null || true
    say "linked bin/, systemd units and the Hyprland hook"
    "$REPO/bin/rice" hook check || warn "add the rice hook to your hyprland.lua: rice hook install"
}

case "$MODE" in
    --check) check ;;
    --links) install_links ;;
    --assets) install_quickshell; install_gtk; install_icons; install_cursor; install_fonts ;;
    all|--all)
        check
        install_quickshell
        install_gtk
        install_icons
        install_cursor
        install_fonts
        install_links
        say "done. Switch with: rice switch orchard   (and back: rice switch <your desktop>)"
        ;;
    *) sed -n '2,8p' "$0"; exit 1 ;;
esac
