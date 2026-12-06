#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET_PLUGIN_DIR="$HOME/.config/omarchy/plugins/io.github.devmercenario.macos-gestures"
TARGET_BIN="$HOME/.local/bin/omarchy-macos-gestures"
HYPR_LUA="$HOME/.config/hypr/macos_gestures.lua"

PURGE_ARG=""
for arg in "$@"; do
  if [[ "$arg" == "--purge" ]]; then
    PURGE_ARG="--purge"
  fi
done

echo "==> Desinstalando macOS Gestures para Omarchy..."

if command -v omarchy >/dev/null 2>&1; then
  omarchy plugin disable io.github.devmercenario.macos-gestures || true
fi

# Clean up Hyprland Lua hook, generated bindings, and optionally user config
MANAGER_PY="$TARGET_PLUGIN_DIR/scripts/macos_gestures_manager.py"
if [[ ! -f "$MANAGER_PY" && -f "$SCRIPT_DIR/macos_gestures_manager.py" ]]; then
  MANAGER_PY="$SCRIPT_DIR/macos_gestures_manager.py"
fi

if [[ -f "$MANAGER_PY" ]]; then
  if [[ -n "$PURGE_ARG" ]]; then
    python3 "$MANAGER_PY" uninstall-hook --purge || true
  else
    python3 "$MANAGER_PY" uninstall-hook || true
  fi
fi

rm -f "$TARGET_BIN"
rm -f "$HYPR_LUA"
rm -rf "$TARGET_PLUGIN_DIR"

if command -v hyprctl >/dev/null 2>&1; then
  hyprctl reload || true
fi

echo "==> macOS Gestures ha sido desinstalado correctamente."
