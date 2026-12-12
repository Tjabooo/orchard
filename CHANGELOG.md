# Changelog

All notable changes to this project are listed here ([Keep a Changelog](https://keepachangelog.com), [SemVer](https://semver.org)).

## [Unreleased]

- One Space per screen: `orchard gather` (runs at start) pulls windows from a screen's other
  workspaces onto the one it shows; Super+1…9 / Ctrl+Super+arrows / sideways swipes are gone, so
  switching apps never hops workspaces. Restored windows go back to their own Space and screen.

### Added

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

## [0.1.0] - 2026-12-12

- First release.
