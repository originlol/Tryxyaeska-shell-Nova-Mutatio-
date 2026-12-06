import QtQuick
import Quickshell
import Quickshell.Hyprland
import "../../.."

ArrowShape {
    id: workspaceArrow
    height: parent ? parent.height : 28
    arrowLeft: 1
    arrowRight: 1
    hovered: workspaceArrowCursor.containsMouse

    width: Math.round(Math.max(96, wsRow.implicitWidth + leftInset + rightInset + 6))

    Behavior on width {
        NumberAnimation { duration: 220; easing.type: Easing.OutExpo }
    }

    MouseArea {
        id: workspaceArrowCursor
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
    }

    Row {
        id: wsRow
        anchors.centerIn: parent
        spacing: 6
        height: parent.height

        Repeater {
            model: Hyprland.workspaces.values.filter(x => !x.name.startsWith("special:"))

            delegate: Item {
                id: wsDelegate
                width: modelData.active ? 30 : 18
                height: 16
                anchors.verticalCenter: parent.verticalCenter

                Behavior on width {
                    NumberAnimation { duration: 180; easing.type: Easing.OutBack }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: 4
                    color: modelData.active
                        ? Theme.invArrowshapeCol
                        : (mainCursor.containsMouse ? Qt.alpha(Theme.invArrowshapeCol, 0.35) : Qt.alpha(Theme.flakePrimaryTextCol, 0.14))
                    border.width: 1
                    border.color: modelData.active
                        ? Theme.invArrowshapeCol
                        : Qt.alpha(Theme.flakeAccentCol, mainCursor.containsMouse ? 0.8 : 0.25)

                    Behavior on color {
                        ColorAnimation { duration: 160; easing.type: Easing.OutCubic }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: modelData.name
                        color: modelData.active ? Theme.flakeOnAccentTextCol : Theme.flakePrimaryTextCol
                        font.pixelSize: 10
                        font.weight: modelData.active ? Font.Black : Font.Bold
                        font.family: Theme.workspaceFontFamily
                    }
                }

                MouseArea {
                    id: mainCursor
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor

                    onClicked: {
                        Hyprland.dispatch("hl.dsp.focus({ workspace = \"" + modelData.name + "\" })")
                    }
                }
            }
        }
    }
}