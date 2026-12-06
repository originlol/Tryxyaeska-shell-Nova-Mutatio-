import Quickshell
import Quickshell.Wayland
import Quickshell.Networking
import Quickshell.Widgets
import Quickshell.Io
import Quickshell.Services.SystemTray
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

    Behavior on anchors.topMargin{
        enabled : flakeContainer.visible
        NumberAnimation{
            duration : 160
            easing.type : Easing.OutCubic
        }
    }

    // wifi state
    property string expandedSsid : ""
    property string connectingSsid : ""
    property string connStateText : ""
    // dialog
    property string activeDialog : ""

    // sizing
    readonly property int desiredWidth :{
        if(activeDialog === "edit"){
            return 560
        }
        if(activeDialog === "info"){
            return 580
        }
        if(activeDialog === "hidden"){
            return 520
        }
        if(activeDialog === "hotspot"){
            return 520
        }
        return 640
    }

    readonly property int desiredHeight :{
        if(activeDialog === "edit"){
            let rowsHeight = Math.max(44, Math.min(220, savedProfilesList.length * 42))
            return 94 + rowsHeight
        }
        if(activeDialog === "info"){
            return 275
        }
        if(activeDialog === "hidden"){
            return 220
        }
        if(activeDialog === "hotspot"){
            return 220
        }
        return 320
    }

    property var wifiSecurityMap : ({})
    property var savedProfilesList : []
    property var diagInfo : ({ ip : "N/A", gw : "N/A", dns : "N/A", mac : "N/A" })

    // avl list
    readonly property var avlNetworksList : avlConnsMain.children ? avlConnsMain.children.values : []

    property string currentWifiName :{
        let wifiAdapter = Networking.devices ? Networking.devices.values.find(d => d.type === DeviceType.Wifi) : null
        if(!wifiAdapter || !wifiAdapter.networks){
            return "Disconnected"
        }
        let activeNet = wifiAdapter.networks.values.find(n => n.connected === true)
        return activeNet ? activeNet.name : "Disconnected"
    }

    readonly property bool isWifiConnected : currentWifiName !== "Disconnected" && currentWifiName !== ""

    function getWifiStrength(networkName){
        let wifiAdapter = Networking.devices ? Networking.devices.values.find(d => d.type === DeviceType.Wifi) : null
        if(!wifiAdapter || !wifiAdapter.networks){
            return 0
        }
        let targetNet = wifiAdapter.networks.values.find(n => n.name === networkName)
        return targetNet ? targetNet.signalStrength : 0
    }

    function getSecurityMeta(ssid){
        let sec = wifiSecurityMap[ssid]
        let isSecure = (sec === undefined) ? true : (sec !== "" && sec !== "--")
        let isEap = sec ? (sec.includes("802.1X") || sec.includes("EAP")) : false
        let lowerSsid = ssid.toLowerCase()
        if(lowerSsid.includes("bh2") || lowerSsid.includes("bh3") || lowerSsid.includes("admin") || lowerSsid.includes("nit")){
            if(isSecure){
                isEap = true
            }
        }
        return { isSecure : isSecure, isEap : isEap }
    }

    // procs
    Process{
        id : osCommand
        property string cmd : ""
        command : ["bash", "-c", cmd]
        onExited :{
            wifiSecFetcher.running = true
            savedProfilesFetcher.running = true
        }
    }

    Process{
        id : wifiConnectProc
        property string cmd : ""
        command : ["bash", "-c", cmd]
        onExited : (exitCode) => {
            statePollTimer.stop()
            if(exitCode === 0){
                flakeContainer.connStateText = "CONNECTED"
                clearConnStateTimer.start()
            }else{
                flakeContainer.connStateText = "AUTH FAILED"
                clearConnStateTimer.start()
            }
            wifiSecFetcher.running = true
            savedProfilesFetcher.running = true
        }
    }

    Timer{
        id : clearConnStateTimer
        interval : 1800
        onTriggered :{
            flakeContainer.connectingSsid = ""
            flakeContainer.connStateText = ""
        }
    }

    Timer{
        id : statePollTimer
        interval : 450
        repeat : true
        running : flakeContainer.connectingSsid !== ""
        onTriggered : stateCheckProc.running = true
    }

    Process{
        id : stateCheckProc
        command : ["bash", "-c", "LC_ALL=C nmcli -t -f TYPE,STATE device status | grep '^wifi:' | head -n1"]
        stdout : SplitParser{
            onRead : data => {
                let line = data.trim()
                if(line.includes("prepare") || line.includes("config")){
                    flakeContainer.connStateText = "AUTHENTICATING..."
                }else if(line.includes("need-auth")){
                    flakeContainer.connStateText = "VERIFYING CREDENTIALS..."
                }else if(line.includes("ip-config") || line.includes("ip-check")){
                    flakeContainer.connStateText = "OBTAINING IP ADDRESS..."
                }else if(line.includes("secondaries")){
                    flakeContainer.connStateText = "VERIFYING LINK..."
                }else if(line.includes("activated") && flakeContainer.currentWifiName === flakeContainer.connectingSsid){
                    flakeContainer.connStateText = "CONNECTED"
                }
            }
        }
    }

    Process{
        id : wifiSecFetcher
        command : ["bash", "-c", "LC_ALL=C nmcli -t -f SSID,SECURITY dev wifi list"]
        property var tempMap : ({})
        onStarted : tempMap = ({})
        stdout : SplitParser{
            onRead : data => {
                let line = data.trim()
                if(!line){
                    return
                }
                let parts = line.split(/(?<!\\):/)
                if(parts.length < 2){
                    return
                }
                let ssid = parts[0].replace(/\\:/g, ":")
                let sec = parts.slice(1).join(":")
                if(ssid && ssid !== "--"){
                    wifiSecFetcher.tempMap[ssid] = sec
                }
            }
        }
        onExited : flakeContainer.wifiSecurityMap = tempMap
    }

    Process{
        id : savedProfilesFetcher
        command : ["bash", "-c", "LC_ALL=C nmcli -t -f NAME,TYPE connection show | grep ':802-11-wireless$' | cut -d: -f1"]
        property var tempSaved : []
        onStarted : tempSaved = []
        stdout : SplitParser{
            onRead : data => {
                let s = data.trim()
                if(s){
                    savedProfilesFetcher.tempSaved.push(s)
                }
            }
        }
        onExited : flakeContainer.savedProfilesList = tempSaved
    }

    Process{
        id : diagFetcher
        command : ["bash", "-c", "LC_ALL=C nmcli -t -f GENERAL.HWADDR,IP4.ADDRESS,IP4.GATEWAY,IP4.DNS dev show | tr '\\n' '|'"]
        stdout : SplitParser{
            onRead : data => {
                let raw = data.trim()
                let macMatch = raw.match(/GENERAL\.HWADDR:([^|]+)/)
                let ipMatch = raw.match(/IP4\.ADDRESS\[1\]:([^|]+)/)
                let gwMatch = raw.match(/IP4\.GATEWAY:([^|]+)/)
                let dnsMatch = raw.match(/IP4\.DNS\[1\]:([^|]+)/)
                flakeContainer.diagInfo = {
                    mac : macMatch ? macMatch[1].replace(/\\:/g, ":") : "N/A",
                    ip : ipMatch ? ipMatch[1] : "Unassigned",
                    gw : gwMatch ? gwMatch[1] : "None",
                    dns : dnsMatch ? dnsMatch[1] : "None"
                }
            }
        }
    }

    onVisibleChanged :{
        if(visible){
            wifiSecFetcher.running = true
            savedProfilesFetcher.running = true
            diagFetcher.running = true
        }else{
            expandedSsid = ""
            activeDialog = ""
        }
    }

    // wifi helpers
    function escapeShell(str){
        return "'" + str.replace(/'/g, "'\\''") + "'"
    }

    function connectSavedOrOpen(ssid, trayMenuItem){
        flakeContainer.expandedSsid = ""
        flakeContainer.connectingSsid = ssid
        flakeContainer.connStateText = "CONNECTING..."
        let escSsid = escapeShell(ssid)
        if(flakeContainer.savedProfilesList.includes(ssid)){
            wifiConnectProc.cmd = "nmcli connection up id " + escSsid
            wifiConnectProc.running = true
        }else if(trayMenuItem){
            trayMenuItem.triggered()
            clearConnStateTimer.start()
        }else{
            wifiConnectProc.cmd = "nmcli device wifi connect " + escSsid
            wifiConnectProc.running = true
        }
    }

    function connectWithCredentials(ssid, user, pass, isEap){
        flakeContainer.expandedSsid = ""
        flakeContainer.connectingSsid = ssid
        flakeContainer.connStateText = "AUTHENTICATING..."
        let escSsid = escapeShell(ssid)
        let escPass = escapeShell(pass)

        if(isEap){
            let escUser = escapeShell(user)
            wifiConnectProc.cmd = "nmcli connection delete id " + escSsid + " 2>/dev/null; " +
                "nmcli connection add type wifi con-name " + escSsid + " ssid " + escSsid +
                " wifi-sec.key-mgmt wpa-eap 802-1x.eap peap 802-1x.phase2-auth mschapv2" +
                " 802-1x.identity " + escUser + " 802-1x.password " + escPass +
                " && nmcli connection up id " + escSsid
        }else{
            wifiConnectProc.cmd = "nmcli device wifi connect " + escSsid + " password " + escPass
        }
        wifiConnectProc.running = true
    }

    function disconnectActiveWifi(){
        if(!isWifiConnected){
            return
        }
        flakeContainer.connectingSsid = flakeContainer.currentWifiName
        flakeContainer.connStateText = "DISCONNECTING..."
        osCommand.cmd = "nmcli connection down id " + escapeShell(flakeContainer.currentWifiName)
        osCommand.running = true
        clearConnStateTimer.start()
    }

    // unfocus click
    MouseArea{
        anchors.fill : parent
        acceptedButtons : Qt.AllButtons
        onClicked :{
            flakeContainer.forceActiveFocus()
        }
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
                visible : flakeContainer.activeDialog === ""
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
                            borderColor : Networking.wifiEnabled ? Theme.flakeAccentCol : Theme.flakeBorderCol
                            borderWidth : 1
                            borderTop : true
                            borderBottom : true
                            borderLeft : true
                            borderRight : true

                            Row{
                                anchors.verticalCenter : parent.verticalCenter
                                anchors.left : parent.left
                                anchors.leftMargin : 18
                                anchors.right : parent.right
                                anchors.rightMargin : 10
                                spacing : 10

                                // Rectangle{
                                //     width : 10
                                //     height : 10
                                //     radius : 5
                                //     anchors.verticalCenter : parent.verticalCenter
                                //     color : !Networking.wifiEnabled
                                //            ? Theme.flakeErrorCol
                                //            : (flakeContainer.connectingSsid !== "" ? Theme.flakeAccentCol : Theme.flakeActiveIndicator)
                                // }

                                Column{
                                    anchors.verticalCenter : parent.verticalCenter
                                    width : flakeContainer.isWifiConnected ? 132 : 195
                                    spacing : 2

                                    Text{
                                        text : !Networking.wifiEnabled
                                              ? "RADIO SILENT"
                                              : (flakeContainer.connStateText !== "" ? flakeContainer.connStateText : "ACTIVE AIRWAVE")
                                        font.pixelSize : 11
                                        font.bold : true
                                        font.letterSpacing : 1.1
                                        font.family : Theme.intFont
                                        color : flakeContainer.connStateText !== "" ? Theme.flakeAccentCol : Theme.flakeSubTextCol
                                        elide : Text.ElideRight
                                        width : parent.width
                                    }

                                    Text{
                                        text : flakeContainer.connectingSsid !== ""
                                              ? flakeContainer.connectingSsid
                                              : flakeContainer.currentWifiName
                                        font.pixelSize : 14
                                        font.bold : true
                                        font.family : Theme.intFont
                                        color : Theme.flakePrimaryTextCol
                                        elide : Text.ElideRight
                                        width : parent.width
                                    }
                                }

                                // disconnect
                                Rectangle{
                                    visible : flakeContainer.isWifiConnected
                                    width : 58
                                    height : 24
                                    radius : 5
                                    anchors.verticalCenter : parent.verticalCenter
                                    color : discWifiMouse.containsMouse ? Theme.flakeErrorCol : Theme.flakeContainerLowCol
                                    border.color : discWifiMouse.containsMouse ? Theme.flakeErrorCol : Theme.flakeBorderCol
                                    border.width : 1

                                    Behavior on color{ ColorAnimation{ duration : 120 } }

                                    Text{
                                        anchors.centerIn : parent
                                        text : "DROP"
                                        font.pixelSize : 10
                                        font.bold : true
                                        font.letterSpacing : 0.8
                                        font.family : Theme.intFont
                                        color : discWifiMouse.containsMouse ? Theme.flakeOnAccentTextCol : Theme.flakePrimaryTextCol
                                    }

                                    MouseArea{
                                        id : discWifiMouse
                                        anchors.fill : parent
                                        hoverEnabled : true
                                        cursorShape : Qt.PointingHandCursor
                                        onClicked : flakeContainer.disconnectActiveWifi()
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

                                boxColor : wifiTglMouse.containsMouse
                                       ? Theme.flakeHoverCol
                                       : (Networking.wifiEnabled ? Theme.flakeAccentCol : Theme.flakeContainerCol)
                                borderColor : Networking.wifiEnabled ? Theme.flakeAccentCol : Theme.flakeBorderCol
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
                                        source : Networking.wifiEnabled ? "../components/svgs/network/wifi (4).svg" : "../components/svgs/network/wifiOff.svg"
                                    }
                                    Text{
                                        anchors.verticalCenter : parent.verticalCenter
                                        text : Networking.wifiEnabled ? "Wi-Fi" : "Off"
                                        font.pixelSize : 14
                                        font.bold : true
                                        font.family : Theme.intFont
                                        color : (Networking.wifiEnabled && !wifiTglMouse.containsMouse) ? Theme.flakeOnAccentTextCol : Theme.flakePrimaryTextCol
                                    }
                                }

                                MouseArea{
                                    id : wifiTglMouse
                                    anchors.fill : parent
                                    hoverEnabled : true
                                    cursorShape : Qt.PointingHandCursor
                                    onClicked :{
                                        osCommand.cmd = "nmcli radio wifi | grep -q 'enabled' && nmcli radio wifi off || nmcli radio wifi on"
                                        osCommand.running = true
                                    }
                                }
                            }

                            FlakeShape{
                                id : netMasterBtn
                                width : (parent.width - 8) / 2
                                height : parent.height
                                slantLeft : false
                                slantRight : false
                                cornerRadius : 6

                                property bool isNetOn : Networking.wifi ? Networking.wifiEnabled : true

                                boxColor : netTglMouse.containsMouse
                                       ? Theme.flakeHoverCol
                                       : (netMasterBtn.isNetOn ? Theme.flakeAccentCol : Theme.flakeContainerCol)
                                borderColor : netMasterBtn.isNetOn ? Theme.flakeAccentCol : Theme.flakeBorderCol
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
                                        source : netMasterBtn.isNetOn ? "../components/svgs/network/networkOn.svg" : "../components/svgs/network/networkOff.svg"
                                    }
                                    Text{
                                        anchors.verticalCenter : parent.verticalCenter
                                        text : netMasterBtn.isNetOn ? "Network" : "Offline"
                                        font.pixelSize : 14
                                        font.bold : true
                                        font.family : Theme.intFont
                                        color : (netMasterBtn.isNetOn && !netTglMouse.containsMouse) ? Theme.flakeOnAccentTextCol : Theme.flakePrimaryTextCol
                                    }
                                }

                                MouseArea{
                                    id : netTglMouse
                                    anchors.fill : parent
                                    hoverEnabled : true
                                    cursorShape : Qt.PointingHandCursor
                                    onClicked :{
                                        netMasterBtn.isNetOn = !netMasterBtn.isNetOn
                                        osCommand.cmd = "nmcli networking | grep -q 'enabled' && nmcli networking off || nmcli networking on"
                                        osCommand.running = true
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
                                    { icon : "edit.svg", mode : "edit", tip : "Settings" },
                                    { icon : "info.svg", mode : "info", tip : "Diagnostics" },
                                    { icon : "hidden.svg", mode : "hidden", tip : "Hidden" },
                                    { icon : "create.svg", mode : "hotspot", tip : "Hotspot" },
                                    { icon : "", mode : "nm-center", label : "NM", tip : "Full NM Center" }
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
                                        source : modelData.icon !== "" ? "../components/svgs/network/" + modelData.icon : ""
                                    }

                                    Text{
                                        visible : modelData.icon === ""
                                        anchors.centerIn : parent
                                        text : modelData.label || ""
                                        font.pixelSize : 11
                                        font.bold : true
                                        font.family : Theme.intFont
                                        color : Theme.flakePrimaryTextCol
                                    }

                                    MouseArea{
                                        id : toolMouse
                                        anchors.fill : parent
                                        hoverEnabled : true
                                        cursorShape : Qt.PointingHandCursor
                                        onClicked :{
                                            if(modelData.mode === "nm-center"){
                                                osCommand.cmd = "nm-connection-editor"
                                                osCommand.running = true
                                                flakeWindow.visible = false
                                            }else{
                                                if(modelData.mode === "info"){
                                                    diagFetcher.running = true
                                                }
                                                if(modelData.mode === "edit"){
                                                    savedProfilesFetcher.running = true
                                                }
                                                flakeContainer.activeDialog = modelData.mode
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // wired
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
                                    text : "WIRED ADAPTERS"
                                    font.pixelSize : 12
                                    font.bold : true
                                    font.letterSpacing : 1.1
                                    font.family : Theme.intFont
                                    color : Theme.flakeSubTextCol
                                }

                                Column{
                                    width : parent.width
                                    spacing : 4
                                    property var wiredDevices : Networking.devices
                                        ? Networking.devices.values.filter(d => d.type === DeviceType.Wired)
                                        : []

                                    Repeater{
                                        model : parent.wiredDevices
                                        delegate : Row{
                                            width : parent.width
                                            spacing : 8
                                            Image{
                                                source : "../components/svgs/network/ethernet.svg"
                                                width : 15; height : 15
                                                anchors.verticalCenter : parent.verticalCenter
                                            }
                                            Text{
                                                text : modelData.name
                                                font.pixelSize : 14
                                                font.bold : true
                                                font.family : Theme.intFont
                                                color : modelData.connected ? Theme.flakeActiveIndicator : Theme.flakeSubTextCol
                                                anchors.verticalCenter : parent.verticalCenter
                                            }
                                        }
                                    }

                                    Text{
                                        visible : parent.wiredDevices.length === 0
                                        text : "No Active Physical Line"
                                        font.pixelSize : 13
                                        font.italic : true
                                        color : Theme.flakeSubTextCol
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

                // wifi search
                Item{
                    width : (parent.width - 1 - 32) / 2
                    height : parent.height

                    Column{
                        anchors.fill : parent
                        spacing : 8

                        // rescan
                        RowLayout{
                            width : parent.width + 56
                            height : 24
                            anchors.left : parent.left

                            Text{
                                text : "AVL SPECTRUM"
                                font.pixelSize : 12
                                font.bold : true
                                font.letterSpacing : 1.2
                                font.family : Theme.intFont
                                color : Theme.flakeSubTextCol
                                Layout.fillWidth : true
                            }

                            Rectangle{
                                id : scanContainer
                                width : 85
                                height : 22
                                radius : 11
                                color : scanMouse.containsMouse ? Theme.flakeHoverCol : Theme.flakeContainerCol
                                border.color : scanContainer.isScanning ? Theme.flakeAccentCol : Theme.flakeBorderCol
                                border.width : 1

                                property bool isScanning : false

                                Row{
                                    anchors.centerIn : parent
                                    spacing : 4
                                    Text{
                                        text : scanContainer.isScanning ? "SCANNING" : "RESCAN"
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
                                        if(!scanContainer.isScanning){
                                            scanContainer.isScanning = true
                                            osCommand.cmd = "nmcli device wifi rescan"
                                            osCommand.running = true
                                            scanTimer.start()
                                        }
                                    }
                                }

                                Timer{
                                    id : scanTimer
                                    interval : 5000
                                    onTriggered :{
                                        scanContainer.isScanning = false
                                        wifiSecFetcher.running = true
                                    }
                                }
                            }
                        }

                        // avl list
                        Item{
                            width : parent.width + 60
                            height : parent.height - 34
                            anchors.left : parent.left

                            Text{
                                anchors.centerIn : parent
                                visible : flakeContainer.avlNetworksList.length === 0 && flakeContainer.connectingSsid === ""
                                text : scanContainer.isScanning ? "SEARCHING..." : "NOTHING DETECTED"
                                font.pixelSize : 13
                                font.bold : true
                                font.letterSpacing : 1.4
                                font.family : Theme.intFont
                                color : scanContainer.isScanning ? Theme.flakeAccentCol : Theme.flakeSubTextCol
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

                                QsMenuOpener{
                                    id : netWorkMainTray
                                    menu :{
                                        let item = SystemTray.items.values.find(x => x.title === "Network")
                                        return item ? item.menu : null
                                    }
                                }
                                QsMenuOpener{
                                    id : avlConnsMain
                                    menu :{
                                        if(!netWorkMainTray.children){
                                            return null
                                        }
                                        let item = netWorkMainTray.children.values.find(x => x.text === "Available networks")
                                        return item ? item : null
                                    }
                                }

                                Column{
                                    id : availColumn
                                    width : parent.width
                                    spacing : 4

                                    FlakeShape{
                                        id : pinnedConnRow
                                        property bool alreadyInList :{
                                            for(let i = 0; i < flakeContainer.avlNetworksList.length; i++){
                                                if(flakeContainer.avlNetworksList[i].text === flakeContainer.connectingSsid){
                                                    return true
                                                }
                                            }
                                            return false
                                        }
                                        visible : flakeContainer.connectingSsid !== "" && !alreadyInList
                                        width : parent.width - 4
                                        height : visible ? 48 : 0
                                        anchors.left : parent.left
                                        slantLeft : false
                                        slantRight : true
                                        slantOffset : 10
                                        cornerRadius : 6
                                        boxColor : Theme.flakeContainerCol
                                        borderColor : Theme.flakeAccentCol
                                        borderWidth : 1
                                        borderTop : true
                                        borderBottom : true
                                        borderLeft : true
                                        borderRight : true

                                        Row{
                                            anchors.fill : parent
                                            anchors.leftMargin : 10
                                            anchors.rightMargin : 14
                                            spacing : 10

                                            Image{
                                                width : 16; height : 16
                                                anchors.verticalCenter : parent.verticalCenter
                                                source : "../components/svgs/network/wifi (3).svg"
                                            }

                                            Column{
                                                anchors.verticalCenter : parent.verticalCenter
                                                width : parent.width - 44
                                                spacing : 1

                                                Text{
                                                    text : flakeContainer.connectingSsid
                                                    font.pixelSize : 14
                                                    font.bold : true
                                                    font.family : Theme.intFont
                                                    color : Theme.flakeAccentCol
                                                    elide : Text.ElideRight
                                                    width : parent.width
                                                }

                                                Text{
                                                    text : flakeContainer.connStateText
                                                    font.pixelSize : 10
                                                    font.bold : true
                                                    font.letterSpacing : 0.8
                                                    font.family : Theme.intFont
                                                    color : Theme.flakeSubTextCol
                                                }
                                            }
                                        }
                                    }

                                    Repeater{
                                        model : avlConnsMain.children ? avlConnsMain.children.values : []

                                        delegate : FlakeShape{
                                            id : netRow

                                            property var secMeta : flakeContainer.getSecurityMeta(modelData.text)
                                            property bool isExpanded : flakeContainer.expandedSsid === modelData.text
                                            property bool isConnectingThis : flakeContainer.connectingSsid === modelData.text
                                            property bool isSaved : flakeContainer.savedProfilesList.includes(modelData.text)

                                            property real visualY : netRow.y - flickArea.contentY
                                            property real progress : Math.max(0, Math.min(1, visualY / 260))
                                            width : (parent.width - 4) - (progress * 26)
                                            height : isExpanded ? (secMeta.isEap ? 126 : 92) : 48
                                            anchors.left : parent.left

                                            Behavior on height{
                                                NumberAnimation{ duration : 160; easing.type : Easing.OutQuad }
                                            }

                                            slantLeft : false
                                            slantRight : true
                                            slantOffset : 10 + progress
                                            cornerRadius : 6

                                            property real signalRatio : flakeContainer.getWifiStrength(modelData.text)
                                            property bool isActive : modelData.text === flakeContainer.currentWifiName

                                            boxColor : (netItemMouse.containsMouse && !isExpanded)
                                                   ? Theme.flakeHoverCol
                                                   : (isActive || isExpanded ? Theme.flakeContainerCol : Theme.flakeBg)
                                            borderColor : (isActive || isExpanded || isConnectingThis) ? Theme.flakeAccentCol : Theme.flakeBorderCol
                                            borderWidth : 1
                                            borderTop : true
                                            borderBottom : true
                                            borderLeft : true
                                            borderRight : true

                                            Behavior on boxColor{ ColorAnimation{ duration : 120 } }

                                            onIsExpandedChanged :{
                                                if(!isExpanded){
                                                    passInput.text = ""
                                                    userInput.text = ""
                                                    netRow.showPass = false
                                                }else{
                                                    if(secMeta.isEap){
                                                        userInput.forceActiveFocus()
                                                    }else{
                                                        passInput.forceActiveFocus()
                                                    }
                                                }
                                            }

                                            property bool showPass : false

                                            function submitAuth(){
                                                if(passInput.text.trim() === ""){
                                                    return
                                                }
                                                if(secMeta.isEap && userInput.text.trim() === ""){
                                                    return
                                                }
                                                flakeContainer.connectWithCredentials(
                                                    modelData.text,
                                                    userInput.text.trim(),
                                                    passInput.text,
                                                    secMeta.isEap
                                                )
                                            }

                                            Column{
                                                anchors.fill : parent
                                                spacing : 0

                                                Item{
                                                    width : parent.width
                                                    height : 48

                                                    Row{
                                                        anchors.fill : parent
                                                        anchors.leftMargin : 10
                                                        anchors.rightMargin : 14
                                                        spacing : 8

                                                        Image{
                                                            width : 16; height : 16
                                                            anchors.verticalCenter : parent.verticalCenter
                                                            source :{
                                                                let s = netRow.signalRatio * 100
                                                                if(s >= 75){
                                                                    return "../components/svgs/network/wifi (4).svg"
                                                                }
                                                                if(s >= 50){
                                                                    return "../components/svgs/network/wifi (3).svg"
                                                                }
                                                                if(s >= 25){
                                                                    return "../components/svgs/network/wifi (2).svg"
                                                                }
                                                                return "../components/svgs/network/wifi (1).svg"
                                                            }
                                                        }

                                                        Column{
                                                            anchors.verticalCenter : parent.verticalCenter
                                                            width : parent.width - 68
                                                            spacing : 1

                                                            Text{
                                                                text : modelData.text
                                                                font.pixelSize : 14
                                                                font.bold : netRow.isActive || netRow.isConnectingThis
                                                                font.family : Theme.intFont
                                                                color : netRow.isActive ? Theme.flakeAccentCol : Theme.flakePrimaryTextCol
                                                                elide : Text.ElideRight
                                                                width : parent.width
                                                            }

                                                            Text{
                                                                visible : netRow.isConnectingThis && flakeContainer.connStateText !== ""
                                                                text : flakeContainer.connStateText
                                                                font.pixelSize : 10
                                                                font.bold : true
                                                                font.letterSpacing : 0.8
                                                                font.family : Theme.intFont
                                                                color : Theme.flakeAccentCol
                                                            }
                                                        }

                                                        // sec badge
                                                        Rectangle{
                                                            width : 20
                                                            height : 20
                                                            radius : 4
                                                            anchors.verticalCenter : parent.verticalCenter
                                                            color : Theme.flakeContainerLowCol
                                                            border.color : netRow.secMeta.isSecure ? Theme.flakeAccentCol : Theme.flakeBorderCol
                                                            border.width : 1

                                                            Text{
                                                                anchors.centerIn : parent
                                                                text : netRow.secMeta.isSecure ? "W" : "R"
                                                                font.pixelSize : 11
                                                                font.bold : true
                                                                font.family : Theme.intFont
                                                                color : netRow.secMeta.isSecure ? Theme.flakeAccentCol : Theme.flakeSubTextCol
                                                            }
                                                        }
                                                    }

                                                    MouseArea{
                                                        id : netItemMouse
                                                        anchors.fill : parent
                                                        hoverEnabled : true
                                                        cursorShape : Qt.PointingHandCursor
                                                        onClicked :{
                                                            if(netRow.isActive){
                                                                return
                                                            }
                                                            if(!netRow.secMeta.isSecure || netRow.isSaved){
                                                                flakeContainer.connectSavedOrOpen(modelData.text, modelData)
                                                            }else{
                                                                flakeContainer.expandedSsid = netRow.isExpanded ? "" : modelData.text
                                                            }
                                                        }
                                                    }
                                                }

                                                Column{
                                                    visible : netRow.isExpanded
                                                    width : parent.width - 20
                                                    anchors.horizontalCenter : parent.horizontalCenter
                                                    spacing : 6

                                                    Rectangle{
                                                        visible : netRow.secMeta.isEap
                                                        width : parent.width
                                                        height : 28
                                                        radius : 5
                                                        color : Theme.flakeContainerLowCol
                                                        border.color : userInput.activeFocus ? Theme.flakeAccentCol : Theme.flakeBorderCol
                                                        border.width : 1

                                                        TextInput{
                                                            id : userInput
                                                            anchors.fill : parent
                                                            anchors.leftMargin : 8
                                                            anchors.rightMargin : 8
                                                            verticalAlignment : TextInput.AlignVCenter
                                                            font.pixelSize : 12
                                                            font.family : Theme.intFont
                                                            color : Theme.flakePrimaryTextCol
                                                            clip : true
                                                            KeyNavigation.tab : passInput
                                                            Keys.onReturnPressed :{
                                                                if(activeFocus){
                                                                    passInput.forceActiveFocus()
                                                                }
                                                            }
                                                        }

                                                        Text{
                                                            anchors.left : parent.left
                                                            anchors.leftMargin : 8
                                                            anchors.verticalCenter : parent.verticalCenter
                                                            visible : userInput.text === "" && !userInput.activeFocus
                                                            text : "Username / Identity..."
                                                            font.pixelSize : 11
                                                            font.italic : true
                                                            font.family : Theme.intFont
                                                            color : Theme.flakeSubTextCol
                                                        }
                                                    }

                                                    Row{
                                                        width : parent.width
                                                        height : 28
                                                        spacing : 5

                                                        Rectangle{
                                                            width : parent.width - 96
                                                            height : 28
                                                            radius : 5
                                                            color : Theme.flakeContainerLowCol
                                                            border.color : passInput.activeFocus ? Theme.flakeAccentCol : Theme.flakeBorderCol
                                                            border.width : 1

                                                            TextInput{
                                                                id : passInput
                                                                anchors.fill : parent
                                                                anchors.leftMargin : 8
                                                                anchors.rightMargin : 8
                                                                verticalAlignment : TextInput.AlignVCenter
                                                                font.pixelSize : 12
                                                                font.family : Theme.intFont
                                                                color : Theme.flakePrimaryTextCol
                                                                echoMode : netRow.showPass ? TextInput.Normal : TextInput.Password
                                                                clip : true
                                                                Keys.onReturnPressed :{
                                                                    if(activeFocus){
                                                                        netRow.submitAuth()
                                                                    }
                                                                }
                                                                Keys.onEnterPressed :{
                                                                    if(activeFocus){
                                                                        netRow.submitAuth()
                                                                    }
                                                                }
                                                            }

                                                            Text{
                                                                anchors.left : parent.left
                                                                anchors.leftMargin : 8
                                                                anchors.verticalCenter : parent.verticalCenter
                                                                visible : passInput.text === "" && !passInput.activeFocus
                                                                text : "Password..."
                                                                font.pixelSize : 11
                                                                font.italic : true
                                                                font.family : Theme.intFont
                                                                color : Theme.flakeSubTextCol
                                                            }
                                                        }

                                                        Rectangle{
                                                            width : 34
                                                            height : 28
                                                            radius : 5
                                                            color : eyeMouse.containsMouse ? Theme.flakeHoverCol : Theme.flakeContainerLowCol
                                                            border.color : netRow.showPass ? Theme.flakeAccentCol : Theme.flakeBorderCol
                                                            border.width : 1

                                                            Text{
                                                                anchors.centerIn : parent
                                                                text : netRow.showPass ? "HIDE" : "SHOW"
                                                                font.pixelSize : 9
                                                                font.bold : true
                                                                font.family : Theme.intFont
                                                                color : netRow.showPass ? Theme.flakeAccentCol : Theme.flakeSubTextCol
                                                            }

                                                            MouseArea{
                                                                id : eyeMouse
                                                                anchors.fill : parent
                                                                hoverEnabled : true
                                                                cursorShape : Qt.PointingHandCursor
                                                                onClicked : netRow.showPass = !netRow.showPass
                                                            }
                                                        }

                                                        Rectangle{
                                                            property bool canSubmit : passInput.text.trim() !== "" && (!netRow.secMeta.isEap || userInput.text.trim() !== "")
                                                            width : 52
                                                            height : 28
                                                            radius : 5
                                                            color : !canSubmit
                                                                   ? Theme.flakeContainerLowCol
                                                                   : (joinMouse.containsMouse ? Theme.flakeHoverCol : Theme.flakeAccentCol)
                                                            border.color : canSubmit ? Theme.flakeAccentCol : Theme.flakeBorderCol
                                                            border.width : 1
                                                            opacity : canSubmit ? 1.0 : 0.5

                                                            Text{
                                                                anchors.centerIn : parent
                                                                text : "JOIN"
                                                                font.pixelSize : 10
                                                                font.bold : true
                                                                font.family : Theme.intFont
                                                                color : parent.canSubmit ? Theme.flakeOnAccentTextCol : Theme.flakeSubTextCol
                                                            }

                                                            MouseArea{
                                                                id : joinMouse
                                                                anchors.fill : parent
                                                                hoverEnabled : true
                                                                cursorShape : parent.canSubmit ? Qt.PointingHandCursor : Qt.ForbiddenCursor
                                                                onClicked :{
                                                                    if(parent.canSubmit){
                                                                        netRow.submitAuth()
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
                            }
                        }
                    }
                }
            }

            // subviews
            Column{
                id : inFlakeSubView
                visible : flakeContainer.activeDialog !== ""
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
                            if(flakeContainer.activeDialog === "edit"){
                                return "SAVED PROFILES"
                            }
                            if(flakeContainer.activeDialog === "info"){
                                return "LINK DIAGNOSTICS"
                            }
                            if(flakeContainer.activeDialog === "hidden"){
                                return "JOIN HIDDEN SSID"
                            }
                            if(flakeContainer.activeDialog === "hotspot"){
                                return "WIRELESS HOTSPOT"
                            }
                            return ""
                        }
                        font.pixelSize : 13
                        font.bold : true
                        font.letterSpacing : 1.2
                        font.family : Theme.intFont
                        color : Theme.flakeAccentCol
                        Layout.fillWidth : true
                    }

                    Rectangle{
                        width : 68
                        height : 24
                        radius : 6
                        color : backBtnMouse.containsMouse ? Theme.flakeAccentCol : Theme.flakeContainerCol
                        border.color : backBtnMouse.containsMouse ? Theme.flakeAccentCol : Theme.flakeBorderCol
                        border.width : 1

                        Behavior on color{ ColorAnimation{ duration : 120 } }

                        Text{
                            anchors.centerIn : parent
                            text : "← BACK"
                            font.pixelSize : 10
                            font.bold : true
                            font.family : Theme.intFont
                            color : backBtnMouse.containsMouse ? Theme.flakeOnAccentTextCol : Theme.flakePrimaryTextCol
                        }

                        MouseArea{
                            id : backBtnMouse
                            anchors.fill : parent
                            hoverEnabled : true
                            cursorShape : Qt.PointingHandCursor
                            onClicked : flakeContainer.activeDialog = ""
                        }
                    }
                }

                Rectangle{
                    width : parent.width
                    height : 1
                    color : Theme.flakeBorderCol
                }

                // saved conns
                Flickable{
                    visible : flakeContainer.activeDialog === "edit"
                    width : parent.width
                    height : parent.height - 46
                    contentHeight : savedCol.height
                    clip : true
                    boundsBehavior : Flickable.StopAtBounds
                    boundsMovement : Flickable.StopAtBounds

                    Column{
                        id : savedCol
                        width : parent.width
                        spacing : 6

                        Repeater{
                            model : flakeContainer.savedProfilesList
                            delegate : Rectangle{
                                width : parent.width
                                height : 36
                                radius : 6
                                color : Theme.flakeContainerCol
                                border.color : Theme.flakeBorderCol
                                border.width : 1

                                RowLayout{
                                    anchors.fill : parent
                                    anchors.leftMargin : 12
                                    anchors.rightMargin : 10
                                    spacing : 8

                                    Text{
                                        text : modelData
                                        font.pixelSize : 13
                                        font.bold : true
                                        font.family : Theme.intFont
                                        color : Theme.flakePrimaryTextCol
                                        Layout.fillWidth : true
                                        elide : Text.ElideRight
                                    }

                                    Rectangle{
                                        width : 52; height : 24; radius : 4
                                        color : upProfMouse.containsMouse ? Theme.flakeAccentCol : Theme.flakeContainerLowCol
                                        border.color : Theme.flakeBorderCol; border.width : 1
                                        Text{
                                            anchors.centerIn : parent
                                            text : "UP"
                                            font.pixelSize : 10; font.bold : true; font.family : Theme.intFont
                                            color : upProfMouse.containsMouse ? Theme.flakeOnAccentTextCol : Theme.flakePrimaryTextCol
                                        }
                                        MouseArea{
                                            id : upProfMouse
                                            anchors.fill : parent; hoverEnabled : true; cursorShape : Qt.PointingHandCursor
                                            onClicked :{
                                                flakeContainer.connectSavedOrOpen(modelData, null)
                                                flakeContainer.activeDialog = ""
                                            }
                                        }
                                    }

                                    Rectangle{
                                        width : 64; height : 24; radius : 4
                                        color : delProfMouse.containsMouse ? Theme.flakeErrorCol : Theme.flakeContainerLowCol
                                        border.color : Theme.flakeBorderCol; border.width : 1
                                        Text{
                                            anchors.centerIn : parent
                                            text : "FORGET"
                                            font.pixelSize : 10; font.bold : true; font.family : Theme.intFont
                                            color : delProfMouse.containsMouse ? Theme.flakeOnAccentTextCol : Theme.flakePrimaryTextCol
                                        }
                                        MouseArea{
                                            id : delProfMouse
                                            anchors.fill : parent; hoverEnabled : true; cursorShape : Qt.PointingHandCursor
                                            onClicked :{
                                                osCommand.cmd = "nmcli connection delete id " + flakeContainer.escapeShell(modelData)
                                                osCommand.running = true
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Text{
                            visible : flakeContainer.savedProfilesList.length === 0
                            text : "No saved Wi-Fi profiles found."
                            font.pixelSize : 13
                            color : Theme.flakeSubTextCol
                        }
                    }
                }

                // diag
                GridLayout{
                    visible : flakeContainer.activeDialog === "info"
                    width : parent.width
                    columns : 2
                    rowSpacing : 8
                    columnSpacing : 10

                    Repeater{
                        model : [
                            { k : "ACTIVE SSID", v : flakeContainer.currentWifiName },
                            { k : "HARDWARE MAC", v : flakeContainer.diagInfo.mac },
                            { k : "IPV4 ADDRESS", v : flakeContainer.diagInfo.ip },
                            { k : "GATEWAY IP", v : flakeContainer.diagInfo.gw },
                            { k : "DNS SERVER", v : flakeContainer.diagInfo.dns },
                            { k : "LINK STATE", v : flakeContainer.isWifiConnected ? "ONLINE / LINKED" : "OFFLINE" }
                        ]
                        delegate : Rectangle{
                            Layout.fillWidth : true
                            height : 50
                            radius : 6
                            color : Theme.flakeContainerCol
                            border.color : Theme.flakeBorderCol
                            border.width : 1

                            Column{
                                anchors.verticalCenter : parent.verticalCenter
                                anchors.left : parent.left
                                anchors.leftMargin : 10
                                anchors.right : parent.right
                                anchors.rightMargin : 8
                                spacing : 2

                                Text{
                                    text : modelData.k
                                    font.pixelSize : 10
                                    font.bold : true
                                    font.letterSpacing : 1.0
                                    font.family : Theme.intFont
                                    color : Theme.flakeSubTextCol
                                }
                                Text{
                                    text : modelData.v
                                    font.pixelSize : 12
                                    font.bold : true
                                    font.family : Theme.intFont
                                    color : Theme.flakePrimaryTextCol
                                    elide : Text.ElideRight
                                    width : parent.width
                                }
                            }
                        }
                    }
                }

                // hidden wifi
                Column{
                    visible : flakeContainer.activeDialog === "hidden"
                    width : parent.width
                    spacing : 10

                    Rectangle{
                        width : parent.width; height : 34; radius : 6
                        color : Theme.flakeContainerCol
                        border.color : hiddenSsidInput.activeFocus ? Theme.flakeAccentCol : Theme.flakeBorderCol
                        border.width : 1

                        TextInput{
                            id : hiddenSsidInput
                            anchors.fill : parent; anchors.margins : 8
                            verticalAlignment : TextInput.AlignVCenter
                            font.pixelSize : 13; font.family : Theme.intFont
                            color : Theme.flakePrimaryTextCol
                            clip : true
                            KeyNavigation.tab : hiddenPassInput
                        }
                        Text{
                            anchors.left : parent.left; anchors.leftMargin : 8; anchors.verticalCenter : parent.verticalCenter
                            visible : hiddenSsidInput.text === "" && !hiddenSsidInput.activeFocus
                            text : "Hidden Network SSID..."
                            font.pixelSize : 12; font.italic : true; color : Theme.flakeSubTextCol
                        }
                    }

                    Rectangle{
                        width : parent.width; height : 34; radius : 6
                        color : Theme.flakeContainerCol
                        border.color : hiddenPassInput.activeFocus ? Theme.flakeAccentCol : Theme.flakeBorderCol
                        border.width : 1

                        TextInput{
                            id : hiddenPassInput
                            anchors.fill : parent; anchors.margins : 8
                            verticalAlignment : TextInput.AlignVCenter
                            font.pixelSize : 13; font.family : Theme.intFont
                            color : Theme.flakePrimaryTextCol
                            echoMode : TextInput.Password
                            clip : true
                        }
                        Text{
                            anchors.left : parent.left; anchors.leftMargin : 8; anchors.verticalCenter : parent.verticalCenter
                            visible : hiddenPassInput.text === "" && !hiddenPassInput.activeFocus
                            text : "Password (leave blank if Open)..."
                            font.pixelSize : 12; font.italic : true; color : Theme.flakeSubTextCol
                        }
                    }

                    Rectangle{
                        width : 150; height : 34; radius : 6
                        color : hiddenJoinMouse.containsMouse ? Theme.flakeHoverCol : Theme.flakeAccentCol
                        border.color : Theme.flakeAccentCol; border.width : 1

                        Text{
                            anchors.centerIn : parent
                            text : "CONNECT HIDDEN"
                            font.pixelSize : 11; font.bold : true; font.family : Theme.intFont
                            color : Theme.flakeOnAccentTextCol
                        }

                        MouseArea{
                            id : hiddenJoinMouse
                            anchors.fill : parent; hoverEnabled : true; cursorShape : Qt.PointingHandCursor
                            onClicked :{
                                let s = hiddenSsidInput.text.trim()
                                if(!s){
                                    return
                                }
                                let p = hiddenPassInput.text
                                flakeContainer.connectingSsid = s
                                flakeContainer.connStateText = "CONNECTING HIDDEN..."
                                if(p !== ""){
                                    wifiConnectProc.cmd = "nmcli device wifi connect " + flakeContainer.escapeShell(s) + " password " + flakeContainer.escapeShell(p) + " hidden yes"
                                }else{
                                    wifiConnectProc.cmd = "nmcli device wifi connect " + flakeContainer.escapeShell(s) + " hidden yes"
                                }
                                wifiConnectProc.running = true
                                hiddenSsidInput.text = ""
                                hiddenPassInput.text = ""
                                flakeContainer.activeDialog = ""
                            }
                        }
                    }
                }

                // hotspot
                Column{
                    visible : flakeContainer.activeDialog === "hotspot"
                    width : parent.width
                    spacing : 10

                    Rectangle{
                        width : parent.width; height : 34; radius : 6
                        color : Theme.flakeContainerCol
                        border.color : hsSsidInput.activeFocus ? Theme.flakeAccentCol : Theme.flakeBorderCol
                        border.width : 1

                        TextInput{
                            id : hsSsidInput
                            anchors.fill : parent; anchors.margins : 8
                            verticalAlignment : TextInput.AlignVCenter
                            font.pixelSize : 13; font.family : Theme.intFont
                            color : Theme.flakePrimaryTextCol
                            text : "Flake-AP"
                            clip : true
                        }
                    }

                    Rectangle{
                        width : parent.width; height : 34; radius : 6
                        color : Theme.flakeContainerCol
                        border.color : hsPassInput.activeFocus ? Theme.flakeAccentCol : Theme.flakeBorderCol
                        border.width : 1

                        TextInput{
                            id : hsPassInput
                            anchors.fill : parent; anchors.margins : 8
                            verticalAlignment : TextInput.AlignVCenter
                            font.pixelSize : 13; font.family : Theme.intFont
                            color : Theme.flakePrimaryTextCol
                            clip : true
                        }
                        Text{
                            anchors.left : parent.left; anchors.leftMargin : 8; anchors.verticalCenter : parent.verticalCenter
                            visible : hsPassInput.text === "" && !hsPassInput.activeFocus
                            text : "Hotspot Password (min 8 chars)..."
                            font.pixelSize : 12; font.italic : true; color : Theme.flakeSubTextCol
                        }
                    }

                    Row{
                        spacing : 10

                        Rectangle{
                            property bool validHs : hsSsidInput.text.trim() !== "" && hsPassInput.text.length >= 8
                            width : 140; height : 34; radius : 6
                            color : validHs ? Theme.flakeAccentCol : Theme.flakeContainerLowCol
                            border.color : Theme.flakeBorderCol; border.width : 1
                            opacity : validHs ? 1.0 : 0.5

                            Text{
                                anchors.centerIn : parent
                                text : "START HOTSPOT"
                                font.pixelSize : 11; font.bold : true; font.family : Theme.intFont
                                color : parent.validHs ? Theme.flakeOnAccentTextCol : Theme.flakeSubTextCol
                            }

                            MouseArea{
                                anchors.fill : parent; cursorShape : parent.validHs ? Qt.PointingHandCursor : Qt.ForbiddenCursor
                                onClicked :{
                                    if(!parent.validHs){
                                        return
                                    }
                                    osCommand.cmd = "nmcli device wifi hotspot ssid " + flakeContainer.escapeShell(hsSsidInput.text.trim()) + " password " + flakeContainer.escapeShell(hsPassInput.text)
                                    osCommand.running = true
                                    flakeContainer.activeDialog = ""
                                }
                            }
                        }

                        Rectangle{
                            width : 140; height : 34; radius : 6
                            color : Theme.flakeErrorCol
                            border.color : Theme.flakeBorderCol; border.width : 1

                            Text{
                                anchors.centerIn : parent
                                text : "STOP HOTSPOT"
                                font.pixelSize : 11; font.bold : true; font.family : Theme.intFont
                                color : Theme.flakeOnAccentTextCol
                            }

                            MouseArea{
                                anchors.fill : parent; cursorShape : Qt.PointingHandCursor
                                onClicked :{
                                    osCommand.cmd = "nmcli connection down id Hotspot 2>/dev/null || nmcli device disconnect wlan0 2>/dev/null"
                                    osCommand.running = true
                                    flakeContainer.activeDialog = ""
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}