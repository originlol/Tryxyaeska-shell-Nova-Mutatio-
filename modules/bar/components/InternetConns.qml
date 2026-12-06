import Quickshell
import QtQuick
import Quickshell.Networking
import Quickshell.Widgets
import Quickshell.Io
import Quickshell.Services.SystemTray
import "../../.."
import "../myyy"

Item {
    id: networkMain
    height: parent ? parent.height : 28
    width: mainButton.width

    readonly property bool hasWired: Networking.devices
        ? Networking.devices.values.filter(d => d.type === DeviceType.Wired && d.connected).length > 0
        : false

    property string currentWifiName: {
        let wifiAdapter = Networking.devices ? Networking.devices.values.find(d => d.type === DeviceType.Wifi) : null;
        if (!wifiAdapter || !wifiAdapter.networks) return "";
        let activeNet = wifiAdapter.networks.values.find(n => n.connected === true);
        return activeNet ? activeNet.name : "";
    }

    function getWifiStrength(networkName) {
        let wifiAdapter = Networking.devices ? Networking.devices.values.find(d => d.type === DeviceType.Wifi) : null;
        if (!wifiAdapter || !wifiAdapter.networks) return 0;
        let targetNet = wifiAdapter.networks.values.find(n => n.name === networkName);
        return targetNet ? targetNet.signalStrength : 0;
    }

    readonly property string statusLabel: hasWired
        ? "ETH"
        : (Networking.wifiEnabled && currentWifiName !== "" ? currentWifiName : "")

    ArrowShape {
        id: mainButton
        height: parent.height
        width: Math.round(netContentRow.implicitWidth + leftInset + rightInset + 2)
        arrowLeft: 1
        arrowRight: 1
        hovered: netMouse.containsMouse || myPopup.isOpen
        fillProgress: (networkMain.hasWired || networkMain.currentWifiName !== "") ? 1.0 : 0.0
        fillProgressColor: Theme.invArrowshapeCol

        Behavior on width {
            NumberAnimation { duration: 220; easing.type: Easing.OutQuint }
        }

        Row {
            id: netContentRow
            anchors.centerIn: parent
            spacing: 6

            Image {
                anchors.verticalCenter: parent.verticalCenter
                width: 16
                height: 16
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
                antialiasing: true
                source: {
                    if (networkMain.hasWired) return "svgs/network/wired.svg";
                    if (!Networking.wifiEnabled) return "svgs/network/wifiOff.svg";
                    let sig = networkMain.getWifiStrength(networkMain.currentWifiName) * 100;
                    if (sig >= 75) return "svgs/network/wifi (4).svg";
                    if (sig >= 50) return "svgs/network/wifi (3).svg";
                    if (sig >= 25) return "svgs/network/wifi (2).svg";
                    if (sig > 0) return "svgs/network/wifi (1).svg";
                    return "svgs/network/disconnected.svg";
                }
            }

            Text {
                visible: networkMain.statusLabel !== ""
                anchors.verticalCenter: parent.verticalCenter
                text: networkMain.statusLabel
                color: Theme.flakePrimaryTextCol
                font.family: Theme.intFont
                font.pixelSize: 12
                font.weight: Font.Bold
                font.letterSpacing: 0.2
                elide: Text.ElideRight
                width: Math.min(implicitWidth, 90)
            }
        }

        MouseArea {
            id: netMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.AllButtons

            onClicked: (mouse) => {
                if (mouse.button === Qt.RightButton) {
                    if (myPopup.isOpen) myPopup.close();
                    dynamicFlake.openModule("network");
                } else if (mouse.button === Qt.LeftButton) {
                    myPopup.toggle();
                }
            }
        }
    }

    Timer {
        interval: 150
        running: myPopup.isOpen && !netMouse.containsMouse && !myPopup.isHovered
        onTriggered: myPopup.close()
    }

    AnimatedPopup {
        id: myPopup
        anchorItem: mainButton
        parentWindow: statusBar
        popupWidth: 500
        popupHeight: 300
        menuGap: -2
        anmtSrc: Theme.intpopupbackground
        blurEnabled: Theme.intblurEnabled
        blur: Theme.intblur
        blurMax: Theme.intblurmax
        contrast: Theme.intcontrast
        saturation: Theme.intsaturation
        imgOpac: Theme.intimageopacity
        brightness: Theme.intbrightness
        colorization: Theme.intcolorization
        colorizationColor: Theme.invArrowshapeCol

        Process {
            id: osCommand
            property string cmd: ""
            command: ["bash", "-c", cmd]
        }

        Row {
            id: mainRow
            anchors.fill: parent
            anchors.margins: 15
            spacing: 20

            Column {
                id: menuLayout
                width: 210
                spacing: 4

                Row {
                    id: row1
                    width: parent.width
                    spacing: 30

                    Rectangle {
                        width: 50; height: 50; color: "transparent"; radius: 5;

                        Image {
                            anchors.centerIn: parent; width: 28; height: 28; fillMode: Image.PreserveAspectFit; smooth: true; mipmap: true; antialiasing: true;
                            source: "svgs/network/wifi (4).svg"
                            opacity: (Networking.wifiEnabled) ? btn1.containsMouse ? 1 : 0.7 : 0
                            Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }
                        }
                        Image {
                            anchors.centerIn: parent; width: 28; height: 28; fillMode: Image.PreserveAspectFit; smooth: true; mipmap: true; antialiasing: true;
                            source: "svgs/network/wifiOff.svg"
                            opacity: (Networking.wifiEnabled) ? 0 : btn1.containsMouse ? 1 : 0.7
                            Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }
                        }

                        MouseArea {
                            id: btn1
                            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                osCommand.cmd = "nmcli radio wifi | grep -q 'enabled' && nmcli radio wifi off || nmcli radio wifi on"
                                osCommand.running = true
                            }
                        }
                    }

                    Rectangle {
                        id: netContainer
                        width: 50; height: 50; color: "transparent"; radius: 5
                        property bool isNetOn: Networking.wifi ? Networking.wifiEnabled : true

                        Image {
                            anchors.centerIn: parent; width: 28; height: 28; fillMode: Image.PreserveAspectFit; smooth: true; mipmap: true; antialiasing: true;
                            source: "svgs/network/networkOn.svg"
                            opacity: netContainer.isNetOn ? btn2.containsMouse ? 1 : 0.7 : 0
                            Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }
                        }

                        Image {
                            anchors.centerIn: parent; width: 28; height: 28; fillMode: Image.PreserveAspectFit; smooth: true; mipmap: true; antialiasing: true;
                            source: "svgs/network/networkOff.svg"
                            opacity: netContainer.isNetOn ? 0 : btn2.containsMouse ? 1 : 0.7
                            Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }
                        }

                        MouseArea {
                            id: btn2; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                netContainer.isNetOn = !netContainer.isNetOn
                                osCommand.cmd = "nmcli networking | grep -q 'enabled' && nmcli networking off || nmcli networking on"
                                osCommand.running = true
                            }
                        }
                    }

                    Rectangle {
                        width: 50; height: 50; color: "transparent"; radius: 5
                        Image {
                            anchors.centerIn: parent; width: 24; height: 24; smooth: true; mipmap: true; antialiasing: true; fillMode: Image.PreserveAspectFit; source: "svgs/network/edit.svg"
                            opacity: btn3.containsMouse ? 1 : 0.7
                            Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }
                        }
                        MouseArea {
                            id: btn3; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { osCommand.cmd = "nm-connection-editor"; osCommand.running = true; myPopup.toggle() }
                        }
                    }
                }

                Item { width: 1; height: 1 }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    height: 1
                    width: 190
                    color: '#5a5b65'
                }

                Item { width: 1; height: 1 }

                Row {
                    id: row2
                    width: parent.width
                    spacing: 30

                    Rectangle {
                        width: 50; height: 50; color: "transparent"; radius: 5;
                        Image {
                            anchors.centerIn: parent; width: 28; height: 28; fillMode: Image.PreserveAspectFit; smooth: true; mipmap: true; antialiasing: true; source: "svgs/network/info.svg"
                            opacity: btn5.containsMouse ? 1 : 0.7
                            Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }
                        }
                        MouseArea {
                            id: btn5; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { osCommand.cmd = "nm-connection-editor"; osCommand.running = true; myPopup.toggle() }
                        }
                    }

                    Rectangle {
                        width: 50; height: 50; color: "transparent"; radius: 5
                        Image {
                            anchors.centerIn: parent; width: 28; height: 28; smooth: true; mipmap: true; antialiasing: true; fillMode: Image.PreserveAspectFit; source: "svgs/network/hidden.svg"
                            opacity: btn6.containsMouse ? 1 : 0.7
                            Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }
                        }
                        MouseArea {
                            id: btn6; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { osCommand.cmd = "nm-connection-editor -c -t 802-11-wireless"; osCommand.running = true; myPopup.toggle() }
                        }
                    }

                    Rectangle {
                        width: 50; height: 50; color: "transparent"; radius: 5
                        Image {
                            anchors.centerIn: parent; width: 28; height: 28; smooth: true; mipmap: true; antialiasing: true; fillMode: Image.PreserveAspectFit; source: "svgs/network/create.svg"
                            opacity: btn7.containsMouse ? 1 : 0.7
                            Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }
                        }
                        MouseArea {
                            id: btn7; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { osCommand.cmd = "nm-connection-editor -c -t 802-11-wireless"; osCommand.running = true; myPopup.toggle() }
                        }
                    }
                }

                Item { width: 1; height: 1 }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    height: 1
                    width: 190
                    color: '#5a5b65'
                }

                Item { width: 1; height: 1 }

                Column {
                    id: wiredSpace
                    width: parent.width
                    spacing: 10

                    Rectangle {
                        width: parent.width
                        height: 30
                        color: "transparent"

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 5
                            font.pixelSize: 14
                            font.bold: true
                            font.family: Theme.intFont
                            color: "#a6adc8"
                            text: "Wired/ Ethernet Networks:"
                        }
                    }

                    Column {
                        width: parent.width
                        spacing: 10
                        property var wiredDevices: Networking.devices ? Networking.devices.values.filter(d => d.type === DeviceType.Wired).sort((a, b) => b.connected - a.connected) : []

                        Repeater {
                            model: parent.wiredDevices

                            delegate: Row {
                                width: parent.width
                                spacing: 10
                                anchors.left: parent.left
                                anchors.leftMargin: 5

                                Image {
                                    source: "svgs/network/ethernet.svg"
                                    width: 20
                                    height: 20
                                    anchors.verticalCenter: parent.verticalCenter
                                    opacity: modelData.connected ? 1.0 : 0.4
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.name
                                    font.pixelSize: 14
                                    font.bold: true
                                    font.family: Theme.intFont
                                    color: modelData.connected ? '#57c84f' : '#8b8b8b'
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                height: parent.height
                width: 1
                color: '#5a5b65'
            }

            Column {
                id: wifiMenuColumn
                height: parent.height
                width: parent.width - menuLayout.width - 1 - (mainRow.spacing * 2)
                spacing: 5

                property var wifiAdapter: Networking.devices ? Networking.devices.values.find(d => d.type === DeviceType.Wifi) : null

                Rectangle {
                    width: parent.width; height: 24; color: "transparent"; radius: 5;
                    Text { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 18; font.bold: true; font.family: Theme.intFont; padding: 5; color: "white"; text: "Wi-Fi"; }
                }

                Rectangle {
                    width: parent.width; height: 30; color: "transparent"; radius: 5;
                    Text { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 14; font.bold: true; font.family: Theme.intFont; padding: 5; color: "#a6adc8"; text: "Current"; }
                }

                Rectangle {
                    width: parent.width; height: 35; color: "transparent"; radius: 5;

                    Text {
                        anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 14; font.bold: true; font.family: Theme.intFont; padding: 5; color: "#f38ba8";
                        text: "Disconnected"
                        visible: connectedRepeater.count === 0
                    }

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left; anchors.leftMargin: 5

                        Repeater {
                            id: connectedRepeater
                            model: wifiMenuColumn.wifiAdapter ? wifiMenuColumn.wifiAdapter.networks : null

                            delegate: Row {
                                spacing: 10
                                visible: modelData.connected === true

                                Image {
                                    source: "svgs/network/wifi (4).svg"
                                    width: 16; height: 16; anchors.verticalCenter: parent.verticalCenter
                                }
                                Text {
                                    text: modelData.name ? modelData.name : "Connected"
                                    font.pixelSize: 14; font.bold: true; font.family: Theme.intFont; color: "#a6e3a1"; anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                        }
                    }
                }

                Rectangle { width: parent.width; height: 1; color: "#5a5b65" }

                Rectangle {
                    id: scanContainer
                    width: parent.width; height: 35; radius: 5;
                    color: "transparent"

                    property bool isScanning: false

                    Text {
                        anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 5;
                        font.pixelSize: 14; font.bold: true; font.family: Theme.intFont;
                        color: scanMouse.containsMouse ? "#FFFFFF" : "#a6adc8";
                        text: scanContainer.isScanning ? "Available Networks (SCNG)" : "Available Networks (RSCN)"
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }

                    Connections {
                        target: myPopup
                        function onIsOpenChanged() {
                            if (myPopup.isOpen === true) {
                                if (!scanContainer.isScanning && Networking.wifiEnabled) {
                                    scanContainer.isScanning = true;
                                    osCommand.cmd = "nmcli device wifi rescan";
                                    osCommand.running = true;
                                    scanTimer.start();
                                }
                            }
                        }
                    }

                    MouseArea {
                        id: scanMouse
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (!scanContainer.isScanning) {
                                scanContainer.isScanning = true;
                                osCommand.cmd = "nmcli device wifi rescan";
                                osCommand.running = true;
                                scanTimer.start();
                            }
                        }
                    }

                    Timer { id: scanTimer; interval: 5000; onTriggered: scanContainer.isScanning = false }
                }

                Flickable {
                    width: parent.width
                    height: parent.height - 140
                    contentHeight: availColumn.height
                    clip: true

                    QsMenuOpener {
                        id: netWorkMainTray
                        menu: {
                            let item = SystemTray.items ? SystemTray.items.values.find(x => x.title === "Network") : null;
                            return item ? item.menu : null;
                        }
                    }
                    QsMenuOpener {
                        id: avlConnsMain
                        menu: {
                            if (!netWorkMainTray.children) return null;
                            return netWorkMainTray.children.values.find(x => x.text === "Available networks") || null;
                        }
                    }

                    Column {
                        id: availColumn
                        width: parent.width
                        spacing: 2

                        Repeater {
                            model: avlConnsMain.children ? avlConnsMain.children.values : []
                            delegate: Rectangle {
                                width: parent.width; height: 35; radius: 5;
                                color: "transparent"
                                property bool isReady: false
                                Component.onCompleted: isReady = true
                                opacity: (myPopup.isOpen && isReady) ? 1 : 0
                                Behavior on opacity {
                                    NumberAnimation { duration: 600; easing.type: Easing.OutQuad }
                                }

                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left; anchors.leftMargin: 5; spacing: 10

                                    Image {
                                        width: 16; height: 16; anchors.verticalCenter: parent.verticalCenter
                                        opacity: avlNetworkMouse.containsMouse ? 1 : 0.7
                                        Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }
                                        source: {
                                            if (!Networking.wifiEnabled) return "svgs/network/wifiOff.svg";
                                            let sig = networkMain.getWifiStrength(modelData.text) * 100;
                                            if (sig >= 75) return "svgs/network/wifi (4).svg";
                                            if (sig >= 50) return "svgs/network/wifi (3).svg";
                                            if (sig >= 25) return "svgs/network/wifi (2).svg";
                                            return "svgs/network/wifi (1).svg";
                                        }
                                    }
                                    Text {
                                        font.pixelSize: 14; font.bold: false; font.family: Theme.intFont; color: avlNetworkMouse.containsMouse ? "#FFFFFF" : "#a6adc8"; anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.text
                                        Behavior on color { ColorAnimation { duration: 150 } }
                                    }
                                }
                                MouseArea {
                                    id: avlNetworkMouse
                                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: modelData.triggered()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}