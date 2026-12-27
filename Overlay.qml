import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Mission Control Fullscreen Overlay for Omarchy Quattro
Item {
  id: root

  property string omarchyPath: Quickshell.env("OMARCHY_PATH") || "/usr/share/omarchy"
  property var shell: null
  property var manifest: null
  property bool opened: false
  property string searchQuery: ""
  property int selectedIndex: 0

  readonly property color scrimColor: Qt.rgba(
    Commons.Color.background.r,
    Commons.Color.background.g,
    Commons.Color.background.b,
    0.86
  )
  readonly property color surfaceBg: Commons.Color.menu.background
  readonly property color cardBg: Commons.Color.menu.background
  readonly property color cardBorder: Commons.Color.menu.border
  readonly property color selectedBg: Commons.Color.menu.selectedBackground
  readonly property color textColor: Commons.Color.menu.text
  readonly property color textDim: Commons.Color.muted
  readonly property color accentColor: Commons.Color.accent

  function resolveAppClass(top) {
    if (!top) return ""
    var ipc = top.lastIpcObject || {}
    var wl = top.wayland
    return String((wl && wl.appId) || ipc.class || ipc.initialClass || "")
  }

  function open(payloadJson) {
    root.searchQuery = ""
    root.selectedIndex = 0

    Hyprland.refreshWorkspaces()
    Hyprland.refreshToplevels()
    root.opened = true
    Qt.callLater(function() {
      searchInput.forceActiveFocus()
    })
  }

  function close() {
    root.opened = false
    root.searchQuery = ""
    root.selectedIndex = 0
  }

  function dismiss() {
    root.close()
    if (root.shell && typeof root.shell.hide === "function") {
      root.shell.hide((root.manifest && root.manifest.id) || "io.github.devmercenario.macos-gestures")
    }
  }

  function toggle() {
    if (root.opened) root.dismiss()
    else root.open("{}")
  }

  function activateWindow(rawAddress) {
    var address = String(rawAddress || "").trim()
    if (address && address.indexOf("0x") !== 0) address = "0x" + address
    if (/^0x[0-9a-f]+$/i.test(address)) {
      Hyprland.dispatch('hl.dsp.focus({ window = "address:' + address + '" })')
    }
    root.dismiss()
  }

  function activateWorkspace(wsId) {
    var n = parseInt(wsId, 10)
    if (isFinite(n) && n > 0) {
      Hyprland.dispatch('hl.dsp.focus({ workspace = "' + n + '" })')
    }
    root.dismiss()
  }

  function moveSelection(delta) {
    var count = root.windowItems.length
    if (count <= 0) {
      root.selectedIndex = 0
      return
    }
    var next = (root.selectedIndex + delta) % count
    if (next < 0) next += count
    root.selectedIndex = next
    windowGrid.positionViewAtIndex(next, GridView.Contain)
  }

  function activateSelected() {
    var items = root.windowItems
    if (items.length === 0) return
    var idx = root.selectedIndex
    if (idx < 0 || idx >= items.length) idx = 0
    root.activateWindow(items[idx].address)
  }

  readonly property var windowItems: {
    var _rev = Hyprland.toplevels.values.length
    var list = []
    var toplevels = Hyprland.toplevels.values
    var q = root.searchQuery.trim().toLowerCase()

    for (var i = 0; i < toplevels.length; i++) {
      var top = toplevels[i]
      if (!top || !top.workspace) continue
      var wsId = top.workspace.id
      if (wsId < 0) continue

      var ipc = top.lastIpcObject || {}
      var wl = top.wayland
      var appClass = root.resolveAppClass(top) || "App"
      var title = String(top.title || (wl && wl.title) || ipc.title || appClass)
      var address = String(top.address || ipc.address || "")

      if (q !== "") {
        var spaceLabel = "space " + wsId
        if (
          title.toLowerCase().indexOf(q) === -1 &&
          appClass.toLowerCase().indexOf(q) === -1 &&
          spaceLabel.indexOf(q) === -1
        ) {
          continue
        }
      }

      var iconPath = ""
      if (typeof DesktopEntries !== "undefined" && DesktopEntries.heuristicLookup) {
        var entry = DesktopEntries.heuristicLookup(appClass)
        if (entry && entry.icon) {
          iconPath = Quickshell.iconPath(entry.icon, true)
        }
      }

      list.push({
        address: address,
        title: title,
        appClass: appClass,
        workspaceId: wsId,
        activated: top.activated === true,
        iconPath: iconPath
      })
    }

    list.sort(function(a, b) {
      if (a.workspaceId !== b.workspaceId) return a.workspaceId - b.workspaceId
      if (a.activated !== b.activated) return a.activated ? -1 : 1
      return a.appClass.localeCompare(b.appClass)
    })

    return list
  }

  readonly property var workspaceItems: {
    var _rev = Hyprland.workspaces.values.length
    var mon = Hyprland.focusedMonitor
    var activeWsId = (mon && mon.activeWorkspace) ? mon.activeWorkspace.id : -1
    var list = []
    var workspaces = Hyprland.workspaces.values
    for (var i = 0; i < workspaces.length; i++) {
      var ws = workspaces[i]
      if (!ws || ws.id <= 0) continue
      list.push({
        id: ws.id,
        name: ws.name || String(ws.id),
        active: ws.id === activeWsId
      })
    }
    list.sort(function(a, b) { return a.id - b.id })
    return list
  }

  onWindowItemsChanged: {
    if (root.selectedIndex >= root.windowItems.length) {
      root.selectedIndex = Math.max(0, root.windowItems.length - 1)
    }
  }

  OverlayWindow {
    id: window
    shown: root.opened
    WlrLayershell.namespace: "io-github-devmercenario-macos-gestures"

    // Fullscreen backdrop — outside click dismisses overlay
    Rectangle {
      anchors.fill: parent
      color: root.scrimColor

      MouseArea {
        anchors.fill: parent
        onClicked: root.dismiss()
      }

      // Main centered container — absorbs clicks so inner taps don't dismiss
      Item {
        id: container
        anchors.centerIn: parent
        width: Math.min(parent.width - Style.space(64), Style.space(1280))
        height: Math.min(parent.height - Style.space(64), Style.space(820))

        MouseArea {
          anchors.fill: parent
          onClicked: function(mouse) { mouse.accepted = true }
        }

        ColumnLayout {
          anchors.fill: parent
          spacing: Style.space(18)

          // 1. Header bar: Title, count badge, close button
          RowLayout {
            Layout.fillWidth: true
            spacing: Style.space(12)

            Text {
              textFormat: Text.PlainText
              text: "Mission Control"
              color: root.textColor
              font.family: Style.font.family
              font.pixelSize: Style.font.display
              font.weight: Font.Bold
            }

            Rectangle {
              implicitWidth: countText.implicitWidth + Style.space(16)
              implicitHeight: Style.space(26)
              radius: Style.space(13)
              color: root.selectedBg
              border.width: 1
              border.color: Util.alpha(root.accentColor, 0.45)

              Text {
                id: countText
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: String(root.windowItems.length)
                color: root.accentColor
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
                font.weight: Font.Bold
              }
            }

            Item { Layout.fillWidth: true }

            Rectangle {
              width: Style.space(34)
              height: Style.space(34)
              radius: Style.space(17)
              color: closeMouse.containsMouse ? root.selectedBg : root.surfaceBg
              border.width: 1
              border.color: closeMouse.containsMouse ? root.accentColor : Util.alpha(root.cardBorder, 0.35)

              Text {
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: "×"
                color: closeMouse.containsMouse ? root.accentColor : root.textColor
                font.family: Style.font.family
                font.pixelSize: Style.font.heading
                font.weight: Font.Medium
              }

              MouseArea {
                id: closeMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.dismiss()
              }
            }
          }

          // 2. Spaces strip
          Flow {
            Layout.fillWidth: true
            spacing: Style.space(10)
            visible: root.workspaceItems.length > 0

            Repeater {
              model: root.workspaceItems

              delegate: Rectangle {
                required property var modelData
                readonly property bool isCurrent: modelData.active === true
                implicitWidth: wsLabel.implicitWidth + Style.space(28)
                implicitHeight: Style.space(34)
                radius: Style.cornerRadius > 0 ? Math.min(Style.cornerRadius, Style.space(10)) : Style.space(10)
                color: isCurrent
                  ? Util.alpha(root.accentColor, 0.22)
                  : (wsMouse.containsMouse ? root.selectedBg : root.surfaceBg)
                border.width: isCurrent ? 2 : 1
                border.color: (isCurrent || wsMouse.containsMouse)
                  ? root.accentColor
                  : Util.alpha(root.cardBorder, 0.3)

                Behavior on border.color {
                  ColorAnimation { duration: Style.duration(140) }
                }

                Text {
                  id: wsLabel
                  anchors.centerIn: parent
                  textFormat: Text.PlainText
                  text: "Space " + modelData.id
                  color: isCurrent ? root.accentColor : root.textColor
                  font.family: Style.font.family
                  font.pixelSize: Style.font.bodySmall
                  font.weight: isCurrent ? Font.Bold : Font.Medium
                }

                MouseArea {
                  id: wsMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: root.activateWorkspace(modelData.id)
                }
              }
            }
          }

          // 3. Search input with full keyboard navigation
          Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: Style.space(44)
            radius: Style.cornerRadius > 0 ? Math.min(Style.cornerRadius, Style.space(10)) : Style.space(10)
            color: root.surfaceBg
            border.width: searchInput.activeFocus ? 2 : 1
            border.color: searchInput.activeFocus ? root.accentColor : Util.alpha(root.cardBorder, 0.35)

            RowLayout {
              anchors.fill: parent
              anchors.leftMargin: Style.space(16)
              anchors.rightMargin: Style.space(16)
              spacing: Style.space(10)

              Text {
                textFormat: Text.PlainText
                text: "⌕"
                color: root.textDim
                font.family: Style.font.family
                font.pixelSize: Style.font.heading
              }

              Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  textFormat: Text.PlainText
                  visible: searchInput.text.length === 0
                  text: "Filter windows by title, app, or space..."
                  color: root.textDim
                  font.family: Style.font.family
                  font.pixelSize: Style.font.body
                }

                TextInput {
                  id: searchInput
                  anchors.fill: parent
                  verticalAlignment: TextInput.AlignVCenter
                  color: root.textColor
                  selectionColor: Util.alpha(root.accentColor, 0.35)
                  selectedTextColor: root.textColor
                  font.family: Style.font.family
                  font.pixelSize: Style.font.body
                  clip: true
                  onTextChanged: {
                    root.searchQuery = text
                    root.selectedIndex = 0
                  }

                  Keys.onEscapePressed: function(event) {
                    event.accepted = true
                    root.dismiss()
                  }
                  Keys.onReturnPressed: function(event) {
                    event.accepted = true
                    root.activateSelected()
                  }
                  Keys.onEnterPressed: function(event) {
                    event.accepted = true
                    root.activateSelected()
                  }
                  Keys.onLeftPressed: function(event) {
                    event.accepted = true
                    root.moveSelection(-1)
                  }
                  Keys.onUpPressed: function(event) {
                    event.accepted = true
                    root.moveSelection(-1)
                  }
                  Keys.onBacktabPressed: function(event) {
                    event.accepted = true
                    root.moveSelection(-1)
                  }
                  Keys.onRightPressed: function(event) {
                    event.accepted = true
                    root.moveSelection(1)
                  }
                  Keys.onDownPressed: function(event) {
                    event.accepted = true
                    root.moveSelection(1)
                  }
                  Keys.onTabPressed: function(event) {
                    event.accepted = true
                    root.moveSelection(1)
                  }
                }
              }
            }
          }

          // 4. Window cards grid
          Item {
            id: gridContainer
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            readonly property int columns: Math.max(1, Math.min(4, Math.floor(width / Math.max(1, Style.space(260)))))
            readonly property real cardCellWidth: Math.floor(width / columns)
            readonly property real cardCellHeight: Style.space(184)

            GridView {
              id: windowGrid
              anchors.fill: parent
              visible: root.windowItems.length > 0
              model: root.windowItems
              cellWidth: gridContainer.cardCellWidth
              cellHeight: gridContainer.cardCellHeight
              boundsBehavior: Flickable.StopAtBounds
              clip: true

              delegate: Item {
                required property var modelData
                required property int index

                readonly property bool isSelected: index === root.selectedIndex || cardMouse.containsMouse

                width: windowGrid.cellWidth
                height: windowGrid.cellHeight

                Rectangle {
                  id: card
                  anchors.fill: parent
                  anchors.margins: Style.space(8)
                  radius: Style.cornerRadius > 0 ? Math.min(Style.cornerRadius, Style.space(14)) : Style.space(14)
                  color: parent.isSelected ? root.selectedBg : root.cardBg
                  border.width: parent.isSelected ? 2 : 1
                  border.color: parent.isSelected
                    ? root.accentColor
                    : (modelData.activated ? Util.alpha(root.accentColor, 0.55) : Util.alpha(root.cardBorder, 0.3))
                  opacity: parent.isSelected ? 1.0 : 0.94

                  Behavior on border.color {
                    ColorAnimation { duration: Style.duration(140) }
                  }
                  Behavior on opacity {
                    NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic }
                  }

                  ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Style.space(14)
                    spacing: Style.space(10)

                    // Card Header: Icon + App class + Space badge
                    RowLayout {
                      Layout.fillWidth: true
                      spacing: Style.space(10)

                      Rectangle {
                        width: Style.space(34)
                        height: Style.space(34)
                        radius: Style.space(8)
                        color: appIcon.status === Image.Ready ? "transparent" : Util.alpha(root.accentColor, 0.22)

                        Image {
                          id: appIcon
                          anchors.fill: parent
                          source: modelData.iconPath || ""
                          visible: modelData.iconPath !== "" && status === Image.Ready
                          fillMode: Image.PreserveAspectFit
                          asynchronous: true
                        }

                        Text {
                          anchors.centerIn: parent
                          visible: appIcon.status !== Image.Ready
                          textFormat: Text.PlainText
                          text: modelData.appClass.length > 0 ? modelData.appClass.charAt(0).toUpperCase() : "W"
                          color: root.accentColor
                          font.family: Style.font.family
                          font.pixelSize: Style.font.title
                          font.weight: Font.Bold
                        }
                      }

                      ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Style.space(2)

                        Text {
                          Layout.fillWidth: true
                          textFormat: Text.PlainText
                          text: modelData.appClass
                          color: root.textColor
                          font.family: Style.font.family
                          font.pixelSize: Style.font.body
                          font.weight: Font.Bold
                          elide: Text.ElideRight
                        }

                        Text {
                          textFormat: Text.PlainText
                          text: "Space " + modelData.workspaceId
                          color: root.textDim
                          font.family: Style.font.family
                          font.pixelSize: Style.font.caption
                        }
                      }

                      Rectangle {
                        visible: modelData.activated === true
                        width: Style.space(8)
                        height: Style.space(8)
                        radius: Style.space(4)
                        color: root.accentColor
                      }
                    }

                    // Card Body: Window title
                    Item {
                      Layout.fillWidth: true
                      Layout.fillHeight: true

                      Text {
                        anchors.fill: parent
                        textFormat: Text.PlainText
                        text: modelData.title
                        color: root.textColor
                        font.family: Style.font.family
                        font.pixelSize: Style.font.bodySmall
                        wrapMode: Text.Wrap
                        elide: Text.ElideRight
                        maximumLineCount: 3
                      }
                    }

                    // Card Footer
                    RowLayout {
                      Layout.fillWidth: true

                      Item { Layout.fillWidth: true }

                      Text {
                        textFormat: Text.PlainText
                        text: card.parent.isSelected ? "Enter / Click to focus →" : "Click to focus"
                        color: card.parent.isSelected ? root.accentColor : root.textDim
                        font.family: Style.font.family
                        font.pixelSize: Style.font.caption
                        font.weight: Font.DemiBold
                      }
                    }
                  }

                  MouseArea {
                    id: cardMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: root.selectedIndex = index
                    onClicked: root.activateWindow(modelData.address)
                  }
                }
              }
            }

            // Empty state
            ColumnLayout {
              anchors.centerIn: parent
              visible: root.windowItems.length === 0
              spacing: Style.space(10)

              Text {
                Layout.alignment: Qt.AlignHCenter
                textFormat: Text.PlainText
                text: "No matching windows open"
                color: root.textColor
                font.family: Style.font.family
                font.pixelSize: Style.font.heading
                font.weight: Font.Medium
              }

              Text {
                Layout.alignment: Qt.AlignHCenter
                textFormat: Text.PlainText
                text: "Press Esc to return to desktop"
                color: root.textDim
                font.family: Style.font.family
                font.pixelSize: Style.font.bodySmall
              }
            }
          }

          // 5. Footer hint
          Text {
            Layout.alignment: Qt.AlignHCenter
            textFormat: Text.PlainText
            text: "Esc / Swipe Down Close  •  ←/→ Select  •  ⏎ Focus  •  Click space to jump"
            color: root.textDim
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }
        }
      }
    }
  }
}
