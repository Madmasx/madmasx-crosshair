<div align="center">

![Crosshair Dot for Omarchy](preview.png)

# Crosshair Dot (`madmasx.crosshair`)

**Click-through Wayland red-dot & reflex crosshair overlay for Warzone and FPS games on Omarchy / Hyprland.**

[![Omarchy 4.5+](https://img.shields.io/badge/Omarchy-4.5%2B%20%2F%20Qt%206.12-ff2233?style=flat-square)](https://omarchy.org)
[![Wayland Layer-Shell](https://img.shields.io/badge/Wayland-Click--Through%20Overlay-00e5ff?style=flat-square)](#)
[![License: MIT](https://img.shields.io/badge/License-MIT-00ff66?style=flat-square)](LICENSE)

</div>

---

## Features

- **100% Click-Through Wayland Overlay** (`WlrLayer.Overlay` + empty `Region` input mask) — never steals focus, clicks, or mouse input in-game.
- **0% Idle CPU/GPU** — rendered with a static QtQuick `Canvas` that only repaints when you tweak a setting.
- **7 Reticle Styles**: `Dot`, `Dot + Cross`, `Holo Ring`, `Cross`, `T-Cross` (head-level visibility), `Chevron (^)` (ACOG style), and `Sniper` (with drop & windage mil-dots).
- **4 One-Click Presets**: *Warzone*, *SMG Holo*, *Sniper*, and *T-Head*.
- **Live Tuning**: size (`2–16 px`), line thickness (`1–5 px`), center gap (`0–16 px`), opacity (`20–100%`), black contrast outline, soft glow, 6 vivid color presets, and pixel-exact `X / Y` center offset.
- **Multi-Monitor & Auto-Game Detection**: pin the overlay to a specific monitor or follow the focused display; optional auto-enable for fullscreen apps, Warzone, Call of Duty, Steam (`steam_app_*`), Gamescope, Wine, plus a **"+ Add active window"** button for custom borderless games.
- **Horizontal & Vertical Bar Ready**: fully compatible with Omarchy 4.5 / 4.6+ (Qt 6.12).

---

## Dependencies

- **Omarchy 4.5 / 4.6+** (`omarchy-shell` / Quickshell, Qt 6.12)
- **Hyprland** (`hyprctl` — used only when Auto-Game Detection or "+ Add active window" is enabled)
- **Nerd Font** (bundled in Omarchy) for the bar reticle glyph (`󰓾`)

No external daemons, root privileges, or extra packages required.

---

## Installation

### Via Omarchy CLI

```bash
omarchy plugin install https://github.com/Madmasx/madmasx-crosshair
omarchy bar put madmasx.crosshair --section right
```

### Manual

```bash
git clone https://github.com/Madmasx/madmasx-crosshair ~/.config/omarchy/plugins/madmasx.crosshair
omarchy-shell shell rescanPlugins
omarchy bar put madmasx.crosshair --section right
```

---

## Removal

```bash
omarchy bar remove madmasx.crosshair
rm -rf ~/.config/omarchy/plugins/madmasx.crosshair ~/.local/state/omarchy/plugins/madmasx.crosshair
omarchy-shell shell rescanPlugins
```

If you added global hotkeys in `~/.config/hypr/bindings.lua`, remove those lines and run `hyprctl reload`.

---

## Usage

- **Left-click** the bar icon (`󰓾`): open the live configuration panel (*Reticle* and *Game* tabs).
- **Right-click / Middle-click** the bar icon: instant ON / OFF toggle.

### Global Hotkeys (Hyprland)

Add to `~/.config/hypr/bindings.lua` to toggle or cycle presets mid-match:

```lua
o.bind("SUPER + SHIFT + X", "Crosshair ON/OFF", "omarchy-shell madmasx.crosshair toggle")
o.bind("SUPER + ALT + X", "Crosshair next preset", "omarchy-shell madmasx.crosshair nextPreset")
```

### IPC Commands

```bash
omarchy-shell madmasx.crosshair toggle      # Toggle overlay ON/OFF
omarchy-shell madmasx.crosshair on          # Force ON
omarchy-shell madmasx.crosshair off         # Force OFF
omarchy-shell madmasx.crosshair auto        # Toggle auto-game detection
omarchy-shell madmasx.crosshair nextPreset  # Cycle through the 4 quick presets
```

---

## Persistent State

Settings are stored outside the plugin directory so updates never overwrite your configuration:

```text
~/.local/state/omarchy/plugins/madmasx.crosshair/config.json
```

---

## License

MIT — see [LICENSE](LICENSE).
