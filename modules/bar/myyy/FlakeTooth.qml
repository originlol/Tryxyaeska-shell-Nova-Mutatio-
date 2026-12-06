import Quickshell
import Quickshell.Wayland
import Quickshell.Bluetooth
import Quickshell.Widgets
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "../../.."

Item{
    id : flakeContainer
    width : parent ? parent.width : 640
    height : parent ? parent.height : 320
    anchors.horizontalCenter : parent.horizontalCenter
    anchors.top : parent.top

    property bool exitStatus : false
    anchors.topMargin : (flakeWindow.visible && !exitStatus) ? 0 : -450

    // bt state
    property bool cliBtPowered : false
    readonly property bool btPowered : (Bluetooth.defaultAdapter && Bluetooth.defaultAdapter.enabled) || cliBtPowered
    readonly property bool btDiscoverable : Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.discoverable : false
    property bool manualScanning : false
    readonly property bool btScanning : (Bluetooth.defaultAdapter && Bluetooth.defaultAdapter.discovering) || manualScanning

    property string connectingAddress : ""
    property string connectingStatusText : ""

    // dialog
    property string activeBtDialog : ""
    property string fileSendTargetMac : ""
    property var adapterDetails : ({ name : "hci0", mac : "N/A", aliasName : "Linux-BT", pairable : "yes" })

    // sizing
    readonly property int desiredWidth :{
        if(activeBtDialog === "send"){
            return 560
        }
        if(activeBtDialog === "manager"){
            return 600
        }
        if(activeBtDialog === "adapters"){
            return 560
        }
        if(activeBtDialog === "services"){
            return 580
        }
        return 640
    }

    readonly property int desiredHeight :{
        if(activeBtDialog === "send"){
            let pillRows = Math.max(1, Math.ceil(pairedDevicesList.length / 3))
            return 190 + (pillRows * 34)
        }
        if(activeBtDialog === "manager"){
            let rowsHeight = Math.max(44, Math.min(220, pairedDevicesList.length * 44))
            return 94 + rowsHeight
        }
        if(activeBtDialog === "adapters"){
            return 255
        }
        if(activeBtDialog === "services"){
            return 245
        }
        return 320
    }

    property string connectedDeviceName :{
        if(!Bluetooth.devices){
            return "No Device Linked"
        }
        let activeDev = [...Bluetooth.devices.values].find(d => d.connected)
        if(!activeDev){
            return "No Device Linked"
        }
        return activeDev.name !== "" ? activeDev.name : activeDev.deviceName
    }

    readonly property var pairedDevicesList : Bluetooth.devices
        ? [...Bluetooth.devices.values].filter(d => d.paired)
        : []

    readonly property var discoverableDevicesList : Bluetooth.devices
        ? [...Bluetooth.devices.values].filter(d => {
            if(d.paired){
                return false
            }
            let displayName = d.name !== "" ? d.name : d.deviceName
            let isMacAddress = /^([0-9A-Fa-f]{2}[:-]){5}([0-9A-Fa-f]{2})$/.test(displayName)
            return !isMacAddress
        })
        : []

    Behavior on anchors.topMargin{
        enabled : flakeContainer.visible
        NumberAnimation{
            duration : 160
            easing.type : Easing.OutCubic
        }
    }

    // bt procs
    Process{
        id : btOsCmd
        property string cmd : ""
        command : ["bash", "-c", cmd]
        onExited : btPowerCheckProc.running = true
    }

    Process{
        id : btPowerCheckProc
        command : ["bash", "-c", "LC_ALL=C bluetoothctl show | grep -q 'Powered: yes' && echo 'ON' || echo 'OFF'"]
        stdout : SplitParser{
            onRead : data => {
                flakeContainer.cliBtPowered = (data.trim() === "ON")
            }
        }
    }

    Process{
        id : adapterInfoProc
        command : ["bash", "-c", "LC_ALL=C bluetoothctl show | tr '\\n' '|'"]
        stdout : SplitParser{
            onRead : data => {
                let raw = data.trim()
                let macM = raw.match(/Controller\s+([0-9A-Fa-f:]+)/)
                let nameM = raw.match(/Name:\s*([^|]+)/)
                let aliasM = raw.match(/Alias:\s*([^|]+)/)
                let pairM = raw.match(/Pairable:\s*([^|]+)/)
                flakeContainer.adapterDetails = {
                    mac : macM ? macM[1] : "N/A",
                    name : nameM ? nameM[1].trim() : "BlueZ Host",
                    aliasName : aliasM ? aliasM[1].trim() : "CachyOS",
                    pairable : pairM ? pairM[1].trim() : "yes"
                }
            }
        }
    }

    Process{
        id : btConnProc
        property string cmd : ""
        command : ["bash", "-c", cmd]
        onExited : (code) => {
            flakeContainer.connectingStatusText = (code === 0) ? "LINKED" : "LINK FAILED"
            btClearStatusTimer.start()
        }
    }

    Timer{
        id : btClearStatusTimer
        interval : 1600
        onTriggered :{
            flakeContainer.connectingAddress = ""
            flakeContainer.connectingStatusText = ""
        }
    }

    Timer{
        id : scanFallbackTimer
        interval : 8000
        onTriggered : flakeContainer.manualScanning = false
    }

    onVisibleChanged :{
        if(visible){
            btPowerCheckProc.running = true
            adapterInfoProc.running = true
        }else{
            activeBtDialog = ""
        }
    }

    function toggleBluetoothPower(){
        if(!flakeContainer.btPowered){
            btOsCmd.cmd = "rfkill unblock bluetooth ; bluetoothctl power on"
            btOsCmd.running = true
            flakeContainer.cliBtPowered = true
            if(Bluetooth.defaultAdapter){
                Bluetooth.defaultAdapter.enabled = true
            }
        }else{
            if(Bluetooth.defaultAdapter){
                Bluetooth.defaultAdapter.enabled = false
            }
            btOsCmd.cmd = "bluetoothctl power off"
            btOsCmd.running = true
            flakeContainer.cliBtPowered = false
        }
    }

    function triggerDeviceAction(dev){
        let addr = dev.address || dev.deviceName || ""
        flakeContainer.connectingAddress = addr
        if(dev.connected){
            flakeContainer.connectingStatusText = "DISCONNECTING..."
            dev.disconnect()
            btClearStatusTimer.start()
        }else{
            flakeContainer.connectingStatusText = "CONNECTING..."
            dev.connect()
            if(addr !== ""){
                btConnProc.cmd = "bluetoothctl connect " + addr
                btConnProc.running = true
            }else{
                btClearStatusTimer.start()
            }
        }
    }

    function resolveBtIcon(iconName){
        if(!iconName || iconName.trim() === ""){
            return ""
        }
        let resolved = Quickshell.iconPath(iconName, true)
        return resolved ? resolved : ""
    }

    MouseArea{
        anchors.fill : parent
        acceptedButtons : Qt.AllButtons
        onClicked : flakeContainer.forceActiveFocus()
    }

    Column{
        anchors.fill : parent
        spacing : 0

        // top line
        Rectangle{
            width : parent.width
            anchors.horizontalCenter : parent.horizontalCenter
            height : 3
            radius : 1
            color : Theme.flakeAccentCol
        }

        FlakeShape{
            width : parent.width
            height : parent.height - 3
            slantOffset : 55
            cornerRadius : 22
            boxColor : Theme.flakeBg
            borderColor : Theme.flakeBorderCol
            borderWidth : 3
            borderBottom : true
            borderLeft : true
            borderRight : true

            // main view
            Row{
                visible : flakeContainer.activeBtDialog === ""
                anchors.fill : parent
                anchors.margins : 18
                anchors.topMargin : 14
                spacing : 16

                // left col
                Item{
                    width : (parent.width - 1 - 32) / 2
                    height : parent.height - 20

                    Column{
                        anchors.fill : parent
                        spacing : 10

                        // status card
                        FlakeShape{
                            width : parent.width + 57
                            height : 50
                            anchors.right : parent.right

                            slantLeft : true
                            slantRight : false
                            slantOffset : 13
                            cornerRadius : 8

                            boxColor : Theme.flakeContainerCol
                            borderColor : flakeContainer.btPowered ? Theme.flakeAccentCol : Theme.flakeBorderCol
                            borderWidth : 1
                            borderTop : true
                            borderBottom : true
                            borderLeft : true
                            borderRight : true

                            Row{
                                anchors.verticalCenter : parent.verticalCenter
                                anchors.left : parent.left
                                anchors.leftMargin : 20
                                spacing : 10

                                // Rectangle{
                                //     width : 10
                                //     height : 10
                                //     radius : 5
                                //     anchors.verticalCenter : parent.verticalCenter
                                //     color : !flakeContainer.btPowered
                                //            ? Theme.flakeErrorCol
                                //            : (flakeContainer.connectingAddress !== "" ? Theme.flakeAccentCol : Theme.flakeActiveIndicator)
                                // }

                                Column{
                                    anchors.verticalCenter : parent.verticalCenter
                                    spacing : 2

                                    Text{
                                        text : !flakeContainer.btPowered
                                              ? "RADIO MUTED"
                                              : (flakeContainer.connectingStatusText !== "" ? flakeContainer.connectingStatusText : "BLUETOOTH ACTIVE")
                                        font.pixelSize : 12
                                        font.bold : true
                                        font.letterSpacing : 1.2
                                        font.family : Theme.btFont
                                        color : flakeContainer.connectingStatusText !== "" ? Theme.flakeAccentCol : Theme.flakeSubTextCol
                                    }

                                    Text{
                                        text : flakeContainer.connectedDeviceName
                                        font.pixelSize : 14
                                        font.bold : true
                                        font.family : Theme.btFont
                                        color : Theme.flakePrimaryTextCol
                                        elide : Text.ElideRight
                                        width : 170
                                    }
                                }
                            }
                        }

                        // toggles
                        Row{
                            width : parent.width + 50
                            height : 42
                            anchors.right : parent.right
                            spacing : 8

                            FlakeShape{
                                width : (parent.width - 8) / 2
                                height : parent.height
                                slantLeft : true
                                slantRight : false
                                slantOffset : 11
                                cornerRadius : 6

                                boxColor : powerMouse.containsMouse
                                        ? Theme.flakeHoverCol
                                        : (flakeContainer.btPowered ? Theme.flakeAccentCol : Theme.flakeContainerCol)
                                borderColor : flakeContainer.btPowered ? Theme.flakeAccentCol : Theme.flakeBorderCol
                                borderWidth : 1
                                borderTop : true
                                borderBottom : true
                                borderLeft : true
                                borderRight : true

                                Behavior on boxColor{ ColorAnimation{ duration : 150 } }

                                Row{
                                    anchors.centerIn : parent
                                    anchors.horizontalCenterOffset : 4
                                    spacing : 6
                                    Image{
                                        anchors.verticalCenter : parent.verticalCenter
                                        width : 18; height : 18
                                        source : flakeContainer.btPowered ? "../components/svgs/bluetooth/bluetooth.svg" : "../components/svgs/bluetooth/bluetoothOff.svg"
                                    }
                                    Text{
                                        anchors.verticalCenter : parent.verticalCenter
                                        text : flakeContainer.btPowered ? "Enabled" : "Off"
                                        font.pixelSize : 14
                                        font.bold : true
                                        font.family : Theme.btFont
                                        color : (flakeContainer.btPowered && !powerMouse.containsMouse) ? Theme.flakeOnAccentTextCol : Theme.flakePrimaryTextCol
                                    }
                                }

                                MouseArea{
                                    id : powerMouse
                                    anchors.fill : parent
                                    hoverEnabled : true
                                    cursorShape : Qt.PointingHandCursor
                                    onClicked : flakeContainer.toggleBluetoothPower()
                                }
                            }

                            FlakeShape{
                                id : discBtn
                                width : (parent.width - 8) / 2
                                height : parent.height
                                slantLeft : false
                                slantRight : false
                                cornerRadius : 6

                                boxColor : discMouse.containsMouse
                                        ? Theme.flakeHoverCol
                                        : (flakeContainer.btDiscoverable ? Theme.flakeAccentCol : Theme.flakeContainerCol)
                                borderColor : flakeContainer.btDiscoverable ? Theme.flakeAccentCol : Theme.flakeBorderCol
                                borderWidth : 1
                                borderTop : true
                                borderBottom : true
                                borderLeft : true
                                borderRight : true

                                Behavior on boxColor{ ColorAnimation{ duration : 150 } }

                                Row{
                                    anchors.centerIn : parent
                                    spacing : 6
                                    Image{
                                        anchors.verticalCenter : parent.verticalCenter
                                        width : 18; height : 18
                                        source : flakeContainer.btDiscoverable ? "../components/svgs/bluetooth/incognito.svg" : "../components/svgs/bluetooth/black-hole.svg"
                                    }
                                    Text{
                                        anchors.verticalCenter : parent.verticalCenter
                                        text : flakeContainer.btDiscoverable ? "Visible" : "Hidden"
                                        font.pixelSize : 14
                                        font.bold : true
                                        font.family : Theme.btFont
                                        color : (flakeContainer.btDiscoverable && !discMouse.containsMouse) ? Theme.flakeOnAccentTextCol : Theme.flakePrimaryTextCol
                                    }
                                }

                                MouseArea{
                                    id : discMouse
                                    anchors.fill : parent
                                    hoverEnabled : true
                                    cursorShape : Qt.PointingHandCursor
                                    onClicked :{
                                        if(Bluetooth.defaultAdapter){
                                            Bluetooth.defaultAdapter.discoverable = !Bluetooth.defaultAdapter.discoverable
                                        }else{
                                            btOsCmd.cmd = "bluetoothctl discoverable on"
                                            btOsCmd.running = true
                                        }
                                    }
                                }
                            }
                        }

                        // tools
                        Row{
                            width : parent.width + 44
                            height : 34
                            anchors.right : parent.right
                            spacing : 5

                            Repeater{
                                model : [
                                    { icon : "send.svg", mode : "send", tip : "Send Files" },
                                    { icon : "galaxy-spiral-shape.svg", mode : "manager", tip : "Node Manager" },
                                    { icon : "cpu.svg", mode : "adapters", tip : "Host Adapter" },
                                    { icon : "background.svg", mode : "services", tip : "Audio & Services" },
                                    { icon : "", mode : "blueman-center", label : "BM", tip : "Open Blueman" }
                                ]

                                delegate : FlakeShape{
                                    width : (parent.width - 20) / 5
                                    height : 34

                                    slantLeft : index === 0
                                    slantRight : false
                                    slantOffset : index === 0 ? 9 : 0
                                    cornerRadius : 5

                                    boxColor : toolMouse.containsMouse ? Theme.flakeHoverCol : Theme.flakeContainerCol
                                    borderColor : toolMouse.containsMouse ? Theme.flakeAccentCol : Theme.flakeBorderCol
                                    borderWidth : 1
                                    borderTop : true
                                    borderBottom : true
                                    borderLeft : true
                                    borderRight : true

                                    Image{
                                        visible : modelData.icon !== ""
                                        anchors.centerIn : parent
                                        anchors.horizontalCenterOffset : index === 0 ? 3 : 0
                                        width : 17; height : 17
                                        source : modelData.icon !== "" ? "../components/svgs/bluetooth/" + modelData.icon : ""
                                    }

                                    Text{
                                        visible : modelData.icon === ""
                                        anchors.centerIn : parent
                                        text : modelData.label || ""
                                        font.pixelSize : 11
                                        font.bold : true
                                        font.family : Theme.btFont
                                        color : Theme.flakePrimaryTextCol
                                    }

                                    MouseArea{
                                        id : toolMouse
                                        anchors.fill : parent
                                        hoverEnabled : true
                                        cursorShape : Qt.PointingHandCursor
                                        onClicked :{
                                            if(modelData.mode === "blueman-center"){
                                                btOsCmd.cmd = "blueman-manager"
                                                btOsCmd.running = true
                                                flakeWindow.visible = false
                                            }else{
                                                if(modelData.mode === "adapters"){
                                                    adapterInfoProc.running = true
                                                }
                                                flakeContainer.activeBtDialog = modelData.mode
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // paired
                        FlakeShape{
                            width : parent.width + 38
                            height : 85
                            anchors.right : parent.right

                            slantLeft : true
                            slantRight : false
                            slantOffset : 16
                            cornerRadius : 8

                            boxColor : Theme.flakeContainerLowCol
                            borderColor : Theme.flakeBorderCol
                            borderWidth : 1
                            borderTop : true
                            borderBottom : true
                            borderLeft : true
                            borderRight : true

                            Column{
                                anchors.fill : parent
                                anchors.margins : 8
                                anchors.leftMargin : 16
                                spacing : 4

                                Text{
                                    text : "PAIRED ADAPTERS"
                                    font.pixelSize : 12
                                    font.bold : true
                                    font.letterSpacing : 1.1
                                    font.family : Theme.btFont
                                    color : Theme.flakeSubTextCol
                                }

                                Flickable{
                                    width : parent.width
                                    height : 52
                                    contentHeight : pairedColumn.height
                                    clip : true
                                    boundsBehavior : Flickable.StopAtBounds
                                    boundsMovement : Flickable.StopAtBounds
                                    flickDeceleration : 4500
                                    maximumFlickVelocity : 1200

                                    Column{
                                        id : pairedColumn
                                        width : parent.width
                                        spacing : 4

                                        Repeater{
                                            model : ScriptModel{
                                                values : flakeContainer.pairedDevicesList
                                            }
                                            delegate : Rectangle{
                                                width : parent.width
                                                height : 24
                                                radius : 4
                                                color : pairedMouse.containsMouse ? Theme.flakeHoverCol : "transparent"

                                                property string devAddr : modelData.address || modelData.deviceName || ""
                                                property bool isBusy : flakeContainer.connectingAddress === devAddr && devAddr !== ""

                                                Row{
                                                    anchors.verticalCenter : parent.verticalCenter
                                                    spacing : 8

                                                    Item{
                                                        width : 15; height : 15
                                                        anchors.verticalCenter : parent.verticalCenter

                                                        IconImage{
                                                            id : pairedDynamicIcon
                                                            anchors.fill : parent
                                                            property string resolvedPath : flakeContainer.resolveBtIcon(modelData.icon)
                                                            visible : resolvedPath !== ""
                                                            source : resolvedPath
                                                        }

                                                        Image{
                                                            anchors.fill : parent
                                                            visible : !pairedDynamicIcon.visible
                                                            source : "../components/svgs/bluetooth/bluetooth.svg"
                                                        }
                                                    }

                                                    Text{
                                                        text :{
                                                            let baseName = modelData.name !== "" ? modelData.name : modelData.deviceName
                                                            return parent.parent.isBusy
                                                                   ? (baseName + " (" + flakeContainer.connectingStatusText + ")")
                                                                   : baseName
                                                        }
                                                        font.pixelSize : 13
                                                        font.bold : modelData.connected || parent.parent.isBusy
                                                        font.family : Theme.btFont
                                                        color : parent.parent.isBusy
                                                               ? Theme.flakeAccentCol
                                                               : (modelData.connected ? Theme.flakeActiveIndicator : Theme.flakePrimaryTextCol)
                                                        anchors.verticalCenter : parent.verticalCenter
                                                        elide : Text.ElideRight
                                                        width : 180
                                                    }
                                                }

                                                MouseArea{
                                                    id : pairedMouse
                                                    anchors.fill : parent
                                                    hoverEnabled : true
                                                    cursorShape : Qt.PointingHandCursor
                                                    onClicked : flakeContainer.triggerDeviceAction(modelData)
                                                }
                                            }
                                        }

                                        Text{
                                            visible : flakeContainer.pairedDevicesList.length === 0
                                            text : "No paired hardware"
                                            font.pixelSize : 12
                                            font.italic : true
                                            color : Theme.flakeSubTextCol
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // divider
                Rectangle{
                    height : parent.height - 10
                    width : 1
                    anchors.verticalCenter : parent.verticalCenter
                    color : Theme.flakeBorderCol
                }

                // bt search
                Item{
                    width : (parent.width - 1 - 32) / 2
                    height : parent.height

                    Column{
                        anchors.fill : parent
                        spacing : 8

                        RowLayout{
                            width : parent.width + 56
                            height : 24
                            anchors.left : parent.left

                            Text{
                                text : "DISCOVERABLE DEVICES"
                                font.pixelSize : 12
                                font.bold : true
                                font.letterSpacing : 1.2
                                font.family : Theme.btFont
                                color : Theme.flakeSubTextCol
                                Layout.fillWidth : true
                            }

                            Rectangle{
                                width : 85
                                height : 22
                                radius : 11
                                color : scanMouse.containsMouse ? Theme.flakeHoverCol : Theme.flakeContainerCol
                                border.color : flakeContainer.btScanning ? Theme.flakeAccentCol : Theme.flakeBorderCol
                                border.width : 1

                                Row{
                                    anchors.centerIn : parent
                                    spacing : 4
                                    Text{
                                        text : flakeContainer.btScanning ? "SCANNING" : "RESCAN"
                                        font.pixelSize : 12
                                        font.bold : true
                                        color : Theme.flakePrimaryTextCol
                                        anchors.verticalCenter : parent.verticalCenter
                                    }
                                }

                                MouseArea{
                                    id : scanMouse
                                    anchors.fill : parent
                                    hoverEnabled : true
                                    cursorShape : Qt.PointingHandCursor
                                    onClicked :{
                                        if(!flakeContainer.btPowered){
                                            flakeContainer.toggleBluetoothPower()
                                        }
                                        if(Bluetooth.defaultAdapter){
                                            Bluetooth.defaultAdapter.discovering = !Bluetooth.defaultAdapter.discovering
                                        }else{
                                            flakeContainer.manualScanning = true
                                            btOsCmd.cmd = "bluetoothctl --timeout 8 scan on"
                                            btOsCmd.running = true
                                            scanFallbackTimer.start()
                                        }
                                    }
                                }
                            }
                        }

                        Item{
                            width : parent.width + 60
                            height : parent.height - 34
                            anchors.left : parent.left

                            Text{
                                anchors.centerIn : parent
                                visible : flakeContainer.discoverableDevicesList.length === 0
                                text : flakeContainer.btScanning ? "SEARCHING..." : "NOTHING FOUND"
                                font.pixelSize : 13
                                font.bold : true
                                font.letterSpacing : 1.4
                                font.family : Theme.btFont
                                color : flakeContainer.btScanning ? Theme.flakeAccentCol : Theme.flakeSubTextCol
                            }

                            Flickable{
                                id : flickArea
                                anchors.fill : parent
                                contentHeight : availColumn.height
                                clip : true
                                boundsBehavior : Flickable.StopAtBounds
                                boundsMovement : Flickable.StopAtBounds
                                flickDeceleration : 4500
                                maximumFlickVelocity : 1400

                                Column{
                                    id : availColumn
                                    width : parent.width
                                    spacing : 4

                                    Repeater{
                                        model : ScriptModel{
                                            values : flakeContainer.discoverableDevicesList
                                        }

                                        delegate : FlakeShape{
                                            id : btRow

                                            property string devAddr : modelData.address || modelData.deviceName || ""
                                            property bool isConnectingThis : flakeContainer.connectingAddress === devAddr && devAddr !== ""

                                            property real visualY : btRow.y - flickArea.contentY
                                            property real progress : Math.max(0, Math.min(1, visualY / 260))
                                            width : (parent.width - 4) - (progress * 26)
                                            height : 48
                                            anchors.left : parent.left

                                            slantLeft : false
                                            slantRight : true
                                            slantOffset : 10 + progress
                                            cornerRadius : 6

                                            boxColor : devMouse.containsMouse
                                                    ? Theme.flakeHoverCol
                                                    : (modelData.connected || isConnectingThis ? Theme.flakeContainerCol : Theme.flakeBg)
                                            borderColor : (modelData.connected || isConnectingThis) ? Theme.flakeAccentCol : Theme.flakeBorderCol
                                            borderWidth : 1
                                            borderTop : true
                                            borderBottom : true
                                            borderLeft : true
                                            borderRight : true

                                            Behavior on boxColor{ ColorAnimation{ duration : 120 } }

                                            Row{
                                                anchors.fill : parent
                                                anchors.leftMargin : 12
                                                anchors.rightMargin : 16
                                                spacing : 12

                                                Item{
                                                    width : 18; height : 18
                                                    anchors.verticalCenter : parent.verticalCenter

                                                    IconImage{
                                                        id : discDynamicIcon
                                                        anchors.fill : parent
                                                        property string resolvedPath : flakeContainer.resolveBtIcon(modelData.icon)
                                                        visible : resolvedPath !== ""
                                                        source : resolvedPath
                                                    }

                                                    Image{
                                                        anchors.fill : parent
                                                        visible : !discDynamicIcon.visible
                                                        source : "../components/svgs/bluetooth/bluetooth.svg"
                                                    }
                                                }

                                                Column{
                                                    anchors.verticalCenter : parent.verticalCenter
                                                    width : 180
                                                    spacing : 1

                                                    Text{
                                                        text : modelData.name !== "" ? modelData.name : modelData.deviceName
                                                        font.pixelSize : 14
                                                        font.bold : modelData.connected || btRow.isConnectingThis
                                                        font.family : Theme.btFont
                                                        color : modelData.connected ? Theme.flakeAccentCol : Theme.flakePrimaryTextCol
                                                        elide : Text.ElideRight
                                                        width : parent.width
                                                    }

                                                    Text{
                                                        visible : btRow.isConnectingThis && flakeContainer.connectingStatusText !== ""
                                                        text : flakeContainer.connectingStatusText
                                                        font.pixelSize : 10
                                                        font.bold : true
                                                        font.letterSpacing : 0.8
                                                        font.family : Theme.btFont
                                                        color : Theme.flakeAccentCol
                                                    }
                                                }

                                                Item{ Layout.fillWidth : true; width : 1; height : 1 }
                                            }

                                            MouseArea{
                                                id : devMouse
                                                anchors.fill : parent
                                                hoverEnabled : true
                                                cursorShape : Qt.PointingHandCursor
                                                onClicked : flakeContainer.triggerDeviceAction(modelData)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // subviews
            Column{
                id : inBtSubView
                visible : flakeContainer.activeBtDialog !== ""
                anchors.fill : parent
                anchors.topMargin : 14
                anchors.bottomMargin : 18
                spacing : 10

                // header
                RowLayout{
                    width : parent.width
                    height : 26

                    Text{
                        text :{
                            if(flakeContainer.activeBtDialog === "send"){
                                return "OBEX FILE TRANSFER"
                            }
                            if(flakeContainer.activeBtDialog === "manager"){
                                return "PAIRED NODE MANAGER"
                            }
                            if(flakeContainer.activeBtDialog === "adapters"){
                                return "HOST CONTROLLER"
                            }
                            if(flakeContainer.activeBtDialog === "services"){
                                return "AUDIO & DAEMONS"
                            }
                            return ""
                        }
                        font.pixelSize : 13
                        font.bold : true
                        font.letterSpacing : 1.2
                        font.family : Theme.btFont
                        color : Theme.flakeAccentCol
                        Layout.fillWidth : true
                    }

                    Rectangle{
                        width : 68
                        height : 24
                        radius : 6
                        color : backBtBtnMouse.containsMouse ? Theme.flakeAccentCol : Theme.flakeContainerCol
                        border.color : backBtBtnMouse.containsMouse ? Theme.flakeAccentCol : Theme.flakeBorderCol
                        border.width : 1

                        Behavior on color{ ColorAnimation{ duration : 120 } }

                        Text{
                            anchors.centerIn : parent
                            text : "← BACK"
                            font.pixelSize : 10
                            font.bold : true
                            font.family : Theme.btFont
                            color : backBtBtnMouse.containsMouse ? Theme.flakeOnAccentTextCol : Theme.flakePrimaryTextCol
                        }

                        MouseArea{
                            id : backBtBtnMouse
                            anchors.fill : parent
                            hoverEnabled : true
                            cursorShape : Qt.PointingHandCursor
                            onClicked : flakeContainer.activeBtDialog = ""
                        }
                    }
                }

                Rectangle{ width : parent.width; height : 1; color : Theme.flakeBorderCol }

                // obex send
                Column{
                    visible : flakeContainer.activeBtDialog === "send"
                    width : parent.width
                    spacing : 8

                    Text{
                        text : "Select Target Paired Node :"
                        font.pixelSize : 11; font.bold : true; font.family : Theme.btFont
                        color : Theme.flakeSubTextCol
                    }

                    Flow{
                        width : parent.width
                        spacing : 6
                        Repeater{
                            model : ScriptModel{ values : flakeContainer.pairedDevicesList }
                            delegate : Rectangle{
                                property string addr : modelData.address || ""
                                width : 140; height : 28; radius : 5
                                color : flakeContainer.fileSendTargetMac === addr ? Theme.flakeAccentCol : Theme.flakeContainerCol
                                border.color : Theme.flakeBorderCol; border.width : 1

                                Text{
                                    anchors.centerIn : parent
                                    width : parent.width - 10
                                    text : modelData.name !== "" ? modelData.name : modelData.deviceName
                                    font.pixelSize : 11; font.bold : true; font.family : Theme.btFont
                                    color : flakeContainer.fileSendTargetMac === parent.addr ? Theme.flakeOnAccentTextCol : Theme.flakePrimaryTextCol
                                    elide : Text.ElideRight
                                }

                                MouseArea{
                                    anchors.fill : parent; cursorShape : Qt.PointingHandCursor
                                    onClicked : flakeContainer.fileSendTargetMac = parent.addr
                                }
                            }
                        }

                        Text{
                            visible : flakeContainer.pairedDevicesList.length === 0
                            text : "No paired target devices available."
                            font.pixelSize : 12; font.italic : true; color : Theme.flakeSubTextCol
                        }
                    }

                    Rectangle{
                        width : parent.width; height : 34; radius : 6
                        color : Theme.flakeContainerCol
                        border.color : obexFilePath.activeFocus ? Theme.flakeAccentCol : Theme.flakeBorderCol
                        border.width : 1

                        TextInput{
                            id : obexFilePath
                            anchors.fill : parent; anchors.margins : 8
                            verticalAlignment : TextInput.AlignVCenter
                            font.pixelSize : 12; font.family : Theme.btFont
                            color : Theme.flakePrimaryTextCol
                            clip : true
                        }
                        Text{
                            anchors.left : parent.left; anchors.leftMargin : 8; anchors.verticalCenter : parent.verticalCenter
                            visible : obexFilePath.text === "" && !obexFilePath.activeFocus
                            text : "Full path to file (e.g. /home/user/file.pdf)..."
                            font.pixelSize : 11; font.italic : true; color : Theme.flakeSubTextCol
                        }
                    }

                    Rectangle{
                        property bool canSend : flakeContainer.fileSendTargetMac !== "" && obexFilePath.text.trim() !== ""
                        width : 145; height : 32; radius : 6
                        color : canSend ? Theme.flakeAccentCol : Theme.flakeContainerLowCol
                        border.color : Theme.flakeBorderCol; border.width : 1
                        opacity : canSend ? 1.0 : 0.5

                        Text{
                            anchors.centerIn : parent
                            text : "TRANSMIT FILE"
                            font.pixelSize : 11; font.bold : true; font.family : Theme.btFont
                            color : parent.canSend ? Theme.flakeOnAccentTextCol : Theme.flakeSubTextCol
                        }

                        MouseArea{
                            anchors.fill : parent; cursorShape : parent.canSend ? Qt.PointingHandCursor : Qt.ForbiddenCursor
                            onClicked :{
                                if(!parent.canSend){
                                    return
                                }
                                btOsCmd.cmd = "blueman-sendto --device=" + flakeContainer.fileSendTargetMac + " '" + obexFilePath.text.trim() + "'"
                                btOsCmd.running = true
                                flakeContainer.activeBtDialog = ""
                            }
                        }
                    }
                }

                // manager
                Flickable{
                    visible : flakeContainer.activeBtDialog === "manager"
                    width : parent.width
                    height : parent.height - 46
                    contentHeight : mgrCol.height
                    clip : true
                    boundsBehavior : Flickable.StopAtBounds
                    boundsMovement : Flickable.StopAtBounds

                    Column{
                        id : mgrCol
                        width : parent.width
                        spacing : 6

                        Repeater{
                            model : ScriptModel{ values : flakeContainer.pairedDevicesList }
                            delegate : Rectangle{
                                width : parent.width; height : 38; radius : 6
                                color : Theme.flakeContainerCol
                                border.color : modelData.connected ? Theme.flakeAccentCol : Theme.flakeBorderCol
                                border.width : 1

                                property string addr : modelData.address || ""

                                RowLayout{
                                    anchors.fill : parent; anchors.leftMargin : 10; anchors.rightMargin : 8
                                    spacing : 6

                                    Text{
                                        text : modelData.name !== "" ? modelData.name : modelData.deviceName
                                        font.pixelSize : 12; font.bold : true; font.family : Theme.btFont
                                        color : Theme.flakePrimaryTextCol
                                        Layout.fillWidth : true; elide : Text.ElideRight
                                    }

                                    Rectangle{
                                        width : 58; height : 24; radius : 4
                                        color : Theme.flakeContainerLowCol; border.color : Theme.flakeBorderCol; border.width : 1
                                        Text{
                                            anchors.centerIn : parent
                                            text : modelData.connected ? "DROP" : "LINK"
                                            font.pixelSize : 10; font.bold : true; font.family : Theme.btFont
                                            color : Theme.flakePrimaryTextCol
                                        }
                                        MouseArea{
                                            anchors.fill : parent; cursorShape : Qt.PointingHandCursor
                                            onClicked : flakeContainer.triggerDeviceAction(modelData)
                                        }
                                    }

                                    Rectangle{
                                        width : 56; height : 24; radius : 4
                                        color : Theme.flakeContainerLowCol; border.color : Theme.flakeBorderCol; border.width : 1
                                        Text{
                                            anchors.centerIn : parent
                                            text : "TRUST"
                                            font.pixelSize : 10; font.bold : true; font.family : Theme.btFont
                                            color : Theme.flakeAccentCol
                                        }
                                        MouseArea{
                                            anchors.fill : parent; cursorShape : Qt.PointingHandCursor
                                            onClicked :{
                                                if(addr){
                                                    btOsCmd.cmd = "bluetoothctl trust " + addr
                                                    btOsCmd.running = true
                                                }
                                            }
                                        }
                                    }

                                    Rectangle{
                                        width : 64; height : 24; radius : 4
                                        color : Theme.flakeErrorCol; border.color : Theme.flakeBorderCol; border.width : 1
                                        Text{
                                            anchors.centerIn : parent
                                            text : "REMOVE"
                                            font.pixelSize : 10; font.bold : true; font.family : Theme.btFont
                                            color : Theme.flakeOnAccentTextCol
                                        }
                                        MouseArea{
                                            anchors.fill : parent; cursorShape : Qt.PointingHandCursor
                                            onClicked :{
                                                if(addr){
                                                    btOsCmd.cmd = "bluetoothctl remove " + addr
                                                    btOsCmd.running = true
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Text{
                            visible : flakeContainer.pairedDevicesList.length === 0
                            text : "No paired Bluetooth nodes."
                            font.pixelSize : 13
                            color : Theme.flakeSubTextCol
                        }
                    }
                }

                // adapters
                Column{
                    visible : flakeContainer.activeBtDialog === "adapters"
                    width : parent.width
                    spacing : 10

                    GridLayout{
                        width : parent.width
                        columns : 2
                        rowSpacing : 8; columnSpacing : 10

                        Repeater{
                            model : [
                                { k : "CONTROLLER MAC", v : flakeContainer.adapterDetails.mac },
                                { k : "HOST ALIAS", v : flakeContainer.adapterDetails.aliasName },
                                { k : "PAIRABLE STATE", v : flakeContainer.adapterDetails.pairable.toUpperCase() },
                                { k : "DISCOVERABLE", v : flakeContainer.btDiscoverable ? "VISIBLE" : "HIDDEN" }
                            ]
                            delegate : Rectangle{
                                Layout.fillWidth : true; height : 48; radius : 6
                                color : Theme.flakeContainerCol; border.color : Theme.flakeBorderCol; border.width : 1
                                Column{
                                    anchors.verticalCenter : parent.verticalCenter
                                    anchors.left : parent.left; anchors.leftMargin : 10
                                    anchors.right : parent.right; anchors.rightMargin : 8
                                    Text{ text : modelData.k; font.pixelSize : 10; font.bold : true; color : Theme.flakeSubTextCol }
                                    Text{ text : modelData.v; font.pixelSize : 12; font.bold : true; color : Theme.flakePrimaryTextCol; elide : Text.ElideRight; width : parent.width }
                                }
                            }
                        }
                    }

                    Row{
                        width : parent.width; spacing : 8
                        Rectangle{
                            width : parent.width - 118; height : 32; radius : 6
                            color : Theme.flakeContainerCol; border.color : aliasInput.activeFocus ? Theme.flakeAccentCol : Theme.flakeBorderCol; border.width : 1
                            TextInput{
                                id : aliasInput
                                anchors.fill : parent; anchors.margins : 8
                                verticalAlignment : TextInput.AlignVCenter
                                font.pixelSize : 12; font.family : Theme.btFont; color : Theme.flakePrimaryTextCol
                            }
                            Text{
                                anchors.left : parent.left; anchors.leftMargin : 8; anchors.verticalCenter : parent.verticalCenter
                                visible : aliasInput.text === "" && !aliasInput.activeFocus
                                text : "Set new Host Alias..."
                                font.pixelSize : 11; font.italic : true; color : Theme.flakeSubTextCol
                            }
                        }

                        Rectangle{
                            width : 110; height : 32; radius : 6
                            color : Theme.flakeAccentCol; border.color : Theme.flakeBorderCol; border.width : 1
                            Text{
                                anchors.centerIn : parent; text : "APPLY ALIAS"
                                font.pixelSize : 10; font.bold : true; font.family : Theme.btFont; color : Theme.flakeOnAccentTextCol
                            }
                            MouseArea{
                                anchors.fill : parent; cursorShape : Qt.PointingHandCursor
                                onClicked :{
                                    if(aliasInput.text.trim() !== ""){
                                        btOsCmd.cmd = "bluetoothctl system-alias '" + aliasInput.text.trim() + "'"
                                        btOsCmd.running = true
                                        adapterInfoProc.running = true
                                        aliasInput.text = ""
                                    }
                                }
                            }
                        }
                    }
                }

                // services
                Column{
                    visible : flakeContainer.activeBtDialog === "services"
                    width : parent.width
                    spacing : 8

                    Text{
                        text : "PipeWire / BlueZ Audio & Daemon Controls :"
                        font.pixelSize : 11; font.bold : true; font.family : Theme.btFont
                        color : Theme.flakeSubTextCol
                    }

                    GridLayout{
                        width : parent.width
                        columns : 2
                        rowSpacing : 8; columnSpacing : 10

                        Repeater{
                            model : [
                                { title : "A2DP HI-FI SINK", desc : "High-quality stereo audio", cmd : "pactl set-card-profile $(pactl list cards short | grep bluez | head -n1 | cut -f2) a2dp-sink" },
                                { title : "HSP/HFP HEADSET", desc : "Bidirectional mic + audio", cmd : "pactl set-card-profile $(pactl list cards short | grep bluez | head -n1 | cut -f2) headset-head-unit" },
                                { title : "RELOAD OBEX", desc : "Restart file transfer daemon", cmd : "systemctl --user restart obex" },
                                { title : "RFKILL WAKE", desc : "Unblock & power on radio", cmd : "rfkill unblock bluetooth && bluetoothctl power on" }
                            ]
                            delegate : Rectangle{
                                Layout.fillWidth : true; height : 54; radius : 6
                                color : svcMouse.containsMouse ? Theme.flakeHoverCol : Theme.flakeContainerCol
                                border.color : svcMouse.containsMouse ? Theme.flakeAccentCol : Theme.flakeBorderCol
                                border.width : 1

                                Column{
                                    anchors.verticalCenter : parent.verticalCenter
                                    anchors.left : parent.left; anchors.leftMargin : 10
                                    anchors.right : parent.right; anchors.rightMargin : 8
                                    spacing : 2
                                    Text{ text : modelData.title; font.pixelSize : 11; font.bold : true; font.family : Theme.btFont; color : Theme.flakePrimaryTextCol; elide : Text.ElideRight; width : parent.width }
                                    Text{ text : modelData.desc; font.pixelSize : 10; font.family : Theme.btFont; color : Theme.flakeSubTextCol; elide : Text.ElideRight; width : parent.width }
                                }

                                MouseArea{
                                    id : svcMouse
                                    anchors.fill : parent; hoverEnabled : true; cursorShape : Qt.PointingHandCursor
                                    onClicked :{
                                        btOsCmd.cmd = modelData.cmd
                                        btOsCmd.running = true
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}