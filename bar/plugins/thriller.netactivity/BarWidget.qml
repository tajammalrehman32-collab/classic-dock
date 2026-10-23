import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui

// Live download and upload rates from the default-route network interface.
BarWidget {
  id: root

  property double rxBytes: -1
  property double txBytes: -1
  property double previousRx: -1
  property double previousTx: -1
  property double downloadRate: 0
  property double uploadRate: 0
  property double previousSampleTime: 0
  property string interfaceName: ""
  property bool sampled: false

  readonly property string scriptPath: decodeURIComponent(
    Qt.resolvedUrl("rates.sh").toString().replace(/^file:\/\//, ""))
  readonly property string tooltip: "↓ " + root.formatRate(root.downloadRate) +
    " download  ·  ↑ " + root.formatRate(root.uploadRate) + " upload" +
    (root.interfaceName ? "\n" + root.interfaceName : "")

  function formatRate(bytesPerSecond) {
    if (!root.sampled) return "--"
    var value = Math.max(0, bytesPerSecond)
    if (value < 1000 * 1000) return Math.round(value / 1000) + " KB/s"
    return Math.round(value / (1000 * 1000)) + " MB/s"
  }

  function applyOutput(output) {
    var text = String(output || "").trim()
    if (text === "") return
    try {
      var values = JSON.parse(text)
      var nextRx = Number(values.rx)
      var nextTx = Number(values.tx)
      var now = Date.now()
      if (nextRx >= 0 && nextTx >= 0) {
        if (root.previousRx >= 0 && root.previousTx >= 0 && root.previousSampleTime > 0) {
          var elapsed = Math.max(0.001, (now - root.previousSampleTime) / 1000)
          root.downloadRate = Math.max(0, nextRx - root.previousRx) / elapsed
          root.uploadRate = Math.max(0, nextTx - root.previousTx) / elapsed
        }
        root.previousRx = nextRx
        root.previousTx = nextTx
        root.previousSampleTime = now
        root.rxBytes = nextRx
        root.txBytes = nextTx
        root.interfaceName = String(values.interface || "")
        root.sampled = true
      } else {
        root.previousRx = -1
        root.previousTx = -1
        root.previousSampleTime = 0
        root.downloadRate = 0
        root.uploadRate = 0
        root.sampled = false
        root.interfaceName = ""
      }
    } catch (error) {
      // Keep the last valid rates when a sample is malformed.
    }
  }

  function sample() {
    if (!sampler.running) sampler.running = true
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
    interval: 1000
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
    tooltipText: root.tooltip
    hasVisualContent: true
    fixedWidth: root.vertical ? -1 : row.implicitWidth + scaledHorizontalMargin * 2
    fixedHeight: root.vertical ? Math.round(2 * (Style.font.caption + 3)) : -1
    horizontalMargin: 8.5
    verticalPadding: 8.75

    Row {
      id: row
      visible: !root.vertical
      anchors.centerIn: parent
      spacing: Style.spaceReal(5)

      Text {
        text: "↓"
        color: button.foreground
        opacity: 0.65
        font.family: button.fontFamily
        font.pixelSize: Style.font.caption
        renderType: Text.NativeRendering
        anchors.verticalCenter: parent.verticalCenter
      }

      Text {
        text: root.formatRate(root.downloadRate)
        color: button.foreground
        font.family: button.fontFamily
        font.pixelSize: Style.font.bodySmall
        renderType: Text.NativeRendering
        anchors.verticalCenter: parent.verticalCenter
      }

      Text {
        text: "↑"
        color: button.foreground
        opacity: 0.65
        font.family: button.fontFamily
        font.pixelSize: Style.font.caption
        renderType: Text.NativeRendering
        anchors.verticalCenter: parent.verticalCenter
      }

      Text {
        text: root.formatRate(root.uploadRate)
        color: button.foreground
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
        text: "↓" + root.formatRate(root.downloadRate)
        color: button.foreground
        font.family: button.fontFamily
        font.pixelSize: Style.font.caption
        renderType: Text.NativeRendering
        anchors.horizontalCenter: parent.horizontalCenter
      }

      Text {
        text: "↑" + root.formatRate(root.uploadRate)
        color: button.foreground
        font.family: button.fontFamily
        font.pixelSize: Style.font.caption
        renderType: Text.NativeRendering
        anchors.horizontalCenter: parent.horizontalCenter
      }
    }
  }
}
