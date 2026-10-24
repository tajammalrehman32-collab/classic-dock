import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui

// Hardware CPU temperature cap, ThrottleStop-style: the CPU throttles at
// `target` degrees instead of TjMax.  State is published by the root helper
// in /run/cpu-temp-limit/state and sampled by the bundled status.sh.
//
// Left click: toggle the cap.  Right click: cycle the target temperature.
BarWidget {
  id: root

  property int target: 75
  property bool applied: false
  property int tjmax: 100
  property bool busy: false

  readonly property string statusPath: decodeURIComponent(
    Qt.resolvedUrl("status.sh").toString().replace(/^file:\/\//, ""))

  readonly property string tooltip: {
    if (root.busy) return "CPU temperature limit · applying…"
    var head = root.applied
      ? "CPU cap ON · throttling at " + root.target + "°C"
      : "CPU cap OFF · target " + root.target + "°C"
    return head + "\nLeft click: " + (root.applied ? "turn off" : "turn on") +
           "   ·   Right click: change target"
  }

  function applyOutput(output) {
    var text = String(output || "").trim()
    if (text === "") return
    try {
      var values = JSON.parse(text)
      root.target = Number(values.target) || 75
      root.applied = values.applied === true
      root.tjmax = Number(values.tjmax) || 100
    } catch (error) {
      // Keep the previous state instead of blanking out on a bad sample.
    }
  }

  function refresh() {
    if (!status.running) status.running = true
  }

  function runHelper(args) {
    if (root.busy) return
    root.busy = true
    control.command = ["/usr/bin/sudo", "-n", "/usr/local/bin/cpu-temp-limit"].concat(args)
    control.running = true
  }

  function toggleLimit() {
    runHelper(root.applied ? ["off"] : ["on", String(root.target)])
  }

  function cycleTarget() {
    runHelper(["cycle"])
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Process {
    id: status
    command: ["bash", root.statusPath]

    stdout: StdioCollector {
      onStreamFinished: root.applyOutput(text)
    }
  }

  Process {
    id: control

    onExited: function(code) {
      root.busy = false
      root.refresh()
      if (code !== 0 && root.bar)
        root.bar.run("notify-send -u critical -a cpu-temp-limit 'CPU temperature limit' " +
                     "'Could not change the limit. Run: sudo cpu-temp-limit status'")
    }
  }

  Timer {
    interval: 2000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refresh()
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    active: root.applied
    useActiveColor: false
    labelVisible: false
    text: root.tooltip
    tooltipText: root.tooltip
    hasVisualContent: true
    fixedWidth: root.vertical ? -1 : row.implicitWidth + scaledHorizontalMargin * 2
    fixedHeight: root.vertical ? Math.round(2 * (Style.font.caption + 3)) : -1
    horizontalMargin: 8.5
    verticalPadding: 8.75

    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) root.cycleTarget()
      else if (mouseButton === Qt.LeftButton) root.toggleLimit()
    }

    Row {
      id: row
      visible: !root.vertical
      anchors.centerIn: parent
      spacing: Style.spaceReal(5)

      Text {
        text: "\uf2c7" // nf-fa-thermometer_full
        color: button.foreground
        opacity: root.applied ? 0.9 : 0.45
        font.family: button.fontFamily
        font.pixelSize: Style.font.caption
        renderType: Text.NativeRendering
        anchors.verticalCenter: parent.verticalCenter
      }

      Text {
        text: (root.applied ? "≤" : "") + root.target + "°"
        color: button.foreground
        opacity: root.applied ? 1 : 0.45
        font.family: button.fontFamily
        font.pixelSize: Style.font.bodySmall
        renderType: Text.NativeRendering
        anchors.verticalCenter: parent.verticalCenter
      }
    }

    Column {
      visible: root.vertical
      anchors.centerIn: parent
      spacing: Style.spaceReal(1)

      Text {
        text: (root.applied ? "≤" : "") + root.target + "°"
        color: button.foreground
        opacity: root.applied ? 1 : 0.45
        font.family: button.fontFamily
        font.pixelSize: Style.font.caption
        renderType: Text.NativeRendering
        anchors.horizontalCenter: parent.horizontalCenter
      }
    }
  }
}
