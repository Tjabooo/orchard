# Changelog

All notable changes to this project are listed here ([Keep a Changelog](https://keepachangelog.com), [SemVer](https://semver.org)).

## [Unreleased]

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
