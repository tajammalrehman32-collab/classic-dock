import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Ui
import qs.Commons

BarWidget {
  id: root
  moduleName: "thriller.running-apps"

  function entryForAppId(appId) {
    var entry = DesktopEntries.byId(appId)
    if (entry) return entry
    var normalized = String(appId).replace(/\.desktop$/i, "")
    entry = DesktopEntries.byId(normalized.toLowerCase())
    if (entry) return entry
    return DesktopEntries.heuristicLookup(appId)
  }

  function iconFor(appId, entry) {
    var normalizedId = String(appId).replace(/\.desktop$/i, "")
    var tail = normalizedId.split(/[./]/).pop()
    var candidates = []
    if (entry && entry.icon) candidates.push(String(entry.icon))
    if (entry && entry.name) candidates.push(String(entry.name))
    candidates.push(normalizedId, normalizedId.toLowerCase(), tail, tail.toLowerCase())

    for (var i = 0; i < candidates.length; i++) {
      var candidate = candidates[i]
      if (!candidate) continue
      if (candidate.indexOf("/") === 0) return Util.fileUrl(candidate)
      var found = Quickshell.iconPath(candidate, true)
      if (found) return found
    }

    // Firefox may expose a reverse-DNS app id while its desktop icon is named
    // simply "firefox". This direct themed asset is the final Firefox fallback.
    if (tail.toLowerCase() === "firefox")
      return Util.fileUrl("/usr/share/icons/hicolor/scalable/apps/firefox.svg")
    return Quickshell.iconPath("application-x-executable", true)
  }

  function buildApps() {
    var windows = ToplevelManager.toplevels.values
    var result = []
    var seen = ({})
    var active = ToplevelManager.activeToplevel

    for (var i = 0; i < windows.length; i++) {
      var win = windows[i]
      var appId = String(win.appId || "")
      var key = appId.toLowerCase()
      if (!key || seen[key]) continue
      seen[key] = true

      var entry = entryForAppId(appId)
      result.push({
        appId: appId,
        name: entry && entry.name ? String(entry.name) : appId,
        icon: iconFor(appId, entry),
        window: win,
        active: win === active
      })
    }
    return result
  }

  readonly property var apps: buildApps()
  visible: apps.length > 0
  implicitWidth: apps.length * 28
  implicitHeight: barSize

  Repeater {
    model: root.apps
    delegate: Item {
      required property var modelData
      required property int index
      x: index * 28
      width: 28
      height: root.barSize

      Image {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        width: 18
        height: 18
        sourceSize.width: Math.round(width * Screen.devicePixelRatio)
        sourceSize.height: Math.round(height * Screen.devicePixelRatio)
        source: modelData.icon
        fillMode: Image.PreserveAspectFit
        smooth: true
      }

      Rectangle {
        visible: modelData.active
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 2
        width: 4
        height: 4
        radius: 2
        color: root.bar ? root.bar.barForeground : "white"
      }

      MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onClicked: if (modelData.window) modelData.window.activate()
        onEntered: if (root.bar) root.bar.showTooltip(root, modelData.name)
        onExited: if (root.bar) root.bar.hideTooltip(root)
      }
    }
  }
}
