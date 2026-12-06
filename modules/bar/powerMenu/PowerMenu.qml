import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import "../myyy"
import "../../.."

Item{
    id : powerMenuAnchorMain
    anchors.fill : parent
    property bool visibility : false

    Process{
        id : osCommand
        property string cmd : ""
        command : ["bash", "-c", cmd]
    }

    // corner indicator
    Rectangle{
        width : 3
        height : parent.height - 10
        anchors.left : parent.left
        anchors.verticalCenter : parent.verticalCenter
        radius : 1.5
        // color : powerMenuAnchorMain.visibility
        //     ? Theme.invArrowshapeCol
        //     : (cornerMouse.containsMouse ? Qt.alpha(Theme.invArrowshapeCol, 0.85) : Qt.alpha(Theme.invArrowshapeCol, 0.35))
        color : "transparent"

        Behavior on color{
            ColorAnimation{ duration : 150; easing.type : Easing.OutCubic }
        }
    }

    // toggle
    MouseArea{
        id : cornerMouse
        anchors.fill : parent
        hoverEnabled : true
        cursorShape : Qt.PointingHandCursor
        onClicked :{
            closeTimer.stop()
            powerMenuAnchorMain.visibility = !powerMenuAnchorMain.visibility
        }
    }

    PanelWindow{
        id : powerCenterMain
        anchors{
            left : true
            top : true
        }
        margins{
            left : 0
            top : 38
        }

        readonly property int drawerW : 274
        readonly property int drawerH : 164

        implicitWidth : drawerW
        implicitHeight : drawerH
        color : "transparent"
        exclusionMode : ExclusionMode.Ignore
        visible : powerMenuAnchorMain.visibility || drawerSlide.xOffset > -(drawerW - 2)

        WlrLayershell.layer : WlrLayer.Overlay
        WlrLayershell.keyboardFocus : powerMenuAnchorMain.visibility
            ? WlrKeyboardFocus.OnDemand
            : WlrKeyboardFocus.None

        // header state
        property string activeLabel : "Power Menu"
        property string activeHint : ""
        property color activeAccent : Theme.invArrowshapeCol
        property real activeHoldProgress : 0.0

        function resetHeader(){
            activeLabel = "Power Menu"
            activeHint = ""
            activeAccent = Theme.invArrowshapeCol
            activeHoldProgress = 0.0
        }

        function triggerCommand(cmdStr){
            osCommand.cmd = cmdStr
            osCommand.running = true
            powerMenuAnchorMain.visibility = false
        }

        onVisibleChanged :{
            if(visible){
                drawerKeyScope.forceActiveFocus()
                resetHeader()
            }else{
                closeTimer.stop()
            }
        }

        Timer{
            id : closeTimer
            interval : 420
            onTriggered :{
                if(!drawerHover.hovered && !cornerMouse.containsMouse && powerCenterMain.activeHoldProgress === 0){
                    powerMenuAnchorMain.visibility = false
                }
            }
        }

        // slide container
        Item{
            id : drawerSlide
            width : powerCenterMain.drawerW
            height : powerCenterMain.drawerH

            property real xOffset : powerMenuAnchorMain.visibility ? 0 : -(powerCenterMain.drawerW + 4)
            Behavior on xOffset{
                NumberAnimation{
                    duration : 260
                    easing.type : Easing.OutQuint
                }
            }

            transform : Translate{
                x : drawerSlide.xOffset
            }

            Item{
                id : drawerKeyScope
                anchors.fill : parent
                focus : true

                Keys.onEscapePressed : (event) => {
                    powerMenuAnchorMain.visibility = false
                    event.accepted = true
                }
            }

            HoverHandler{
                id : drawerHover
                onHoveredChanged :{
                    if(hovered){
                        closeTimer.stop()
                    }else{
                        closeTimer.restart()
                    }
                }
            }

            readonly property real slantCut : 26
            readonly property real cornerR : 12
            readonly property real diagLen : Math.hypot(slantCut, height)
            readonly property real qStartX : (width - slantCut) + cornerR * (slantCut / diagLen)
            readonly property real qStartY : height - cornerR * (height / diagLen)

            // bg art
            Item{
                id : bgArtSource
                anchors.fill : parent
                visible : false

                Rectangle{
                    anchors.fill : parent
                    color : Theme.flakeBg
                }

                Image{
                    anchors.fill : parent
                    source : "/home/therookie/Alliance2.0/Preservence/Utility OG/Pictures/D0UXGhbW0AI7KWS.jpg"
                    fillMode : Image.PreserveAspectCrop
                    smooth : true
                    asynchronous : true
                    opacity : 0.42
                    layer.enabled : true
                    layer.effect : MultiEffect{
                        blurEnabled : true
                        blurMax : 6
                        blur : 0.35
                        contrast : 0.22
                        saturation : 0.30
                        colorization : Theme.intcolorization
                        colorizationColor : Theme.intcolorizationCol
                    }
                }

                Rectangle{
                    anchors.fill : parent
                    color : Theme.flakeBg
                    opacity : 0.56
                }
            }

            // mask
            Shape{
                id : drawerMask
                anchors.fill : parent
                visible : false
                antialiasing : true
                layer.enabled : true
                preferredRendererType : Shape.CurveRenderer

                ShapePath{
                    fillColor : "black"
                    strokeWidth : 0

                    startX : 0; startY : 0
                    PathLine{ x : drawerSlide.width; y : 0 }
                    PathLine{ x : drawerSlide.qStartX; y : drawerSlide.qStartY }
                    PathQuad{
                        x : drawerSlide.width - drawerSlide.slantCut - drawerSlide.cornerR
                        y : drawerSlide.height
                        controlX : drawerSlide.width - drawerSlide.slantCut
                        controlY : drawerSlide.height
                    }
                    PathLine{ x : 0; y : drawerSlide.height }
                    PathLine{ x : 0; y : 0 }
                }
            }

            MultiEffect{
                anchors.fill : parent
                source : bgArtSource
                maskEnabled : true
                maskSource : drawerMask
            }

            // border
            Shape{
                anchors.fill : parent
                antialiasing : true
                preferredRendererType : Shape.CurveRenderer

                ShapePath{
                    fillColor : "transparent"
                    strokeWidth : 1.5
                    strokeColor : powerCenterMain.activeHoldProgress > 0
                        ? powerCenterMain.activeAccent
                        : Theme.invArrowshapeCol
                    joinStyle : ShapePath.MiterJoin

                    startX : 0; startY : 0.75
                    PathLine{ x : drawerSlide.width - 0.75; y : 0.75 }
                    PathLine{ x : drawerSlide.qStartX - 0.5; y : drawerSlide.qStartY }
                    PathQuad{
                        x : drawerSlide.width - drawerSlide.slantCut - drawerSlide.cornerR
                        y : drawerSlide.height - 0.75
                        controlX : drawerSlide.width - drawerSlide.slantCut - 0.5
                        controlY : drawerSlide.height - 0.75
                    }
                    PathLine{ x : 0; y : drawerSlide.height - 0.75 }
                }
            }

            Column{
                anchors.fill : parent
                anchors.leftMargin : 12
                anchors.rightMargin : 28
                anchors.topMargin : 12
                anchors.bottomMargin : 12
                spacing : 10

                // status bar
                Item{
                    width : parent.width
                    height : 22

                    Text{
                        anchors.left : parent.left
                        anchors.verticalCenter : parent.verticalCenter
                        text : powerCenterMain.activeLabel
                        font.family : Theme.fontFamily
                        font.pixelSize : 11
                        font.weight : Font.Black
                        font.letterSpacing : 0.4
                        color : Theme.flakePrimaryTextCol
                    }

                    Text{
                        visible : powerCenterMain.activeHint !== ""
                        anchors.right : parent.right
                        anchors.verticalCenter : parent.verticalCenter
                        text : powerCenterMain.activeHint
                        font.family : Theme.fontFamily
                        font.pixelSize : 9
                        font.weight : Font.Bold
                        color : powerCenterMain.activeHoldProgress > 0
                            ? powerCenterMain.activeAccent
                            : Theme.flakeSubTextCol
                    }

                    // hold track
                    Rectangle{
                        anchors.bottom : parent.bottom
                        width : parent.width
                        height : 2
                        radius : 1
                        color : Qt.alpha(Theme.flakeBorderCol, 0.35)

                        Rectangle{
                            height : parent.height
                            radius : 1
                            width : parent.width * powerCenterMain.activeHoldProgress
                            color : powerCenterMain.activeAccent
                        }
                    }
                }

                // grid
                Grid{
                    columns : 4
                    rowSpacing : 10
                    columnSpacing : 10
                    anchors.horizontalCenter : parent.horizontalCenter

                    // poweroff
                    PowerActionTile{
                        label : "POWER OFF"
                        iconSource : "svgs/powerOff.svg"
                        holdMs : 1100
                        accentColor : Theme.flakeErrorCol
                        cmd : "systemctl poweroff"
                    }

                    // reboot
                    PowerActionTile{
                        label : "RESTART"
                        iconSource : "svgs/restart.svg"
                        holdMs : 1100
                        accentColor : Theme.invArrowshapeCol
                        cmd : "systemctl reboot"
                    }

                    // suspend
                    PowerActionTile{
                        label : "SUSPEND"
                        iconSource : "svgs/suspend.svg"
                        holdMs : 550
                        accentColor : Theme.invArrowshapeCol
                        cmd : "systemctl suspend"
                    }

                    // hibernate
                    PowerActionTile{
                        label : "HIBERNATE"
                        iconSource : "svgs/stasis.svg"
                        holdMs : 550
                        accentColor : Theme.invArrowshapeCol
                        cmd : "systemctl hibernate"
                    }

                    // lock
                    PowerActionTile{
                        label : "LOCK"
                        iconSource : "svgs/lock.svg"
                        holdMs : 0
                        accentColor : Theme.invArrowshapeCol
                        cmd : "loginctl lock-session"
                    }

                    // reload
                    PowerActionTile{
                        label : "RELOAD ALL"
                        iconSource : "svgs/hyprReload.svg"
                        holdMs : 0
                        accentColor : Theme.invArrowshapeCol
                        cmd : "hyprctl reload; setsid -f sh -c 'pkill -x quickshell; sleep 0.25; quickshell' >/dev/null 2>&1"
                    }

                    // kill
                    PowerActionTile{
                        label : "KILL APP"
                        iconSource : "svgs/killall.svg"
                        holdMs : 0
                        accentColor : Theme.flakeErrorCol
                        cmd : "hyprctl kill"
                    }

                    // exit wm
                    PowerActionTile{
                        label : "EXIT WM"
                        iconSource : "svgs/crash.svg"
                        holdMs : 0
                        accentColor : Theme.flakeErrorCol
                        cmd : "hyprctl dispatch exit"
                    }
                }
            }
        }
    }

    // action tile
    component PowerActionTile : Rectangle{
        id : tile
        property string label : ""
        property url iconSource : ""
        property int holdMs : 0
        property color accentColor : Theme.invArrowshapeCol
        property string cmd : ""

        property real holdProgress : 0.0
        property bool isHolding : false

        width : 50
        height : 50
        radius : 9
        clip : true

        color : tileMouse.containsMouse
            ? Qt.alpha(Theme.flakeHoverCol, 0.92)
            : Qt.alpha(Theme.flakeContainerCol, 0.85)
        border.width : 1
        border.color : (tile.isHolding || tileMouse.containsMouse)
            ? tile.accentColor
            : Qt.alpha(Theme.flakeBorderCol, 0.7)

        scale : tileMouse.pressed ? 0.93 : (tileMouse.containsMouse ? 1.04 : 1.0)

        Behavior on color{ ColorAnimation{ duration : 130; easing.type : Easing.OutCubic } }
        Behavior on border.color{ ColorAnimation{ duration : 130; easing.type : Easing.OutCubic } }
        Behavior on scale{ NumberAnimation{ duration : 130; easing.type : Easing.OutBack } }

        // hold fill
        Rectangle{
            anchors.left : parent.left
            anchors.right : parent.right
            anchors.bottom : parent.bottom
            height : parent.height * tile.holdProgress
            color : Qt.alpha(tile.accentColor, 0.34)
        }

        // hold bar
        Rectangle{
            visible : tile.holdMs > 0
            anchors.left : parent.left
            anchors.bottom : parent.bottom
            height : 2.5
            width : parent.width * tile.holdProgress
            color : tile.accentColor
        }

        Image{
            anchors.centerIn : parent
            width : 24
            height : 24
            source : tile.iconSource
            mipmap : true
            smooth : true
            antialiasing : true
            opacity : (tile.isHolding || tileMouse.containsMouse) ? 1.0 : 0.78
            Behavior on opacity{ NumberAnimation{ duration : 120 } }
        }

        // fill anim
        NumberAnimation{
            id : holdFillAnim
            target : tile
            property : "holdProgress"
            to : 1.0
            duration : Math.max(1, Math.round(tile.holdMs * (1.0 - tile.holdProgress)))
            easing.type : Easing.Linear

            onRunningChanged :{
                if(!running && tile.holdProgress >= 0.999 && tile.isHolding){
                    tile.isHolding = false
                    tile.holdProgress = 0.0
                    powerCenterMain.activeHoldProgress = 0.0
                    powerCenterMain.triggerCommand(tile.cmd)
                }
            }
        }

        // release anim
        NumberAnimation{
            id : holdReleaseAnim
            target : tile
            property : "holdProgress"
            to : 0.0
            duration : 180
            easing.type : Easing.OutCubic
        }

        onHoldProgressChanged :{
            if(tile.isHolding || holdReleaseAnim.running){
                powerCenterMain.activeHoldProgress = tile.holdProgress
                if(tile.isHolding && tile.holdMs > 0){
                    let rem = Math.max(0, ((1.0 - tile.holdProgress) * tile.holdMs / 1000.0)).toFixed(1)
                    powerCenterMain.activeHint = "HOLD " + rem + "s"
                }
            }
        }

        MouseArea{
            id : tileMouse
            anchors.fill : parent
            hoverEnabled : true
            cursorShape : Qt.PointingHandCursor

            onEntered :{
                powerCenterMain.activeLabel = tile.label
                powerCenterMain.activeAccent = tile.accentColor
                powerCenterMain.activeHint = tile.holdMs > 0
                    ? ("HOLD " + (tile.holdMs / 1000.0).toFixed(tile.holdMs >= 1000 ? 1 : 2) + "s")
                    : ""
            }

            onExited :{
                if(tile.isHolding){
                    tile.isHolding = false
                    holdFillAnim.stop()
                    holdReleaseAnim.restart()
                    powerCenterMain.activeHint = ""
                }
            }

            onPressed :{
                powerCenterMain.activeLabel = tile.label
                powerCenterMain.activeAccent = tile.accentColor
                if(tile.holdMs > 0){
                    holdReleaseAnim.stop()
                    tile.isHolding = true
                    holdFillAnim.restart()
                }
            }

            onReleased :{
                if(tile.holdMs > 0){
                    if(tile.isHolding){
                        tile.isHolding = false
                        holdFillAnim.stop()
                        holdReleaseAnim.restart()
                        powerCenterMain.activeHint = "HOLD " + (tile.holdMs / 1000.0).toFixed(tile.holdMs >= 1000 ? 1 : 2) + "s"
                    }
                }else if(containsMouse){
                    powerCenterMain.triggerCommand(tile.cmd)
                }
            }
        }
    }
}