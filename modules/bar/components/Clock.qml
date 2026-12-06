import QtQuick
import Quickshell
import "../../.."

ArrowShape {
    id: clockRoot
    height: parent ? parent.height : 28
    width: Math.round(clkRow.implicitWidth + leftInset + rightInset + 6)
    arrowLeft: 0
    arrowRight: 1
    hovered: clkMouse.containsMouse

    property bool showSeconds: false

    Behavior on width {
        NumberAnimation { duration: 220; easing.type: Easing.OutQuint }
    }

    SystemClock {
        id: clock
        precision: clockRoot.showSeconds ? SystemClock.Seconds : SystemClock.Minutes
    }

    Row {
        id: clkRow
        anchors.centerIn: parent
        spacing: 7

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: Qt.formatDateTime(clock.date, "ddd, dd MMM").toUpperCase()
            color: Qt.alpha(Theme.clocktextCol, 0.72)
            font.family: Theme.clkFont
            font.pixelSize: 11
            font.weight: Font.Bold
            font.letterSpacing: 0.4
        }

        Rectangle {
            width: 1
            height: 11
            anchors.verticalCenter: parent.verticalCenter
            color: Qt.alpha(Theme.flakeAccentCol, 0.45)
        }

        Text {
            id: clkText
            anchors.verticalCenter: parent.verticalCenter
            text: Qt.formatDateTime(clock.date, clockRoot.showSeconds ? "HH:mm:ss" : "HH:mm")
            color: Theme.clocktextCol
            font.family: Theme.clkFont
            font.weight: Font.Black
            font.pixelSize: 13
            font.letterSpacing: 0.3
        }
    }

    MouseArea {
        id: clkMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: clockRoot.showSeconds = !clockRoot.showSeconds
    }
}