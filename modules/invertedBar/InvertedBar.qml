import Quickshell
import QtQuick
import "wallpaperSwitcher"
import "../.."

PanelWindow {
    id: invertedBarWindow

    anchors {
        bottom: true
        left: true
        right: true
    }

    implicitHeight: 4
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    Item{
        id: bottomTriggerZone
        height: parent.height
        width: 240
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom

        //Bottom Indicator
        // Rectangle {
        //     anchors.horizontalCenter: parent.horizontalCenter
        //     anchors.bottom: parent.bottom
        //     width: 84
        //     height: 2
        //     radius: 1
        //     color: Qt.alpha(Theme.invArrowshapeCol, 0.55)
        // }

        PaperSwapper{}
    }
}