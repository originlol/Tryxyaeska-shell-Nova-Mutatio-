import Quickshell
import QtQuick
import Quickshell.Services.UPower
import "../../.."
import "../myyy"

ArrowShape {
    id: batRoot
    height: parent ? parent.height : 28
    width: Math.round(batRow.implicitWidth + leftInset + rightInset + 4)
    arrowLeft: 1
    arrowRight: 1
    hovered: batMouse.containsMouse

    readonly property real batPct: UPower.displayDevice ? UPower.displayDevice.percentage : 0
    readonly property bool isCharging: !UPower.onBattery

    fillProgress: batPct
    fillProgressColor: isCharging
        ? Theme.flakeActiveIndicator
        : (batPct <= 0.20 ? Theme.flakeErrorCol : Theme.invArrowshapeCol)

    Behavior on width {
        NumberAnimation { duration: 200; easing.type: Easing.OutQuint }
    }

    Row {
        id: batRow
        anchors.centerIn: parent
        spacing: 6

        Image {
            width: 18
            height: 18
            anchors.verticalCenter: parent.verticalCenter
            antialiasing: true
            mipmap: true
            smooth: true
            rotation: -90
            source: {
                if (batRoot.isCharging) return "svgs/battery/batteryCharging.svg";
                if (batRoot.batPct >= 0.75) return "svgs/battery/batteryFull.svg";
                if (batRoot.batPct >= 0.40) return "svgs/battery/batteryMid.svg";
                if (batRoot.batPct >= 0.15) return "svgs/battery/batteryLow.svg";
                return "svgs/battery/batteryDed.svg";
            }
        }

        Text {
            font.pixelSize: 12
            font.weight: Font.Black
            font.letterSpacing: 0.2
            font.family: Theme.batFont
            color: (!batRoot.isCharging && batRoot.batPct <= 0.20) ? Theme.flakeErrorCol : Theme.battextCol
            text: Math.round(batRoot.batPct * 100) + "%"
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    MouseArea {
        id: batMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: dynamicFlake.openModule("stats")
    }
}