import Quickshell
import Quickshell.Wayland
import Quickshell.Bluetooth
import Quickshell.Widgets
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "../../.."

PanelWindow {
    id: flakeWindow
    WlrLayershell.namespace: "dynamic-flake"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    margins {
        top: statusBar.barBottomY
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    exclusionMode: ExclusionMode.Ignore
    visible: false
    color: "transparent"

    //capture mouse cursor
    mask: Region {
        item: flakeWindow.currModule === "stats" ? mainFlakeWrapper : emptyMask
        intersection: flakeWindow.currModule === "stats" ? Intersection.Combine : Intersection.Xor
    }

    Item {
        id: emptyMask
        width: 0
        height: 0
    }

    Shortcut {
        sequence: "Escape"
        context: Qt.WindowShortcut
        enabled: flakeWindow.visible
        onActivated: flakeWindow.closeFlake()
    }

    property string currModule: ""
    property bool isClosing: false
    property bool quit: true

    readonly property var moduleSpecs: ({
        "bluetooth": { width: 640, height: 320 },
        "network":   { width: 640, height: 320 },
        "mpris":     { width: 720, height: 420 },
        "stats":     { width: 640, height: 305 },
        "pulse":     { width: 720, height: 320 }
    })

    readonly property var activeModuleSpecs: {
        if (currModule === "network") {
            return { width: flakeConnsCurr.desiredWidth, height: flakeConnsCurr.desiredHeight }
        }
        if (currModule === "bluetooth") {
            return { width: flakeToothCurr.desiredWidth, height: flakeToothCurr.desiredHeight }
        }
        if (currModule === "stats") {
            return { width: flakeStatsCurr.desiredWidth, height: flakeStatsCurr.desiredHeight }
        }
        return moduleSpecs[currModule] || { width: 640, height: 320 }
    }

    function closeFlake() {
        if (!visible || isClosing) return;
        isClosing = true;
        flakeToothCurr.exitStatus = true;
        flakeConnsCurr.exitStatus = true;
        flakeStatsCurr.exitStatus = true;
        flakeWindow.quit = true;
        closeTimer.start();
    }

    function openModule(mod) {
        if (visible && !isClosing && currModule === mod) {
            closeFlake();
        } else {
            closeTimer.stop();
            isClosing = false;
            currModule = mod;
            visible = true;
            flakeToothCurr.exitStatus = (mod !== "bluetooth");
            flakeConnsCurr.exitStatus = (mod !== "network");
            flakeStatsCurr.exitStatus = (mod !== "stats");
        }
    }

    Timer {
        id: closeTimer
        interval: 180
        onTriggered: {
            flakeWindow.visible = false
            flakeWindow.isClosing = false
            currModule = ""
            flakeToothCurr.exitStatus = true
            flakeConnsCurr.exitStatus = true
            flakeStatsCurr.exitStatus = true
            flakeWindow.quit = true
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: flakeWindow.visible && flakeWindow.currModule !== "stats"
        acceptedButtons: Qt.AllButtons
        onClicked: flakeWindow.closeFlake()
    }

    Item {
        id: mainFlakeWrapper

        width: activeModuleSpecs.width
        height: activeModuleSpecs.height

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top

        readonly property bool shown: flakeWindow.visible && !flakeWindow.isClosing

        opacity: shown ? 1.0 : 0.0
        scale: shown ? 1.0 : 0.96
        transformOrigin: Item.Top

        transform: Translate {
            y: mainFlakeWrapper.shown ? 0 : -24
            Behavior on y {
                NumberAnimation { duration: 220; easing.type: Easing.OutQuint }
            }
        }

        Behavior on opacity {
            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }

        Behavior on scale {
            NumberAnimation { duration: 220; easing.type: Easing.OutQuint }
        }

        Behavior on width {
            NumberAnimation { duration: 220; easing.type: Easing.OutQuint }
        }

        Behavior on height {
            NumberAnimation { duration: 220; easing.type: Easing.OutQuint }
        }

        FlakeTooth {
            id: flakeToothCurr
            visible: flakeWindow.currModule === "bluetooth"
            onVisibleChanged: {
                if (visible) exitStatus = false
            }
            anchors.fill: parent
        }

        FlakeConns {
            id: flakeConnsCurr
            visible: flakeWindow.currModule === "network"
            onVisibleChanged: {
                if (visible) exitStatus = false
            }
            anchors.fill: parent
        }

        FlakeStats {
            id: flakeStatsCurr
            visible: flakeWindow.currModule === "stats"
            onVisibleChanged: {
                if (visible) exitStatus = false
            }
            anchors.fill: parent
        }
    }
}