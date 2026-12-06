import Quickshell
import QtQuick
import Quickshell.Io
import "../../.."
import "../myyy"

ArrowShape {
    id: root
    height: parent ? parent.height : 28
    width: Math.round(cpuRow.implicitWidth + leftInset + rightInset + 4)
    arrowLeft: -1
    arrowRight: -1
    hovered: cpuMouse.containsMouse

    property real cpuRatio: 0.0
    property int tempValue: 0
    property string usageText: "0%"
    property string tempText: "--°C"
    property var lastCpuIdle: 0
    property var lastCpuTotal: 0

    fillProgress: cpuRatio
    fillProgressColor: cpuRatio > 0.80 ? Theme.flakeErrorCol : Theme.invArrowshapeCol

    Behavior on width {
        NumberAnimation { duration: 200; easing.type: Easing.OutQuint }
    }

    MouseArea {
        id: cpuMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: dynamicFlake.openModule("stats")
    }

    Process {
        id: cpuUsage
        command: ["head", "-n", "1", "/proc/stat"]
        stdout: SplitParser {
            onRead: data => {
                if (!data) return;
                let parts = data.trim().split(/\s+/);
                let user = parseInt(parts[1]) || 0;
                let nice = parseInt(parts[2]) || 0;
                let system = parseInt(parts[3]) || 0;
                let idle = parseInt(parts[4]) || 0;
                let iowait = parseInt(parts[5]) || 0;
                let irq = parseInt(parts[6]) || 0;
                let softirq = parseInt(parts[7]) || 0;

                let total = user + nice + system + idle + iowait + irq + softirq;
                let idleTime = idle + iowait;

                if (root.lastCpuTotal > 0) {
                    let totalDiff = total - root.lastCpuTotal;
                    let idleDiff = idleTime - root.lastCpuIdle;
                    if (totalDiff > 0) {
                        let ratio = Math.max(0, Math.min(1, (totalDiff - idleDiff) / totalDiff));
                        root.cpuRatio = ratio;
                        root.usageText = Math.round(ratio * 100) + "%";
                    }
                }
                root.lastCpuTotal = total;
                root.lastCpuIdle = idleTime;
            }
        }
    }

    Process {
        id: cpuTemp
        command: ["bash", "-c", "/usr/bin/sensors 2>/dev/null | grep -A 2 'acpitz' | awk '/temp1/ {print $2}' | tr -d '+' | head -n 1"]
        stdout: SplitParser {
            onRead: data => {
                if (data && data.trim() !== "") {
                    root.tempText = data.trim();
                    root.tempValue = parseInt(data.trim()) || 0;
                }
            }
        }
    }

    Component.onCompleted: {
        cpuUsage.running = true;
        cpuTemp.running = true;
    }

    Timer {
        interval: 2500
        running: true
        repeat: true
        onTriggered: {
            cpuUsage.running = true;
            cpuTemp.running = true;
        }
    }

    Row {
        id: cpuRow
        spacing: 7
        anchors.centerIn: parent

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.usageText
            font.pixelSize: 12
            font.weight: Font.Black
            font.letterSpacing: 0.2
            color: root.cpuRatio > 0.80 ? Theme.flakeErrorCol : Theme.cpuUsagetextCol
            font.family: Theme.cpuFont
        }

        Rectangle {
            width: 1
            height: 11
            anchors.verticalCenter: parent.verticalCenter
            color: Qt.alpha(Theme.flakeAccentCol, 0.4)
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.tempText
            font.pixelSize: 12
            font.weight: Font.DemiBold
            color: root.tempValue >= 80 ? Theme.flakeErrorCol : Qt.alpha(Theme.cpuTemptextcol, 0.85)
            font.family: Theme.cpuFont
        }
    }
}