# orchard

[![CI](https://github.com/Tjabooo/orchard/actions/workflows/ci.yml/badge.svg)](https://github.com/Tjabooo/orchard/actions/workflows/ci.yml) [![Release](https://img.shields.io/github/v/release/Tjabooo/orchard?include_prereleases&sort=semver)](https://github.com/Tjabooo/orchard/releases) [![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

A macOS Tahoe desktop for Hyprland, down to the menus, that you can switch on and off without touching your own setup.

![orchard on Hyprland](docs/screenshot.png)

orchard is a full desktop layer: a Quickshell shell (menu bar, Dock, Spotlight, Control Centre,
Notification Centre, Mission Control, Apps, System Settings), a Hyprland config that behaves like
macOS (window placement, Spaces, gestures), and the Tahoe look for GTK apps, icons,
cursor, fonts and the lock screen. Your own Hyprland config stays where it is. A small switcher,
`rice`, swaps between the two in a second and puts everything back exactly as it was.

## Features

**Menu bar**
- Apple menu (About This Mac, System Settings, App Store, Recent Items, Force Quit, Sleep,
  Restart, Shut Down, Lock Screen, Log Out) with the real layout and shortcuts.
- Per-app menus with the bold app name: File, Edit, View, Window and Help for Finder, Terminal,
  browsers, code editors and a generic set for everything else. Menu items send the app the
  matching shortcut, so they actually work. Help has a working menu search.
- Status items: Now Playing, input source, sound, Bluetooth, battery, Wi-Fi, Spotlight,
  Control Centre and the clock, each with its own Tahoe menu. System tray icons sit on the left.
- The bar's text turns dark or light from the brightness of the wallpaper behind it.

**Dock** with pinned and running apps, minimised windows, Downloads stack and Bin, running
indicators, magnification, auto-hide, right-click menus (Options, Show in Finder, Keep in Dock, Quit).

**Spotlight** (Super+S): apps, files, calculator, System Settings panes, actions (lock, sleep,
screenshot, …), clipboard history, emoji and web search, with the mode buttons on the right.

**Control Centre** (Wi-Fi, Bluetooth, Low Power, Now Playing, Focus, display brightness,
sound output) and **Notification Centre** with grouped notifications, banners and a calendar.

**Mission Control** (Super+Tab, F3, four-finger swipe up) with live window previews and the Spaces bar:
click to switch, + to add, drag a window onto a Space to move it. **App Exposé** (four fingers down).

**Apps** (F4, pinch): the Tahoe app grid with search, category pills and pages.

**App Switcher** (Alt+Tab), **Force Quit** (Ctrl+Shift+Esc), the alert sheets for Restart / Shut
Down / Log Out with their 60-second countdown, the **screenshot toolbar** (Super+Shift+S) and the floating
thumbnail after a screenshot.

**System Settings** as a real window with the Tahoe sidebar: Wi-Fi, Bluetooth, Network, Battery,
General, Appearance (Light / Dark / Auto, theme colour), Control Centre, Desktop & Dock, Displays,
Wallpaper, Notifications, Sound, Focus, Lock Screen, Keyboard and Trackpad. Changes apply live.
**About This Mac** shows your hardware the way a Mac does.

**Windows behave like a Mac's:** new windows float and open centred, Super-drag moves them, Super+arrows
snap them, Super+↓ minimises to the Dock. Traffic lights come
from GTK's client-side decorations.

**Lock screen** in the Tahoe style (hyprlock) with idle dimming, lock and display sleep (hypridle).

**The look:** MacTahoe GTK and icon themes (light and dark), the macOS cursor, SF Pro / SF Mono, the
Tahoe day and night wallpapers, a Terminal.app colour scheme for kitty. Light / Dark / Auto switches
all of it at once.

**Apps with their own theme follow along:** Vivaldi, Discord (Vencord) and Spotify (Spicetify) get a
Tahoe look while orchard runs (graphite or silver greys, system blue, SF Pro, rounded corners) and
their own theme back when you switch away. See [App looks](#app-looks).

## Install

Needs Hyprland 0.55 or newer with a Lua config (`hyprland.lua`; tested on 0.57), on Arch Linux or
anything that has the same commands.

```sh
git clone https://github.com/Tjabooo/orchard ~/orchard
cd ~/orchard
./install.sh --check     # lists missing commands and the pacman line to install them
./install.sh             # themes, icons, cursor, fonts, wallpapers, Quickshell; links everything
```

Everything goes into your home directory; no root needed. If the `quickshell` package is not
installed, the installer unpacks the Arch package into `~/.local/opt/quickshell`.

Then describe your own desktop once, so orchard knows what to replace while it runs:

```sh
$EDITOR ~/.config/rice/rice.conf      # your desktop's name, its systemd target, its bar / notification units
$EDITOR ~/.config/orchard/host.lua    # monitors, keyboard layouts, extra keybinds for this machine
rice hook install                     # adds one guarded line to ~/.config/hypr/hyprland.lua
```

`rice hook install` keeps a backup next to your config (`hyprland.lua.pre-rice`).

Fonts: the installer downloads Apple's SF fonts from developer.apple.com. Apple's licence allows
them on Apple platforms only; skip them with `ORCHARD_NO_SF=1 ./install.sh` and orchard falls back
to your default sans-serif.

## Usage

```sh
rice switch orchard     # go to macOS
rice switch --previous  # back to your own desktop (also Ctrl+Alt+Super+R, or Apple menu → Switch to …)
rice toggle             # flip between the two
rice                    # which one is active
rice list
```

Switching keeps your windows open. Tiled windows float on the way in and tile again on the way out.

### Keys

The usual Windows / Linux keys, not macOS's ⌘. Ctrl and Alt are never remapped, so apps keep their
normal shortcuts (Ctrl+C copies, Ctrl+Shift+C in terminals, Alt+← goes back).

| Keys | Does |
| --- | --- |
| Alt+Tab / Alt+Shift+Tab | App Switcher |
| Alt+F4 | close window |
| Super+S | Spotlight (Ctrl+1…4 switch its modes) |
| Super+. | Emoji & Symbols |
| Super+E · Ctrl+Alt+T | Finder · terminal |
| Super+← · Super+→ · Super+↑ · Super+↓ | snap left / right · fill · minimise |
| Super+Tab or F3 | Mission Control |
| F4 | Apps |
| Print · Super+Print · Super+Shift+S | screenshot area · screen · toolbar (Ctrl+Print copies an area) |
| Super+Space | next keyboard layout |
| Ctrl+Shift+Esc | Force Quit |
| Super+L · Ctrl+Alt+Del | lock · log out |
| Ctrl+Alt+Super+R | back to your own desktop |

One Space per screen, windows overlap freely (`orchard gather` pulls stray windows onto it when
orchard starts). Trackpad: four fingers up opens Mission Control, four down App Exposé, pinch
opens Apps.

## Configuration

| File | What |
| --- | --- |
| `~/.config/rice/rice.conf` | your own desktop: name, systemd target, units orchard stands in for |
| `~/.config/orchard/host.lua` | per-machine Hyprland bits: monitors, keyboard, devices, extra binds (`host.example.lua`) |
| `~/.config/orchard/settings.json` | everything System Settings changes (appearance, accent, Dock, menu bar, clock, …) |
| `~/.config/orchard/runtime.lua` | written by System Settings → Trackpad; your host.lua wins over it |

The Dock's pinned apps, the Finder and Terminal apps (first installed of nautilus / thunar /
dolphin, and kitty / ghostty / alacritty / foot) and the screenshot folder are in `settings.json`.

## App looks

`orchard apps-look orchard|restore|status` themes the apps that bring their own colours. `rice`
runs it for you: on entering orchard (and on every Light / Dark switch) and on leaving.

| App | How | When you see it |
| --- | --- | --- |
| Vivaldi | [pattern](https://github.com/Tjabooo/pattern) theme `tahoe-dark` / `tahoe-light` (`looks/pattern`), SF Pro, 8 px radius | CSS part in new windows at once; the full theme on the next start through `pattern-vivaldi launch` |
| Discord (Vencord / Vesktop / Equicord) | pattern renders `looks/discord/tahoe.theme.css` in place of your Discord template (as `<template>@tahoe-*`) | at once (Vencord reloads themes live); stays dark in Light mode |
| Spotify | Spicetify theme `Orchard` (`looks/spicetify`), scheme `dark` / `light`, applied with `spicetify -n` | next Spotify start (it is never restarted for you) |
| terminal colours, prompt, MangoHud, … | whatever else your pattern config renders | at once |

Before the first switch it saves the current pattern theme and Spicetify theme / scheme, and copies the
files it may touch (Vivaldi `Preferences`, the Discord theme, `config-xpui.ini`) to
`~/.local/state/orchard/app-looks/backup-*` (five kept). `restore` puts back the saved pattern theme
(unless you picked another one by hand while in orchard) and Spicetify settings. pattern's wallpaper,
Hyprland colours, kitty reload and background jobs (cursor) are skipped: orchard owns those.

Needs pattern with `set --skip`; without it only Spotify changes. Apps that aren't installed are
skipped. Log: `~/.local/state/orchard/app-looks/log`.

## How it works

- **`rice`** (`bin/rice`) is a generic switcher for Hyprland Lua configs. Your `hyprland.lua` gets
  one guarded line at the top that runs `~/.local/share/rice/hook.lua`. If
  `~/.local/state/rice/active` names a rice whose descriptor (`~/.local/share/rice/<name>.rice`)
  loads, Hyprland uses that rice's config and your file stops there; if anything fails it falls
  through to your config, so a broken rice can't leave you without a desktop.
- Switching snapshots your GTK settings, gsettings and cursor, masks the units in `replace_units`
  for the current boot only (a `/dev/null` link in `$XDG_RUNTIME_DIR/systemd/user.control`, which
  also beats units in `~/.config/systemd/user`), reloads Hyprland and starts the
  rice's systemd target. Your desktop's other services (clipboard, polkit agent, VPN, …) keep
  running. Switching back restores the snapshot, unmasks, and runs `default_enter` from
  `rice.conf` (for what your config only starts at login, since a reload never fires `hyprland.start`).
- **The shell** (`shell/`) is one Quickshell config: layer-shell surfaces for the bar, Dock, popovers
  and overlays, normal windows for System Settings and About This Mac. It reads window state from
  Hyprland's event socket and talks back with Lua dispatchers.
- **`hypr/orchard.lua`** is the Hyprland config for orchard mode; `bin/orchard` holds the helpers it
  and the shell call (window placement, screenshots, lock, appearance, power).

## Liquid Glass refraction (optional)

The glass works out of the box: Hyprland blurs what is behind each panel and a static shader
draws the rim, lens band and sheen. For real refraction (the background bending at the edges,
coloured fringes) orchard can use the [hyprglass](https://github.com/hyprnux/hyprglass) plugin:
System Settings → Appearance → Liquid Glass refraction, or

```sh
orchard glass on       # builds the hyprglass release pinned for your Hyprland on first use
orchard glass stats    # GPU time per stage
orchard glass off
```

It covers the menus, popovers, notifications, Spotlight, the Dock, System Settings and About This
Mac, and only while orchard is the active rice. Measured on an RX 9070 XT at 1440p 240 Hz with a
window redrawing under the Dock: about 36 µs of GPU time per frame, no change in GPU load, power
or compositor CPU beyond run-to-run noise.

## Limitations

- No server-side title bars: apps that draw their own decorations (GTK/libadwaita, Electron with
  custom frames) get traffic lights; Qt and terminal windows don't. The official `hyprbars`
  plugin can add them.
- Menus for apps orchard doesn't know are generic (shortcut-driven), since Linux apps don't
  export their menus over Wayland.
- Low Power Mode needs `power-profiles-daemon`.

## License

MIT for everything in this repository. The themes, icons, cursor, wallpapers (GPL-3.0, by their
authors) and Apple's fonts are downloaded at install time and are not part of the repo.
