import Quickshell
import QtQuick
import "components"
import "notifications"
import "../.."
import "powerMenu"
import "myyy"

PanelWindow {
    id: statusBar
    property bool visibility: false
    readonly property int barBottomY: implicitHeight

    anchors {
        top: true
        left: true
        right: true
    }

    implicitHeight: 34
    color: "transparent"

    Component.onCompleted: visibility = true

    Flake {
        id: dynamicFlake
    }

    //Slide
    Rectangle {
        id: barSurface
        anchors.fill: parent
        color: 'transparent'

        transform: Translate {
            y: statusBar.visibility ? 0 : -statusBar.implicitHeight
            Behavior on y {
                NumberAnimation {
                    duration: 280
                    easing.type: Easing.OutQuint
                }
            }
        }

        //Left
        ArrowShape {
            id: leftWingContainer
            anchors.left: parent.left
            anchors.leftMargin: 3
            anchors.verticalCenter: parent.verticalCenter
            height: 30
            width: Math.round(leftWing.width + 12)
            boxColor: Theme.barBgCmp !== undefined ? Theme.barBgCmp : "#f20d0d0f"
            borderColor: Qt.alpha(Theme.arrowborderCol, 0.45)
            cornerRadius: 7
            arrowDepth: 9
            arrowLeft: 0
            arrowRight: 1
        }

        Row {
            id: leftWing
            anchors.left: parent.left
            anchors.leftMargin: 9
            anchors.verticalCenter: parent.verticalCenter
            height: 24
            spacing: -3

            Clock {
                height: parent.height
            }

            WorkSpaces {
                height: parent.height
            }
        }

        //Center
        ArrowShape {
            id: centerCrownContainer
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            height: 30
            width: Math.round(centerCrown.width + 14)
            boxColor: Theme.barBgCmp !== undefined ? Theme.barBgCmp : "#f20d0d0f"
            borderColor: Qt.alpha(Theme.arrowborderCol, 0.45)
            cornerRadius: 7
            arrowDepth: 9
            arrowLeft: -1
            arrowRight: 1
        }

        Row {
            id: centerCrown
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            height: 24
            spacing: -3

            Cpu {
                id: cpuStats
                height: parent.height
            }

            Bluetooth {
                id: btMain
                height: parent.height
            }

            Mpris {
                id: mpris
                height: parent.height
            }

            InternetConns {
                id: networkMain
                height: parent.height
            }

            Battery {
                id: batteryStats
                height: parent.height
            }
        }

        //Right
        ArrowShape {
            id: rightWingContainer
            anchors.right: parent.right
            anchors.rightMargin: 3
            anchors.verticalCenter: parent.verticalCenter
            height: 30
            width: Math.round(rightWing.width + 12)
            boxColor: Theme.barBgCmp !== undefined ? Theme.barBgCmp : "#f20d0d0f"
            borderColor: Qt.alpha(Theme.arrowborderCol, 0.45)
            cornerRadius: 7
            arrowDepth: 9
            arrowLeft: -1
            arrowRight: 0
        }

        Row {
            id: rightWing
            anchors.right: parent.right
            anchors.rightMargin: 9
            anchors.verticalCenter: parent.verticalCenter
            height: 24
            spacing: -3

            PulseWire {
                id: pulsewire
                height: parent.height
            }

            Tray {
                id: systemTray
                height: parent.height
            }
        }
    }

    Rectangle {
        id: notifAnchor
        height: parent.height
        width: 8
        anchors.right: parent.right
        anchors.top: parent.top
        color: "transparent"
        Notif {}
    }

    Rectangle {
        id: powerMenuAnchor
        height: parent.height
        width: 8
        anchors.left: parent.left
        anchors.top: parent.top
        color: "transparent"
        PowerMenu {}
    }
}