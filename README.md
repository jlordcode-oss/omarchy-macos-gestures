# macOS Gestures for Omarchy

Native **macOS-style Trackpad Gestures** (Spaces swipe, Mission Control, Launchpad, and Show Desktop) for **Omarchy Linux** (Hyprland 0.57+ & Quickshell Quattro).

![Preview](preview.png)

---

## 📋 Overview

**macOS Gestures** (`v1.2.0`) brings Apple's essential trackpad gestures to Omarchy with zero background daemons:

1. **Spaces Swipe (1:1 Horizontal Tracking)**: Hyprland's native `CWorkspaceSwipeGesture` delivers continuous, inertial transitions between workspaces that follow your fingers directly.
2. **Mission Control (`Overlay.qml`)**: Native fullscreen Quickshell Quattro overlay (`OverlayWindow`) with Spaces strip, live filtering, desktop icons, keyboard navigation (`←/→/↑/↓/Tab/Enter/Esc`), click-outside dismissal, and swipe-down close.
3. **Launchpad (4-Finger Pinch In)**: Triggers Omarchy's native App Grid via the zero-latency global shortcut `hl.dsp.global("omarchy:ipc.omarchy.dock.apps")` (with optional `invert-pinch` toggle for reversed trackpads).
4. **Show Desktop (4-Finger Pinch Out)**: Toggles a clean per-monitor named desktop workspace (`name:desktop-<monitor>`) without altering window tiling/floating layouts or touching numbered slots `1..10`, returning to your exact previous workspace on repeat.
5. **Two Workflow Modes**:
   - **Standard Mode (`standard`)**: 3-finger navigation (Spaces + Mission Control), 4-finger pinch (Launchpad + Show Desktop).
   - **3-Finger Drag Mode (`drag3fg`)**: 3 fingers drag windows natively (`drag_3fg = 1`), while Spaces and Mission Control automatically move to 4 fingers—matching macOS behavior.
6. **Per-Gesture Toggles**: Every gesture can be turned on, off, or toggled independently without affecting the rest.

---

## 🖐️ Gesture Matrix

| Gesture | Mode `standard` | Mode `drag3fg` | Implementation |
| :--- | :--- | :--- | :--- |
| **Spaces (1:1 Horizontal)** | 3-finger left / right | 4-finger left / right | `hl.gesture({ direction = "horizontal", action = "workspace" })` |
| **Mission Control (Open / Toggle)** | 3-finger swipe up | 4-finger swipe up | `Overlay.qml` via `omarchy-shell -q ... missionControl` |
| **Mission Control (Close)** | 3-finger swipe down | 4-finger swipe down | `omarchy-shell -q ... closeMissionControl` (no-op when closed) |
| **Launchpad (App Grid)** | 4-finger pinch in | 4-finger pinch in | `hl.dsp.global("omarchy:ipc.omarchy.dock.apps")` |
| **Show Desktop (Toggle)** | 4-finger pinch out | 4-finger pinch out | Per-monitor `name:desktop-<monitor>` workspace toggle |
| **Window Drag** | — | 3-finger drag | `touchpad.drag_3fg = 1` |
| **Natural Scroll / Right Click** | 2-finger scroll / click | 2-finger scroll / click | `natural_scroll = true`, `clickfinger_behavior = true` |

---

## 📦 Installation

### From Omarchy Marketplace / Plugin Manager

```bash
omarchy plugin add https://github.com/jlordcode-oss/omarchy-macos-gestures
```

### Manual Installation

```bash
git clone https://github.com/jlordcode-oss/omarchy-macos-gestures.git
cd omarchy-macos-gestures
./scripts/install.sh
```

`scripts/install.sh` validates the plugin, copies the runtime files (`manifest.json`, `Service.qml`, `Overlay.qml`, `scripts/`, `bin/`), restarts the Omarchy shell via `omarchy-restart-shell` (ensuring fresh Qt 6 QML loading), generates `~/.config/hypr/macos_gestures.lua`, and reloads Hyprland.

---

## 🗑️ Removal

```bash
omarchy plugin remove io.github.devmercenario.macos-gestures
```

Or run the uninstaller script:

```bash
./scripts/uninstall.sh
```

---

## 🛠️ CLI Usage

The CLI helper `omarchy-macos-gestures` manages profiles, global state, and individual gestures:

```bash
# Check current status and active gestures
omarchy-macos-gestures status

# Output status in JSON format
omarchy-macos-gestures status --json

# Switch profile mode
omarchy-macos-gestures mode standard
omarchy-macos-gestures mode drag3fg

# Enable, disable, or toggle an individual gesture
# Valid names: workspace-swipe, launchpad, show-desktop, mission-control, invert-pinch
omarchy-macos-gestures gesture launchpad on
omarchy-macos-gestures gesture show-desktop off
omarchy-macos-gestures gesture mission-control toggle
omarchy-macos-gestures gesture invert-pinch on

# Toggle or set natural scrolling
omarchy-macos-gestures natural-scroll toggle
omarchy-macos-gestures natural-scroll on
omarchy-macos-gestures natural-scroll off

# Enable or disable all gestures
omarchy-macos-gestures disable
omarchy-macos-gestures enable

# Force re-sync with Hyprland
omarchy-macos-gestures sync
```

---

## 🔌 IPC Interface

The plugin exposes an IPC handler on Omarchy's shell bus (`io.github.devmercenario.macos-gestures`):

```bash
omarchy-shell io.github.devmercenario.macos-gestures status
omarchy-shell io.github.devmercenario.macos-gestures missionControl
omarchy-shell io.github.devmercenario.macos-gestures closeMissionControl
omarchy-shell io.github.devmercenario.macos-gestures setGesture launchpad on
omarchy-shell io.github.devmercenario.macos-gestures setMode drag3fg
omarchy-shell io.github.devmercenario.macos-gestures naturalScroll toggle
omarchy-shell io.github.devmercenario.macos-gestures sync
```

---

## 🔒 Security & Privilege Policy

- **No sudo or pkexec is required.** The plugin runs entirely with normal user permissions within Omarchy and Hyprland.
- **No external daemons or background processes**: All logic runs inside the native Omarchy Quickshell process and Hyprland's Lua gesture engine.
- **No telemetry or network calls**: Completely offline and privacy-first.
- **Safe QML text & IPC handling**: Uses `Text.PlainText` everywhere and validates window addresses and workspace IDs before dispatching to Hyprland.

---

## 📄 License

MIT License. Copyright (c) 2026 devmercenario / Omarchy Contributors.
