# Changelog

All notable changes to this project are listed here ([Keep a Changelog](https://keepachangelog.com), [SemVer](https://semver.org)).

## [Unreleased]

- Fixed: "Switch to …" in the Apple menu stopped half-way (your own desktop came up without its
  bar and `rice` still said orchard). The shell ran `rice` itself, and stopping
  orchard-session.target killed it along with the shell; it runs from Hyprland now.
- Fixed: the wallpaper stayed on the old day/night picture after a second Light/Dark change.
- `rice switch` takes a lock, so two switches at once (menu plus shortcut) wait for each other.
- Terminal is glass: kitty at 78 % with a compositor blur (`background_blur`: kitty 0.51 and GTK
  4.24 speak ext-background-effect, and an app that asks for no region gets no blur from
  Hyprland 0.57) and a matching translucent title bar (hyprbars `bar_blur`). Reduce Transparency
  keeps it solid. hyprglass stays off windows with a hyprbars bar (it drew a dark band under it).
- Optional real refraction via the hyprglass plugin (`orchard glass on|off|stats`, or System
  Settings → Appearance → Liquid Glass refraction): built pinned to your Hyprland on first use,
  glass on the shell's layers and on orchard's own windows; the shell's rim steps back while it
  runs. System Settings and About This Mac are glass windows now, with Tahoe's floating sidebar.
- Liquid Glass: menus, popovers, notifications and the Dock get a specular rim (lit from the top
  left and the opposite corner), a lens band along the edge and a faint sheen, from one static
  shader (`widgets/Glass.qml`, no texture reads, nothing animates). Clearer tints and blur
  vibrancy 0.40. Reduce Transparency keeps the plain hairline.
- One Space per screen: `orchard gather` (runs at start) pulls windows from a screen's other
  workspaces onto the one it shows; Super+1…9 / Ctrl+Super+arrows / sideways swipes are gone, so
  switching apps never hops workspaces. Restored windows go back to their own Space and screen.
- `rice.conf` `default_enter`: a command run after switching back to your own desktop. Things your
  `hyprland.lua` starts only in `hyprland.start` (a plain `swaybg` wallpaper) never came back,
  because a reload doesn't fire it and a login into orchard never ran it.

### Added

- Discord banners and sounds stay quiet while the screen is shared (portal capture by anything
  but an always-on recorder like OBS); they still land in Notification Center. Toggle in Settings → Focus.

- App looks: `orchard apps-look orchard|restore|status`. Vivaldi and Discord (through pattern's new
  `tahoe-dark` / `tahoe-light` themes) and Spotify (Spicetify theme `Orchard`) look like macOS while
  orchard runs, follow Light / Dark, and get their own theme back when you leave. State is saved and
  the touched files backed up under `~/.local/state/orchard/app-looks/`.
- `orchard leave`: the rice `leave` hook (restores windows and app looks). Older installs are
  migrated on the next `look-apply`.

### Changed

- Keys follow Windows / Linux instead of macOS: Alt+Tab, Alt+F4, Super+S Spotlight, Super+arrows
  snap, Super+Tab Mission Control, Ctrl+Super+arrows Spaces, Super+L lock, Ctrl+Shift+Esc Force
  Quit, Print / Super+Shift+S screenshots, Super+Space keyboard layout. Ctrl and Alt are no longer
  remapped, so apps keep their own shortcuts; menu labels show the key the app really gets.

### Fixed

- Units in `replace_units` that live in `~/.config/systemd/user` (like a custom waybar.service)
  came back as soon as the desktop's session target started: `mask --runtime` loses to that
  directory. Masks now go in `$XDG_RUNTIME_DIR/systemd/user.control`.
- orchard-snap window edges: the grab band is now 5 px outside to 4 px inside the frame (a bit more
  at the corners) and reaches into the top of the title bar without hyprbars taking the press.
  Clicks always reach the window you see: windows hidden behind a fullscreen app, popups, the menu
  bar and the Dock no longer catch them. Letting go of a title-bar drag anywhere on the menu bar
  fills the screen. Only real fullscreen sends the other windows behind when you pick it.
- orchard-snap can be reloaded: it was built with unique symbols, so glibc never unloaded it and
  `hyprctl plugin unload` + `load` of the same file quietly brought the old build back.

## [0.1.0] - 2026-12-12

- First release.
