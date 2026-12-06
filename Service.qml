import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// Background orchestration service for macOS trackpad gestures
Item {
  id: root
  visible: false

  property string omarchyPath: Quickshell.env("OMARCHY_PATH") || "/usr/share/omarchy"
  property var shell: null
  property var manifest: null

  readonly property string home: Quickshell.env("HOME") || ""
  readonly property string managerScript: {
    var resolved = String(Qt.resolvedUrl("scripts/macos_gestures_manager.py"))
    if (resolved.indexOf("file://") === 0) {
      return decodeURIComponent(resolved.slice(7))
    }
    return root.home + "/.config/omarchy/plugins/io.github.devmercenario.macos-gestures/scripts/macos_gestures_manager.py"
  }

  property var commandQueue: []

  function runManager(args) {
    var copy = root.commandQueue.slice()
    copy.push(args.map(function(a) { return String(a) }))
    root.commandQueue = copy
    root._pumpQueue()
  }

  function _pumpQueue() {
    if (managerProc.running || root.commandQueue.length === 0) {
      return
    }
    var nextArgs = root.commandQueue[0]
    root.commandQueue = root.commandQueue.slice(1)
    managerProc.lastErr = ""
    managerProc.command = ["python3", root.managerScript].concat(nextArgs)
    managerProc.running = true
  }

  Process {
    id: managerProc
    property string lastErr: ""
    running: false
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        managerProc.lastErr = String(text || "").trim()
      }
    }
    onExited: function(exitCode) {
      if (exitCode !== 0 && managerProc.lastErr !== "") {
        console.warn("[macos-gestures] manager exited (" + exitCode + "): " + managerProc.lastErr)
      }
      root._pumpQueue()
    }
  }

  IpcHandler {
    target: "io.github.devmercenario.macos-gestures"

    function status(): string {
      return "running"
    }

    function enable(): string {
      root.runManager(["enable"])
      return "enabled"
    }

    function disable(): string {
      root.runManager(["disable"])
      return "disabled"
    }

    function toggle(): string {
      root.runManager(["toggle"])
      return "toggled"
    }

    function setMode(mode: string): string {
      if (mode === "drag3fg" || mode === "standard") {
        root.runManager(["mode", mode])
        return mode
      }
      return "invalid-mode"
    }

    function naturalScroll(state: string): string {
      if (state === "on" || state === "off" || state === "toggle") {
        root.runManager(["natural-scroll", state])
        return state
      }
      return "invalid-state"
    }

    function sync(): string {
      root.runManager(["sync"])
      return "synced"
    }
  }
}
