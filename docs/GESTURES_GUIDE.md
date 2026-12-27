# Guía de Gestos estilo macOS para Omarchy Linux (v1.2.0)

Bienvenido a la guía de configuración, personalización y optimización de hardware de **macOS Gestures for Omarchy**.

Esta versión (`v1.2.0`) integra la suite completa de gestos verificados para **Omarchy Quattro 4.0.0.alpha** y **Hyprland 0.57.2+**: **Spaces 1:1**, **Mission Control**, **Launchpad**, **Mostrar Escritorio**, perfiles `standard` / `drag3fg` y controles de 2 dedos.

---

## 📑 Tabla de Contenidos

1. [Arquitectura](#-arquitectura)
2. [Mapeo de Gestos](#-mapeo-de-gestos)
   - [Modo Estándar (`mode standard`)](#modo-estándar-mode-standard)
   - [Modo Arrastre (`mode drag3fg`)](#modo-arrastre-mode-drag3fg)
   - [Controles dentro de Mission Control](#controles-dentro-de-mission-control)
   - [Gestos de 2 Dedos](#gestos-de-2-dedos)
3. [Optimización y Consejos de Hardware](#-optimización-y-consejos-de-hardware)
4. [Gestión CLI e Integración IPC](#-gestión-cli-e-integración-ipc)
5. [Diagnóstico y Validación](#-diagnóstico-y-validación)

---

## 🧠 Arquitectura

El plugin combina tres piezas ligeras sin demonios externos:

1. **Hyprland Native Gestures (`~/.config/hypr/macos_gestures.lua`)**:
   - Usa `direction = "horizontal"` (`action = "workspace"`) para seguimiento continuo 1:1 de espacios.
   - Usa direcciones discretas nativas de Hyprland 0.57+ (`direction = "up"`, `"down"`, `"pinchin"`, `"pinchout"`).
   - Launchpad invoca el atajo global de latencia cero `hl.dsp.global("omarchy:ipc.omarchy.dock.apps")`.
   - Mostrar Escritorio alterna un workspace limpio por monitor (`name:desktop-<monitor>`) sin tocar tus ventanas ni ocupar slots `1..10`.
2. **Servicio Quickshell (`Service.qml`)**: Gestiona el estado, la cola FIFO de comandos y los métodos IPC (`missionControl`, `closeMissionControl`, `setGesture`, `setMode`, `naturalScroll`, `sync`).
3. **Overlay de Mission Control (`Overlay.qml`)**: Basado en `OverlayWindow` (`qs.Ui`) y tokens `Commons.Color.*`, con tira de espacios, búsqueda en vivo, iconos de escritorio (`DesktopEntries`) y navegación por teclado.

---

## 🖐️ Mapeo de Gestos

```
+------------------------------------------------------------------------------+
|                               PERFILES DE USO                                |
+---------------------------------------+--------------------------------------+
|      MODO STANDARD (Por defecto)      |       MODO DRAG3FG (Arrastre)        |
+---------------------------------------+--------------------------------------+
| 3 Dedos:                              | 3 Dedos:                             |
|   - Horizontal -> Espacios (1:1)      |   - Arrastre nativo de ventanas      |
|   - Arriba     -> Mission Control     | 4 Dedos:                             |
|   - Abajo      -> Cerrar M. Control   |   - Horizontal -> Espacios (1:1)     |
| 4 Dedos:                              |   - Arriba     -> Mission Control    |
|   - Pellizco   -> Launchpad           |   - Abajo      -> Cerrar M. Control  |
|   - Expandir   -> Mostrar Escritorio  |   - Pellizco   -> Launchpad          |
|                                       |   - Expandir   -> Mostrar Escritorio |
+---------------------------------------+--------------------------------------+
```

### Modo Estándar (`mode standard`)
* **3 dedos horizontal**: cambia suavemente entre workspaces contiguos con seguimiento 1:1.
* **3 dedos arriba**: abre/alterna **Mission Control**.
* **3 dedos abajo**: cierra **Mission Control** si está abierto (no hace nada sobre el escritorio).
* **4 dedos pellizco hacia dentro (`pinchin`)**: abre **Launchpad** (App Grid de Omarchy).
* **4 dedos expandir (`pinchout`)**: muestra el escritorio limpio; repetir el gesto te devuelve exactamente al workspace anterior.

### Modo Arrastre (`mode drag3fg`)
* **Arrastrar con 3 dedos**: mueve ventanas o selecciona texto (`drag_3fg = 1`).
* **4 dedos**: asume automáticamente la navegación de **Spaces** (horizontal), **Mission Control** (arriba/abajo), **Launchpad** y **Mostrar Escritorio**.

### Controles dentro de Mission Control
* **Escribir**: filtra ventanas en vivo por título, aplicación o espacio (`space 2`).
* **Flechas (`←/→/↑/↓`) / `Tab`**: navega entre tarjetas de ventana.
* **`Enter` / clic**: enfoca la ventana seleccionada y cierra el overlay.
* **Clic en una pill `Space N`**: salta directamente a ese espacio.
* **`Esc` / clic fuera / botón `×` / 3 dedos abajo**: cierra el overlay.

### Gestos de 2 Dedos
* **Desplazamiento con 2 dedos**: desplazamiento natural (*Natural Scrolling*).
* **Toque / clic con 2 dedos**: clic derecho (`clickfinger_behavior = true`).
* **Pellizcar con 2 dedos**: zoom continuo en apps Wayland compatibles.

---

## ⚙️ Optimización y Consejos de Hardware

### Polaridad de pellizco invertida (`invert-pinch`)
En algunos trackpads la dirección física de `pinchin` y `pinchout` puede llegar invertida desde libinput. Si juntar 4 dedos te abre Mostrar Escritorio en lugar de Launchpad (o viceversa), inviértelo sin editar archivos:

```bash
omarchy-macos-gestures gesture invert-pinch on
```

### Apple Magic Trackpad 2 & 3
* **USB-C / Lightning**: polling rate de 1000 Hz y latencia mínima.
* **Bluetooth**: soporte nativo vía `hid-magicmouse`.

### Trackpads de Portátiles
* Probado en `DLL0945:00 06CB:CDE6 Touchpad` (libinput).
* Puedes ajustar la sensibilidad de scroll en `~/.config/omarchy/macos-gestures.json` con `scrollFactor` (por defecto `0.4`, rango `0.1`–`5.0`).

---

## 🛠️ Gestión CLI e Integración IPC

### Comandos CLI (`omarchy-macos-gestures`)

```bash
# Estado actual (o formato JSON)
omarchy-macos-gestures status
omarchy-macos-gestures status --json

# Perfiles
omarchy-macos-gestures mode standard
omarchy-macos-gestures mode drag3fg

# Toggles individuales por gesto
# Nombres: workspace-swipe, launchpad, show-desktop, mission-control, invert-pinch
omarchy-macos-gestures gesture launchpad on
omarchy-macos-gestures gesture show-desktop on
omarchy-macos-gestures gesture mission-control on
omarchy-macos-gestures gesture invert-pinch toggle

# Scroll natural y control global
omarchy-macos-gestures natural-scroll toggle
omarchy-macos-gestures disable
omarchy-macos-gestures enable

# Regenerar Lua y recargar Hyprland
omarchy-macos-gestures sync
```

### Integración con Quickshell IPC

```bash
omarchy-shell io.github.devmercenario.macos-gestures status
omarchy-shell io.github.devmercenario.macos-gestures missionControl
omarchy-shell io.github.devmercenario.macos-gestures closeMissionControl
omarchy-shell io.github.devmercenario.macos-gestures setGesture mission-control on
omarchy-shell io.github.devmercenario.macos-gestures setMode standard
omarchy-shell io.github.devmercenario.macos-gestures sync
```

---

## 🔍 Diagnóstico y Validación

1. `omarchy-macos-gestures status` → confirma `ENABLED` y los gestos activos.
2. `omarchy-shell io.github.devmercenario.macos-gestures status` → debe responder `running`.
3. `hyprctl configerrors` → debe devolver vacío (0 errores).
4. Si actualizas `Service.qml` o `Overlay.qml` manualmente fuera de `scripts/install.sh`, ejecuta `omarchy-restart-shell` para que Qt 6 recargue la caché de componentes QML.
