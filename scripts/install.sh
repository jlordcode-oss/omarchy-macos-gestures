#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
TARGET_PLUGIN_DIR="$HOME/.config/omarchy/plugins/io.github.devmercenario.macos-gestures"
TARGET_BIN_DIR="$HOME/.local/bin"

echo "==> Validando plugin antes de instalar..."
"$REPO_DIR/tests/run"

echo "==> Instalando plugin en $TARGET_PLUGIN_DIR..."
mkdir -p "$TARGET_PLUGIN_DIR" "$TARGET_PLUGIN_DIR/scripts" "$TARGET_PLUGIN_DIR/bin" "$TARGET_BIN_DIR"

# Purge obsolete/non-runtime files from legacy installations
rm -rf \
  "$TARGET_PLUGIN_DIR/install.sh" \
  "$TARGET_PLUGIN_DIR/uninstall.sh" \
  "$TARGET_PLUGIN_DIR/.agents" \
  "$TARGET_PLUGIN_DIR/docs" \
  "$TARGET_PLUGIN_DIR/tests" \
  "$TARGET_PLUGIN_DIR/demo" \
  "$TARGET_PLUGIN_DIR/README.md" \
  "$TARGET_PLUGIN_DIR/preview.svg" \
  "$TARGET_PLUGIN_DIR/.github" \
  "$TARGET_PLUGIN_DIR/.gitignore" \
  "$TARGET_PLUGIN_DIR/scripts/__pycache__"

# Copy runtime QML, manifest, and scripts (No symlinks inside plugin dir as required by Omarchy security model)
cp "$REPO_DIR/manifest.json" "$TARGET_PLUGIN_DIR/"
cp "$REPO_DIR/Service.qml" "$TARGET_PLUGIN_DIR/"
cp "$REPO_DIR/Overlay.qml" "$TARGET_PLUGIN_DIR/"
cp "$REPO_DIR/preview.png" "$TARGET_PLUGIN_DIR/" 2>/dev/null || true
cp "$REPO_DIR/scripts/macos_gestures_manager.py" "$TARGET_PLUGIN_DIR/scripts/"
cp "$REPO_DIR/scripts/validate_manifest.py" "$TARGET_PLUGIN_DIR/scripts/"
cp "$REPO_DIR/scripts/install.sh" "$TARGET_PLUGIN_DIR/scripts/"
cp "$REPO_DIR/scripts/uninstall.sh" "$TARGET_PLUGIN_DIR/scripts/"
cp "$REPO_DIR/bin/omarchy-macos-gestures" "$TARGET_PLUGIN_DIR/bin/"
chmod +x "$TARGET_PLUGIN_DIR/scripts/"* "$TARGET_PLUGIN_DIR/bin/"*

# Symlink CLI tool to ~/.local/bin
ln -sf "$TARGET_PLUGIN_DIR/bin/omarchy-macos-gestures" "$TARGET_BIN_DIR/omarchy-macos-gestures"

echo "==> Validando plugin instalado..."
if command -v omarchy >/dev/null 2>&1; then
  omarchy plugin validate "$TARGET_PLUGIN_DIR"
fi

echo "==> Habilitando plugin en Omarchy shell..."
if command -v omarchy >/dev/null 2>&1; then
  omarchy plugin enable io.github.devmercenario.macos-gestures || true
fi
if command -v omarchy-restart-shell >/dev/null 2>&1; then
  echo "==> Reiniciando Omarchy shell para cargar los archivos QML actualizados..."
  omarchy-restart-shell || true
elif command -v omarchy-shell >/dev/null 2>&1; then
  omarchy-shell -q shell reloadPlugins || true
fi

echo "==> Sincronizando gestos de macOS con Hyprland..."
python3 "$TARGET_PLUGIN_DIR/scripts/macos_gestures_manager.py" sync --install-hook

echo "==> Verificando sintaxis de configuración de Hyprland..."
if command -v hyprctl >/dev/null 2>&1; then
  hyprctl reload
  ERRORS="$(hyprctl configerrors || true)"
  if [[ -n "$ERRORS" && "$ERRORS" != "ok" ]]; then
    echo "[warning] Advertencias de configuración en Hyprland:"
    echo "$ERRORS"
  else
    echo "✓ Hyprland reloaded sin errores."
  fi
fi

echo "==> ¡macOS Gestures instalado y habilitado con éxito!"
echo "    Usa 'omarchy-macos-gestures status' para verificar el estado."
