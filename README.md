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

**Spotlight** (⌘Space): apps, files, calculator, System Settings panes, actions (lock, sleep,
screenshot, …), clipboard history, emoji and web search, with the mode buttons on the right.

**Control Centre** (Wi-Fi, Bluetooth, Low Power, Now Playing, Focus, display brightness,
sound output) and **Notification Centre** with grouped notifications, banners and a calendar.

**Mission Control** (⌘↑, F3, four-finger swipe up) with live window previews and the Spaces bar:
click to switch, + to add, drag a window onto a Space to move it. **App Exposé** (⌘↓).

**Apps** (F4, ⇧⌘A, pinch): the Tahoe app grid with search, category pills and pages.

**App Switcher** (⌘Tab), **Force Quit** (⌥⌘⎋), the alert sheets for Restart / Shut
Down / Log Out with their 60-second countdown, the **screenshot toolbar** (⇧⌘5) and the floating
thumbnail after ⇧⌘3 / ⇧⌘4.

**System Settings** as a real window with the Tahoe sidebar: Wi-Fi, Bluetooth, Network, Battery,
General, Appearance (Light / Dark / Auto, theme colour), Control Centre, Desktop & Dock, Displays,
Wallpaper, Notifications, Sound, Focus, Lock Screen, Keyboard and Trackpad. Changes apply live.
**About This Mac** shows your hardware the way a Mac does.

**Windows behave like a Mac's:** new windows float and open centred, ⌘-drag moves them, ⌥⌘ arrows
tile them, ⌘H hides an app, ⌘M minimises to the Dock, ⌘Q quits the whole app. Traffic lights come
from GTK's client-side decorations.

**Lock screen** in the Tahoe style (hyprlock) with idle dimming, lock and display sleep (hypridle).

**The look:** MacTahoe GTK and icon themes (light and dark), the macOS cursor, SF Pro / SF Mono, the
Tahoe day and night wallpapers, a Terminal.app colour scheme for kitty. Light / Dark / Auto switches
all of it at once.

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
rice switch --previous  # back to your own desktop (also ⌃⌥⌘R, or Apple menu → Switch to …)
rice toggle             # flip between the two
rice                    # which one is active
rice list
```

Switching keeps your windows open. Tiled windows float on the way in and tile again on the way out.

### Keys

⌘ is the Super key, ⌥ Alt, ⌃ Ctrl. ⌘ only drives the desktop: Ctrl and Alt are never remapped,
so apps keep their normal Linux shortcuts (Ctrl+C copies, Ctrl+Shift+C in terminals, Alt+← goes back).

| Keys | Does |
| --- | --- |
| ⌘Space | Spotlight (⌃1…4 switch its modes) |
| ⌃⌘Space | Emoji & Symbols |
| ⌘T | new terminal window |
| ⌘Tab / ⌘⇧Tab · ⌘` | App Switcher · next window |
| ⌘Q · ⌘W · ⌘H · ⌥⌘H · ⌘M | quit app · close window · hide · hide others · minimise |
| ⌘F or ⌃⌘F | full screen |
| ⌥⌘← ⌥⌘→ ⌥⌘↑ ⌥⌘↓ · ⌥⌘F · ⌥⌘C · ⌥⌘R | tile left / right / top / bottom · fill · centre · restore |
| ⌘↑ or F3 · ⌘↓ | Mission Control · App Exposé |
| F4 or ⇧⌘A | Apps |
| ⌘← ⌘→ · ⌘1…9 · ⌥⌘1…9 | previous / next Space · Space n · move the window to Space n |
| ⇧⌘3 · ⇧⌘4 · ⇧⌘5 | screenshot screen · area · toolbar (add ⌃ to copy instead) |
| ⌥⌘⎋ | Force Quit |
| ⌘L or ⌃⌘Q · ⇧⌘Q | lock · log out |
| ⌃⌥⌘R | back to your own desktop |

Trackpad: three fingers sideways switch Spaces, four up opens Mission Control, four down App
Exposé, pinch opens Apps.

## Configuration

| File | What |
| --- | --- |
| `~/.config/rice/rice.conf` | your own desktop: name, systemd target, units orchard stands in for |
| `~/.config/orchard/host.lua` | per-machine Hyprland bits: monitors, keyboard, devices, extra binds (`host.example.lua`) |
| `~/.config/orchard/settings.json` | everything System Settings changes (appearance, accent, Dock, menu bar, clock, …) |
| `~/.config/orchard/runtime.lua` | written by System Settings → Trackpad; your host.lua wins over it |

The Dock's pinned apps, the Finder and Terminal apps (first installed of nautilus / thunar /
dolphin, and kitty / ghostty / alacritty / foot) and the screenshot folder are in `settings.json`.

## How it works

- **`rice`** (`bin/rice`) is a generic switcher for Hyprland Lua configs. Your `hyprland.lua` gets
  one guarded line at the top that runs `~/.local/share/rice/hook.lua`. If
  `~/.local/state/rice/active` names a rice whose descriptor (`~/.local/share/rice/<name>.rice`)
  loads, Hyprland uses that rice's config and your file stops there; if anything fails it falls
  through to your config, so a broken rice can't leave you without a desktop.
- Switching snapshots your GTK settings, gsettings and cursor, masks the units in `replace_units`
  for the current boot only (`systemctl --user mask --runtime`), reloads Hyprland and starts the
  rice's systemd target. Your desktop's other services (clipboard, polkit agent, VPN, …) keep
  running. Switching back restores the snapshot and unmasks.
- **The shell** (`shell/`) is one Quickshell config: layer-shell surfaces for the bar, Dock, popovers
  and overlays, normal windows for System Settings and About This Mac. It reads window state from
  Hyprland's event socket and talks back with Lua dispatchers.
- **`hypr/orchard.lua`** is the Hyprland config for orchard mode; `bin/orchard` holds the helpers it
  and the shell call (window placement, screenshots, lock, appearance, power).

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
