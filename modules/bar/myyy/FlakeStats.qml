import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "../../.."

Item{
    id : flakeStatsContainer
    width : parent ? parent.width : 640
    height : parent ? parent.height : 305
    anchors.horizontalCenter : parent.horizontalCenter
    anchors.top : parent.top

    // dims
    readonly property int desiredWidth : 640
    readonly property int desiredHeight : 305

    property bool exitStatus : false
    anchors.topMargin : (flakeWindow.visible && !exitStatus) ? 0 : -450

    Behavior on anchors.topMargin{
        enabled : flakeStatsContainer.visible
        NumberAnimation{
            duration : 160
            easing.type : Easing.OutCubic
        }
    }

    // cpu
    property string cpuModelName : "CPU"
    property real cpuTarget : 0.0
    property real cpuAnimated : cpuTarget
    property string cpuTempText : "--°C"
    property double prevCpuTotal : 0
    property double prevCpuIdle : 0

    Behavior on cpuAnimated{
        NumberAnimation{ duration : 450; easing.type : Easing.OutCubic }
    }

    // gpu
    property string gpuModelName : "GPU"
    property real gpuVramTarget : 0.0
    property real gpuVramAnimated : gpuVramTarget
    property string gpuVramText : "0.0/0.0 GB"
    property string gpuTempText : "--°C"

    Behavior on gpuVramAnimated{
        NumberAnimation{ duration : 450; easing.type : Easing.OutCubic }
    }

    // ram
    property real ramTarget : 0.0
    property real ramAnimated : ramTarget
    property string ramDetailText : "0.0 / 0.0 GB"

    Behavior on ramAnimated{
        NumberAnimation{ duration : 450; easing.type : Easing.OutCubic }
    }

    // fan
    property string fanRpmText : "0 RPM"

    // net
    property double prevRxBytes : 0
    property double prevTxBytes : 0
    property real rxSpeedBps : 0
    property real txSpeedBps : 0
    property string rxSpeedText : "0 KB/s"
    property string txSpeedText : "0 KB/s"

    // pulse buf
    property var netPulseHistory : [
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    ]
    property real wavePhase : 0.0

    function formatBytesPerSec(bps){
        if(bps >= 1024 * 1024){
            return (bps / (1024 * 1024)).toFixed(1) + " MB/s"
        }
        return Math.round(bps / 1024) + " KB/s"
    }

    // hw procs
    Process{
        id : cpuNameProc
        command : ["bash", "-c", "awk -F: '/model name/ {gsub(/\\(R\\)|\\(TM\\)|CPU|@.*$/, \"\", $2); gsub(/^[ \\t]+|[ \\t]+$/, \"\", $2); gsub(/[ \\t]+/, \" \", $2); print $2; exit}' /proc/cpuinfo"]
        stdout : SplitParser{
            onRead : data => {
                if(data && data.trim() !== ""){
                    flakeStatsContainer.cpuModelName = data.trim()
                }
            }
        }
    }

    Process{
        id : gpuNameProc
        command : ["bash", "-c", "nvidia-smi --query-gpu=name --format=csv,noheader 2>/dev/null | head -n1 || lspci | grep -iE 'vga|3d' | sed -E 's/.*\\[(.*)\\].*/\\1/' | head -n1"]
        stdout : SplitParser{
            onRead : data => {
                if(data && data.trim() !== ""){
                    flakeStatsContainer.gpuModelName = data.trim()
                }
            }
        }
    }

    Process{
        id : btopLauncher
        command : ["bash", "-c", "command -v kitty >/dev/null && kitty -e btop --force-utf || ${TERMINAL:-xterm} -e btop --force-utf"]
    }

    Component.onCompleted :{
        cpuNameProc.running = true
        gpuNameProc.running = true
    }

    // cpu poll
    Process{
        id : cpuProc
        command : ["head", "-n", "1", "/proc/stat"]
        stdout : SplitParser{
            onRead : data => {
                if(!data){
                    return
                }
                let parts = data.trim().split(/\s+/)
                if(parts.length < 5){
                    return
                }

                let user = parseFloat(parts[1]) || 0
                let nice = parseFloat(parts[2]) || 0
                let sys  = parseFloat(parts[3]) || 0
                let idle = parseFloat(parts[4]) || 0
                let iow  = parseFloat(parts[5]) || 0
                let irq  = parseFloat(parts[6]) || 0
                let sirq = parseFloat(parts[7]) || 0

                let total = user + nice + sys + idle + iow + irq + sirq
                let idleTime = idle + iow

                if(flakeStatsContainer.prevCpuTotal > 0){
                    let totalDiff = total - flakeStatsContainer.prevCpuTotal
                    let idleDiff  = idleTime - flakeStatsContainer.prevCpuIdle
                    if(totalDiff > 0){
                        flakeStatsContainer.cpuTarget = Math.max(0, Math.min(1, (totalDiff - idleDiff) / totalDiff))
                    }
                }
                flakeStatsContainer.prevCpuTotal = total
                flakeStatsContainer.prevCpuIdle = idleTime
            }
        }
    }

    // cpu temp
    Process{
        id : tempProc
        command : ["bash", "-c", "/usr/bin/sensors 2>/dev/null | grep -A 2 'acpitz' | awk '/temp1/ {print $2}' | tr -d '+' | head -n 1"]
        stdout : SplitParser{
            onRead : data => {
                if(data && data.trim() !== ""){
                    flakeStatsContainer.cpuTempText = data.trim()
                }
            }
        }
    }

    // gpu poll
    Process{
        id : gpuProc
        command : ["bash", "-c", "nvidia-smi --query-gpu=temperature.gpu,memory.used,memory.total --format=csv,noheader,nounits 2>/dev/null | head -n1"]
        stdout : SplitParser{
            onRead : data => {
                if(!data){
                    return
                }
                let parts = data.trim().split(",")
                if(parts.length < 3){
                    return
                }

                let temp       = parseFloat(parts[0]) || 0
                let memUsedMb  = parseFloat(parts[1]) || 0
                let memTotalMb = parseFloat(parts[2]) || 0

                flakeStatsContainer.gpuTempText = Math.round(temp) + "°C"

                if(memTotalMb > 0){
                    flakeStatsContainer.gpuVramTarget = Math.max(0, Math.min(1, memUsedMb / memTotalMb))
                    let usedGb  = (memUsedMb / 1024).toFixed(1)
                    let totalGb = (memTotalMb / 1024).toFixed(1)
                    flakeStatsContainer.gpuVramText = usedGb + "/" + totalGb + " GB"
                }
            }
        }
    }

    // ram poll
    Process{
        id : ramProc
        command : ["bash", "-c", "awk '/MemTotal|MemAvailable/ {print $1, $2}' /proc/meminfo | tr '\\n' ' '"]
        stdout : SplitParser{
            onRead : data => {
                if(!data){
                    return
                }
                let totalMatch = data.match(/MemTotal:\s+(\d+)/)
                let availMatch = data.match(/MemAvailable:\s+(\d+)/)
                if(!totalMatch || !availMatch){
                    return
                }

                let totalKb = parseFloat(totalMatch[1])
                let availKb = parseFloat(availMatch[1])
                let usedKb  = Math.max(0, totalKb - availKb)

                if(totalKb > 0){
                    flakeStatsContainer.ramTarget = Math.max(0, Math.min(1, usedKb / totalKb))
                    let usedGb  = (usedKb / (1024 * 1024)).toFixed(1)
                    let totalGb = (totalKb / (1024 * 1024)).toFixed(1)
                    flakeStatsContainer.ramDetailText = usedGb + " / " + totalGb + " GB"
                }
            }
        }
    }

    // fan poll
    Process{
        id : fanProc
        command : ["bash", "-c", "cat /sys/class/hwmon/hwmon*/fan*_input 2>/dev/null | awk '$1 > 0 {print $1; exit}' || sensors 2>/dev/null | awk '/fan[0-9]+:/ && $2 > 0 {print $2; exit}'"]
        stdout : SplitParser{
            onRead : data => {
                let val = parseInt(data.trim())
                if(!isNaN(val) && val > 0){
                    flakeStatsContainer.fanRpmText = val + " RPM"
                }else{
                    flakeStatsContainer.fanRpmText = "0 RPM"
                }
            }
        }
    }

    // net poll
    Process{
        id : netProc
        command : ["bash", "-c", "awk 'NR>2 && $1 !~ /^lo:/ {rx+=$2; tx+=$10} END {print rx, tx}' /proc/net/dev"]
        stdout : SplitParser{
            onRead : data => {
                if(!data){
                    return
                }
                let parts = data.trim().split(/\s+/)
                if(parts.length < 2){
                    return
                }

                let rx = parseFloat(parts[0]) || 0
                let tx = parseFloat(parts[1]) || 0

                if(flakeStatsContainer.prevRxBytes > 0){
                    let rxRate = Math.max(0, rx - flakeStatsContainer.prevRxBytes)
                    let txRate = Math.max(0, tx - flakeStatsContainer.prevTxBytes)
                    flakeStatsContainer.rxSpeedBps = rxRate
                    flakeStatsContainer.txSpeedBps = txRate
                    flakeStatsContainer.rxSpeedText = flakeStatsContainer.formatBytesPerSec(rxRate)
                    flakeStatsContainer.txSpeedText = flakeStatsContainer.formatBytesPerSec(txRate)
                }
                flakeStatsContainer.prevRxBytes = rx
                flakeStatsContainer.prevTxBytes = tx
            }
        }
    }

    Timer{
        id : statsPoller
        interval : 1000
        running : flakeStatsContainer.visible
        repeat : true
        triggeredOnStart : true
        onTriggered :{
            cpuProc.running = true
            tempProc.running = true
            gpuProc.running = true
            ramProc.running = true
            fanProc.running = true
            netProc.running = true
        }
    }

    // pulse timer
    Timer{
        id : pulseSampler
        interval : 45
        running : flakeStatsContainer.visible
        repeat : true
        onTriggered :{
            let totalRate = flakeStatsContainer.rxSpeedBps + flakeStatsContainer.txSpeedBps

            let rawNorm = totalRate > 256
                ? Math.min(1.0, Math.log10(totalRate / 256) / 4.3)
                : 0.0

            let spikeGain = Math.pow(rawNorm, 0.65)
            let phaseStep = 0.24 + (spikeGain * 0.72)
            flakeStatsContainer.wavePhase += phaseStep

            let cycle = flakeStatsContainer.wavePhase % (Math.PI * 2)
            let beat = 0.0

            if(cycle < 0.65){
                beat = Math.sin((cycle / 0.65) * Math.PI) * (0.10 + spikeGain * 0.88)
            }else if(cycle > 0.80 && cycle < 1.25){
                beat = -Math.sin(((cycle - 0.80) / 0.45) * Math.PI) * (0.06 + spikeGain * 0.62)
            }else{
                beat = Math.sin(flakeStatsContainer.wavePhase * 2.3) * (0.015 + spikeGain * 0.14)
            }

            let nextBuf = flakeStatsContainer.netPulseHistory.slice(1)
            nextBuf.push(beat)
            flakeStatsContainer.netPulseHistory = nextBuf
            netPulseCanvas.requestPaint()
        }
    }

    MouseArea{
        anchors.fill : parent
        acceptedButtons : Qt.AllButtons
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

            Column{
                anchors.fill : parent
                anchors.topMargin : 12
                anchors.bottomMargin : 14
                spacing : 9

                // top strip
                RowLayout{
                    width : parent.width
                    height : 26

                    FlakeShape{
                        width : 155
                        height : 26
                        slantLeft : true
                        slantRight : true
                        slantOffset : 8
                        cornerRadius : 5
                        boxColor : Theme.flakeContainerCol
                        borderColor : Theme.flakeBorderCol
                        borderWidth : 1
                        borderTop : true
                        borderBottom : true
                        borderLeft : true
                        borderRight : true

                        Row{
                            anchors.centerIn : parent
                            spacing : 6

                            Rectangle{
                                width : 7; height : 7; radius : 3.5
                                anchors.verticalCenter : parent.verticalCenter
                                color : flakeStatsContainer.fanRpmText !== "0 RPM"
                                       ? Theme.flakeActiveIndicator
                                       : Theme.flakeSubTextCol
                            }

                            Text{
                                text : "FAN  " + flakeStatsContainer.fanRpmText
                                font.pixelSize : 11
                                font.bold : true
                                font.letterSpacing : 0.9
                                font.family : Theme.intFont
                                color : Theme.flakePrimaryTextCol
                            }
                        }
                    }

                    Item{ Layout.fillWidth : true }

                    FlakeShape{
                        width : 112
                        height : 26
                        slantLeft : true
                        slantRight : true
                        slantOffset : 8
                        cornerRadius : 5
                        boxColor : btopMouse.containsMouse ? Theme.flakeAccentCol : Theme.flakeContainerCol
                        borderColor : btopMouse.containsMouse ? Theme.flakeAccentCol : Theme.flakeBorderCol
                        borderWidth : 1
                        borderTop : true
                        borderBottom : true
                        borderLeft : true
                        borderRight : true

                        Text{
                            anchors.centerIn : parent
                            text : "OPEN BTOP"
                            font.pixelSize : 11
                            font.bold : true
                            font.letterSpacing : 1.0
                            font.family : Theme.intFont
                            color : btopMouse.containsMouse ? Theme.flakeOnAccentTextCol : Theme.flakePrimaryTextCol
                        }

                        MouseArea{
                            id : btopMouse
                            anchors.fill : parent
                            hoverEnabled : true
                            cursorShape : Qt.PointingHandCursor
                            onClicked :{
                                btopLauncher.running = true
                                flakeWindow.visible = false
                            }
                        }
                    }
                }

                // cpu bar
                Column{
                    width : parent.width
                    spacing : 4

                    RowLayout{
                        width : parent.width
                        spacing : 6

                        Text{
                            text : flakeStatsContainer.cpuModelName
                            font.pixelSize : 12
                            font.bold : true
                            font.letterSpacing : 0.6
                            font.family : Theme.intFont
                            color : Theme.flakeSubTextCol
                            elide : Text.ElideRight
                            Layout.fillWidth : true
                        }

                        Text{
                            text : Math.round(flakeStatsContainer.cpuAnimated * 100) + "%"
                            font.pixelSize : 13
                            font.bold : true
                            font.family : Theme.intFont
                            color : flakeStatsContainer.cpuAnimated > 0.85 ? Theme.flakeErrorCol : Theme.flakeAccentCol
                        }

                        Text{
                            text : "•"
                            font.pixelSize : 11
                            color : Theme.flakeSubTextCol
                        }

                        Text{
                            text : flakeStatsContainer.cpuTempText
                            font.pixelSize : 12
                            font.bold : true
                            font.family : Theme.intFont
                            color : Theme.flakePrimaryTextCol
                        }
                    }

                    Item{
                        width : parent.width
                        height : 19

                        FlakeShape{
                            id : cpuTrack
                            anchors.fill : parent
                            slantLeft : true
                            slantRight : true
                            slantOffset : 10
                            cornerRadius : 5
                            boxColor : Theme.flakeContainerLowCol
                            borderColor : Theme.flakeBorderCol
                            borderWidth : 1
                            borderTop : true
                            borderBottom : true
                            borderLeft : true
                            borderRight : true
                        }

                        Item{
                            anchors.left : parent.left
                            anchors.top : parent.top
                            anchors.bottom : parent.bottom
                            width : cpuTrack.width * flakeStatsContainer.cpuAnimated
                            clip : true

                            FlakeShape{
                                width : cpuTrack.width
                                height : cpuTrack.height
                                slantLeft : true
                                slantRight : true
                                slantOffset : 10
                                cornerRadius : 5
                                boxColor : flakeStatsContainer.cpuAnimated > 0.85 ? Theme.flakeErrorCol : Theme.flakeAccentCol
                            }
                        }
                    }
                }

                // gpu bar
                Column{
                    width : parent.width
                    spacing : 4

                    RowLayout{
                        width : parent.width
                        spacing : 6

                        Text{
                            text : flakeStatsContainer.gpuModelName
                            font.pixelSize : 12
                            font.bold : true
                            font.letterSpacing : 0.6
                            font.family : Theme.intFont
                            color : Theme.flakeSubTextCol
                            elide : Text.ElideRight
                            Layout.fillWidth : true
                        }

                        // vram
                        Text{
                            text : "VRAM " + Math.round(flakeStatsContainer.gpuVramAnimated * 100) + "%"
                            font.pixelSize : 13
                            font.bold : true
                            font.family : Theme.intFont
                            color : flakeStatsContainer.gpuVramAnimated > 0.85 ? Theme.flakeErrorCol : Theme.flakeAccentCol
                        }

                        Text{
                            text : "•"
                            font.pixelSize : 11
                            color : Theme.flakeSubTextCol
                        }

                        Text{
                            text : flakeStatsContainer.gpuVramText
                            font.pixelSize : 12
                            font.bold : true
                            font.family : Theme.intFont
                            color : Theme.flakePrimaryTextCol
                        }

                        Text{
                            text : "•"
                            font.pixelSize : 11
                            color : Theme.flakeSubTextCol
                        }

                        Text{
                            text : flakeStatsContainer.gpuTempText
                            font.pixelSize : 12
                            font.bold : true
                            font.family : Theme.intFont
                            color : Theme.flakePrimaryTextCol
                        }
                    }

                    Item{
                        width : parent.width
                        height : 19

                        FlakeShape{
                            id : gpuTrack
                            anchors.fill : parent
                            slantLeft : true
                            slantRight : true
                            slantOffset : 10
                            cornerRadius : 5
                            boxColor : Theme.flakeContainerLowCol
                            borderColor : Theme.flakeBorderCol
                            borderWidth : 1
                            borderTop : true
                            borderBottom : true
                            borderLeft : true
                            borderRight : true
                        }

                        Item{
                            anchors.left : parent.left
                            anchors.top : parent.top
                            anchors.bottom : parent.bottom
                            width : gpuTrack.width * flakeStatsContainer.gpuVramAnimated
                            clip : true

                            FlakeShape{
                                width : gpuTrack.width
                                height : gpuTrack.height
                                slantLeft : true
                                slantRight : true
                                slantOffset : 10
                                cornerRadius : 5
                                boxColor : flakeStatsContainer.gpuVramAnimated > 0.85 ? Theme.flakeErrorCol : Theme.flakeAccentCol
                            }
                        }
                    }
                }

                // ram bar
                Column{
                    width : parent.width
                    spacing : 4

                    RowLayout{
                        width : parent.width
                        spacing : 6

                        Text{
                            text : "RAM"
                            font.pixelSize : 12
                            font.bold : true
                            font.letterSpacing : 1.2
                            font.family : Theme.intFont
                            color : Theme.flakeSubTextCol
                            Layout.fillWidth : true
                        }

                        Text{
                            text : Math.round(flakeStatsContainer.ramAnimated * 100) + "%"
                            font.pixelSize : 13
                            font.bold : true
                            font.family : Theme.intFont
                            color : flakeStatsContainer.ramAnimated > 0.85 ? Theme.flakeErrorCol : Theme.flakeAccentCol
                        }

                        Text{
                            text : "•"
                            font.pixelSize : 11
                            color : Theme.flakeSubTextCol
                        }

                        Text{
                            text : flakeStatsContainer.ramDetailText
                            font.pixelSize : 12
                            font.bold : true
                            font.family : Theme.intFont
                            color : Theme.flakePrimaryTextCol
                        }
                    }

                    Item{
                        width : parent.width
                        height : 19

                        FlakeShape{
                            id : ramTrack
                            anchors.fill : parent
                            slantLeft : true
                            slantRight : true
                            slantOffset : 10
                            cornerRadius : 5
                            boxColor : Theme.flakeContainerLowCol
                            borderColor : Theme.flakeBorderCol
                            borderWidth : 1
                            borderTop : true
                            borderBottom : true
                            borderLeft : true
                            borderRight : true
                        }

                        Item{
                            anchors.left : parent.left
                            anchors.top : parent.top
                            anchors.bottom : parent.bottom
                            width : ramTrack.width * flakeStatsContainer.ramAnimated
                            clip : true

                            FlakeShape{
                                width : ramTrack.width
                                height : ramTrack.height
                                slantLeft : true
                                slantRight : true
                                slantOffset : 10
                                cornerRadius : 5
                                boxColor : flakeStatsContainer.ramAnimated > 0.85 ? Theme.flakeErrorCol : Theme.flakeAccentCol
                            }
                        }
                    }
                }

                // net pulse
                Column{
                    width : parent.width
                    spacing : 4

                    RowLayout{
                        width : parent.width
                        spacing : 6

                        Text{
                            text : "NET PULSE"
                            font.pixelSize : 12
                            font.bold : true
                            font.letterSpacing : 1.2
                            font.family : Theme.intFont
                            color : Theme.flakeSubTextCol
                            Layout.fillWidth : true
                        }

                        Text{
                            text : "↓ " + flakeStatsContainer.rxSpeedText
                            font.pixelSize : 12
                            font.bold : true
                            font.family : Theme.intFont
                            color : Theme.flakeActiveIndicator
                        }

                        Text{
                            text : "•"
                            font.pixelSize : 11
                            color : Theme.flakeSubTextCol
                        }

                        Text{
                            text : "↑ " + flakeStatsContainer.txSpeedText
                            font.pixelSize : 12
                            font.bold : true
                            font.family : Theme.intFont
                            color : Theme.flakeAccentCol
                        }
                    }

                    FlakeShape{
                        width : parent.width
                        height : 44
                        slantLeft : true
                        slantRight : true
                        slantOffset : 14
                        cornerRadius : 6
                        boxColor : Theme.flakeContainerLowCol
                        borderColor : Theme.flakeBorderCol
                        borderWidth : 1
                        borderTop : true
                        borderBottom : true
                        borderLeft : true
                        borderRight : true

                        Canvas{
                            id : netPulseCanvas
                            anchors.fill : parent
                            anchors.leftMargin : 6
                            anchors.rightMargin : 6
                            anchors.topMargin : 3
                            anchors.bottomMargin : 3

                            onPaint :{
                                let ctx = getContext("2d")
                                ctx.clearRect(0, 0, width, height)

                                let buf = flakeStatsContainer.netPulseHistory
                                if(!buf || buf.length < 2){
                                    return
                                }

                                let midY = height * 0.56
                                let ampScale = height * 0.48
                                let stepX = width / (buf.length - 1)

                                // centerline
                                ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.08)
                                ctx.lineWidth = 1
                                ctx.beginPath()
                                ctx.moveTo(0, midY)
                                ctx.lineTo(width, midY)
                                ctx.stroke()

                                // wave
                                ctx.strokeStyle = Theme.flakeAccentCol
                                ctx.lineWidth = 2
                                ctx.lineJoin = "round"
                                ctx.lineCap = "round"
                                ctx.beginPath()

                                for(let i = 0; i < buf.length; i++){
                                    let x = i * stepX
                                    let y = midY - (buf[i] * ampScale)
                                    if(i === 0){
                                        ctx.moveTo(x, y)
                                    }else{
                                        ctx.lineTo(x, y)
                                    }
                                }
                                ctx.stroke()

                                // dot
                                let lastX = (buf.length - 1) * stepX
                                let lastY = midY - (buf[buf.length - 1] * ampScale)
                                ctx.fillStyle = Theme.flakeActiveIndicator
                                ctx.beginPath()
                                ctx.arc(lastX - 1, lastY, 3, 0, Math.PI * 2)
                                ctx.fill()
                            }
                        }
                    }
                }
            }
        }
    }
}