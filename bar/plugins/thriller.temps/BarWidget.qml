import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui

// CPU and GPU temperatures, sampled by the bundled temps.sh.
BarWidget {
  id: root

  property int cpuTemp: -1
  property int gpuTemp: -1
  property bool sampled: false

  readonly property bool hasCpu: cpuTemp >= 0
  readonly property bool hasGpu: gpuTemp >= 0

  readonly property string tooltip: {
    var parts = []
    if (hasCpu) parts.push("CPU " + cpuTemp + "°C")
    if (hasGpu) parts.push("GPU " + gpuTemp + "°C")
    return parts.length > 0 ? parts.join("  ·  ") : "Temperatures unavailable"
  }

  readonly property string scriptPath: decodeURIComponent(
    Qt.resolvedUrl("temps.sh").toString().replace(/^file:\/\//, ""))

  function applyOutput(output) {
    var text = String(output || "").trim()
    if (text === "") return
    try {
      var values = JSON.parse(text)
      cpuTemp = Number(values.cpu)
      gpuTemp = Number(values.gpu)
    } catch (error) {
      // Keep the previous reading instead of blanking the bar on a bad sample.
    }
    sampled = true
  }

  function sample() {
    if (!sampler.running) sampler.running = true
  }

  function tempColor(value) {
    return value >= 85 ? button.activeColor : button.foreground
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Process {
    id: sampler
    command: ["bash", root.scriptPath]

    stdout: StdioCollector {
      onStreamFinished: root.applyOutput(text)
    }
  }

  Timer {
    interval: 3000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: root.sample()
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    labelVisible: false
    text: root.tooltip
    hasVisualContent: !root.sampled || root.hasCpu || root.hasGpu
    fixedWidth: root.vertical ? -1 : row.implicitWidth + scaledHorizontalMargin * 2
    fixedHeight: root.vertical ? Math.round(2 * (Style.font.caption + 3)) : -1
    horizontalMargin: 8.5
    verticalPadding: 8.75
    tooltipText: root.tooltip

    onPressed: function(mouseButton) {
      if (mouseButton === Qt.LeftButton && root.bar)
        root.bar.run("omarchy-launch-or-focus-tui btop")
    }

    Row {
      id: row
      visible: !root.vertical
      anchors.centerIn: parent
      spacing: Style.spaceReal(5)

      Text {
        text: "\uf2db" // nf-fa-microchip
        color: button.foreground
        opacity: 0.65
        font.family: button.fontFamily
        font.pixelSize: Style.font.caption
        renderType: Text.NativeRendering
        anchors.verticalCenter: parent.verticalCenter
      }

      Text {
        text: root.hasCpu ? root.cpuTemp + "°" : "--°"
        color: root.tempColor(root.cpuTemp)
        opacity: root.hasCpu ? 1 : 0.5
        font.family: button.fontFamily
        font.pixelSize: Style.font.bodySmall
        renderType: Text.NativeRendering
        anchors.verticalCenter: parent.verticalCenter
      }

      Text {
        visible: root.hasGpu
        text: "󰢮" // nf-md-expansion_card
        color: button.foreground
        opacity: 0.65
        font.family: button.fontFamily
        font.pixelSize: Style.font.caption
        renderType: Text.NativeRendering
        anchors.verticalCenter: parent.verticalCenter
      }

      Text {
        visible: root.hasGpu
        text: root.gpuTemp + "°"
        color: root.tempColor(root.gpuTemp)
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
        text: root.hasCpu ? root.cpuTemp + "°" : "--°"
        color: root.tempColor(root.cpuTemp)
        opacity: root.hasCpu ? 1 : 0.5
        font.family: button.fontFamily
        font.pixelSize: Style.font.caption
        renderType: Text.NativeRendering
        anchors.horizontalCenter: parent.horizontalCenter
      }

      Text {
        visible: root.hasGpu
        text: root.gpuTemp + "°"
        color: root.tempColor(root.gpuTemp)
        font.family: button.fontFamily
        font.pixelSize: Style.font.caption
        renderType: Text.NativeRendering
        anchors.horizontalCenter: parent.horizontalCenter
      }
    }
  }
}
