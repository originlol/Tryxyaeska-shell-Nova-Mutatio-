import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import Qt.labs.folderlistmodel
import "../"
import "../../../"

Item{
    id : paperSwapperAnchor
    anchors.fill : parent
    property bool visibility : false

    Process{
        id : osCommand
        property string cmd : ""
        command : ["bash", "-c", cmd]
    }

    // hover sensor
    HoverHandler{
        id : anchorHover
        onHoveredChanged :{
            if(hovered){
                closeTimer.stop()
                paperSwapperAnchor.visibility = true
            }else{
                closeTimer.restart()
            }
        }
    }

    FolderListModel{
        id : wallpaperDbReader
        folder : "file:///home/therookie/Pictures/Wallpapers/"
        nameFilters : ["*.jpg", "*.png", "*.jpeg", "*.gif", "*.webp"]
        showDirs : false

        onStatusChanged :{
            if(status === FolderListModel.Ready){
                let papersArr = []
                for(let i = 0; i < count; i++){
                    let fileLoc = get(i, "filePath").toString()
                    papersArr.push(fileLoc)
                }
                paperCenterMain.wallpaperDb = papersArr
            }
        }
    }

    PanelWindow{
        id : paperCenterMain
        anchors{
            bottom : true
        }
        margins{
            bottom : 0
        }

        property real outerRadius : 362
        property real innerRadius : 180
        property real hubGap : 5

        property real centerRadiusBoost : 20
        property real centerSpanBoost : 20

        property int visibleArrowCount : 2
        readonly property int minVisibleArrows : 1
        readonly property int maxVisibleArrows : 9

        property real arcSymmetry : 0.0
        property url hubBackgroundSource : "file:///home/therookie/Alliance2.0/Preservence/Utility OG/Pictures/nier/download (1).gif"

        readonly property real winHalfWidth : Math.ceil(outerRadius + centerRadiusBoost + 24)
        readonly property real winHeight : Math.ceil(outerRadius + centerRadiusBoost + 22)

        implicitWidth : winHalfWidth * 2
        implicitHeight : winHeight
        color : "transparent"
        exclusionMode : ExclusionMode.Ignore
        visible : paperSwapperAnchor.visibility || discSlideWrapper.yOffset < (winHeight - 4)

        WlrLayershell.layer : WlrLayer.Overlay
        WlrLayershell.keyboardFocus : paperSwapperAnchor.visibility
            ? WlrKeyboardFocus.OnDemand
            : WlrKeyboardFocus.None

        property var wallpaperDb : []
        property int currentIndex : 0
        property real slideAnimOffset : 0.0
        property int hoveredSlot : -99
        property bool appliedFlash : false

        property real animatedVisibleCount : Math.max(minVisibleArrows, Math.min(maxVisibleArrows, visibleArrowCount))
        Behavior on animatedVisibleCount{
            NumberAnimation{
                duration : 260
                easing.type : Easing.OutQuint
            }
        }

        readonly property int totalCount : wallpaperDb.length
        readonly property int activeIndex : wrapIndex(currentIndex, totalCount)
        readonly property string activePath : totalCount > 0 ? wallpaperDb[activeIndex] : ""
        readonly property string activeFileName :{
            if(!activePath){
                return "No Wallpapers Found"
            }
            let slash = activePath.lastIndexOf("/")
            return slash !== -1 ? activePath.substring(slash + 1) : activePath
        }

        NumberAnimation{
            id : slideSettleAnim
            target : paperCenterMain
            property : "slideAnimOffset"
            to : 0.0
            duration : 210
            easing.type : Easing.OutQuint
        }

        function adjustVisibleCount(delta){
            let next = Math.max(minVisibleArrows, Math.min(maxVisibleArrows, visibleArrowCount + delta))
            if(next !== visibleArrowCount){
                visibleArrowCount = next
                hoveredSlot = -99
            }
        }

        function wrapIndex(idx, len){
            if(len <= 0){
                return 0
            }
            return ((idx % len) + len) % len
        }

        function stepRotation(deltaSteps, clearSearch){
            if(totalCount <= 0 || deltaSteps === 0){
                return
            }
            if(clearSearch && searchInput.text !== ""){
                searchInput.text = ""
            }
            currentIndex = wrapIndex(currentIndex + deltaSteps, totalCount)
            slideAnimOffset = Math.max(-1.0, Math.min(1.0, slideAnimOffset + deltaSteps))
            slideSettleAnim.restart()
        }

        function rotateManual(deltaSteps){
            stepRotation(deltaSteps, true)
        }

        function rotateToIndex(targetIdx){
            if(totalCount <= 0){
                return
            }
            let diff = targetIdx - activeIndex
            if(diff > totalCount / 2){
                diff -= totalCount
            }
            if(diff < -totalCount / 2){
                diff += totalCount
            }
            stepRotation(diff, false)
        }

        function searchAndRotate(query){
            let q = query.trim().toLowerCase()
            if(q === "" || totalCount <= 0){
                return
            }

            for(let i = 0; i < totalCount; i++){
                let p = wallpaperDb[i]
                let name = p.substring(p.lastIndexOf("/") + 1).toLowerCase()
                if(name.startsWith(q)){
                    rotateToIndex(i)
                    return
                }
            }
            for(let i = 0; i < totalCount; i++){
                let p = wallpaperDb[i]
                let name = p.substring(p.lastIndexOf("/") + 1).toLowerCase()
                if(name.indexOf(q) !== -1){
                    rotateToIndex(i)
                    return
                }
            }
        }

        function applyCurrentWallpaper(){
            if(!activePath){
                return
            }
            let scriptPath = Quickshell.env("HOME") + "/.config/quickshell/modules/invertedBar/wallpaperSwitcher/scripts/loadPaper.sh"
            osCommand.cmd = "bash '" + scriptPath + "' '" + activePath.replace(/'/g, "'\\''") + "'"
            osCommand.running = true
            appliedFlash = true
            appliedResetTimer.restart()
        }

        property real wheelAccum : 0
        Timer{
            id : wheelResetTimer
            interval : 150
            onTriggered : paperCenterMain.wheelAccum = 0
        }

        function handleScroll(wheel){
            if(totalCount <= 0){
                return
            }
            wheelResetTimer.restart()
            let delta = Math.abs(wheel.angleDelta.y) >= Math.abs(wheel.angleDelta.x)
                ? wheel.angleDelta.y
                : -wheel.angleDelta.x
            wheelAccum += delta
            const threshold = 95
            if(Math.abs(wheelAccum) >= threshold){
                let steps = wheelAccum > 0 ? -1 : 1
                wheelAccum = 0
                rotateManual(steps)
            }
        }

        onVisibleChanged :{
            if(visible){
                discKeyScope.forceActiveFocus()
            }else{
                searchInput.text = ""
                hoveredSlot = -99
                wheelAccum = 0
            }
        }

        Timer{
            id : appliedResetTimer
            interval : 1200
            onTriggered : paperCenterMain.appliedFlash = false
        }

        Timer{
            id : closeTimer
            interval : 450
            onTriggered :{
                if(!anchorHover.hovered && !discHover.hovered && !searchInput.activeFocus){
                    paperSwapperAnchor.visibility = false
                }
            }
        }

        Item{
            id : discSlideWrapper
            anchors.fill : parent
            focus : true

            property real yOffset : paperSwapperAnchor.visibility ? 0 : (paperCenterMain.winHeight + 4)
            Behavior on yOffset{
                NumberAnimation{
                    duration : 280
                    easing.type : Easing.OutQuint
                }
            }

            transform : Translate{
                y : discSlideWrapper.yOffset
            }

            Item{
                id : discKeyScope
                anchors.fill : parent
                focus : true

                Keys.onLeftPressed : (event) => {
                    paperCenterMain.rotateManual(-1)
                    event.accepted = true
                }
                Keys.onRightPressed : (event) => {
                    paperCenterMain.rotateManual(1)
                    event.accepted = true
                }
                Keys.onPressed : (event) => {
                    if(event.key === Qt.Key_Plus || event.key === Qt.Key_Equal){
                        paperCenterMain.adjustVisibleCount(1)
                        event.accepted = true
                    }else if(event.key === Qt.Key_Minus){
                        paperCenterMain.adjustVisibleCount(-1)
                        event.accepted = true
                    }
                }
                Keys.onReturnPressed : (event) => {
                    paperCenterMain.applyCurrentWallpaper()
                    event.accepted = true
                }
                Keys.onEnterPressed : (event) => {
                    paperCenterMain.applyCurrentWallpaper()
                    event.accepted = true
                }
                Keys.onEscapePressed : (event) => {
                    if(searchInput.text !== ""){
                        searchInput.text = ""
                    }else{
                        paperSwapperAnchor.visibility = false
                    }
                    event.accepted = true
                }
            }

            HoverHandler{
                id : discHover
                onHoveredChanged :{
                    if(hovered){
                        closeTimer.stop()
                    }else{
                        closeTimer.restart()
                    }
                }
            }

            readonly property real discCx : width / 2
            readonly property real discCy : height
            readonly property real rOuter : paperCenterMain.outerRadius
            readonly property real rInner : Math.min(paperCenterMain.innerRadius, rOuter - 40)
            readonly property real rHub : Math.max(80, rInner - paperCenterMain.hubGap)

            readonly property real animCount : Math.max(1.0, paperCenterMain.animatedVisibleCount)
            readonly property real boostBlend : Math.min(1.0, Math.max(0.0, animCount - 1.0))
            readonly property real clampedBoost : boostBlend * Math.min(
                paperCenterMain.centerSpanBoost,
                Math.max(0.0, 180.0 - (animCount - 1.0) * 14.0)
            )
            readonly property real sidePitchDeg : Math.max(14.0, (180.0 - clampedBoost) / animCount)
            readonly property real centerPitchDeg : sidePitchDeg + clampedBoost
            readonly property real computedTipDeg : Math.min(5.5, sidePitchDeg * 0.16)

            readonly property var slotOffsets : [-6, -5, -4, -3, -2, -1, 0, 1, 2, 3, 4, 5, 6]

            // disc backing
            Shape{
                anchors.fill : parent
                antialiasing : true
                preferredRendererType : Shape.CurveRenderer

                ShapePath{
                    fillColor : Qt.alpha(Theme.barBg, 0.88)
                    strokeWidth : 1
                    strokeColor : Qt.alpha(Theme.arrowborderCol, 0.75)

                    startX : discSlideWrapper.discCx - discSlideWrapper.rOuter - 4
                    startY : discSlideWrapper.discCy

                    PathAngleArc{
                        centerX : discSlideWrapper.discCx
                        centerY : discSlideWrapper.discCy
                        radiusX : discSlideWrapper.rOuter + 4
                        radiusY : discSlideWrapper.rOuter + 4
                        startAngle : 180
                        sweepAngle : 180
                        moveToStart : false
                    }

                    PathLine{
                        x : discSlideWrapper.discCx - discSlideWrapper.rOuter - 4
                        y : discSlideWrapper.discCy
                    }
                }
            }

            // arrow ring
            Item{
                id : arrowRingLayer
                anchors.fill : parent
                clip : true

                Repeater{
                    model : discSlideWrapper.slotOffsets

                    delegate : ArrowShape{
                        id : segArrow
                        required property int modelData
                        readonly property int slotOffset : modelData
                        readonly property bool isCenterSlot : slotOffset === 0
                        readonly property real pos : slotOffset + paperCenterMain.slideAnimOffset
                        readonly property int dbIdx : paperCenterMain.wrapIndex(paperCenterMain.activeIndex + slotOffset, paperCenterMain.totalCount)

                        readonly property real halfBoost : discSlideWrapper.clampedBoost * 0.5
                        readonly property real currentAngle : pos * discSlideWrapper.sidePitchDeg +
                            (pos >= 0 ? Math.min(halfBoost, pos * halfBoost)
                                      : Math.max(-halfBoost, pos * halfBoost))

                        readonly property real effectiveInSpan : Math.max(
                            12.0,
                            (discSlideWrapper.sidePitchDeg - 2.4) + (isCenterSlot ? discSlideWrapper.clampedBoost : 0.0)
                        )
                        readonly property real curRIn : discSlideWrapper.rInner - (isCenterSlot ? 4 : 0)
                        readonly property real curROut : discSlideWrapper.rOuter + (isCenterSlot ? paperCenterMain.centerRadiusBoost : 0)
                        readonly property real equalOutSpan : effectiveInSpan * (curRIn / curROut)
                        readonly property real effectiveOutSpan : effectiveInSpan * (1.0 - paperCenterMain.arcSymmetry) + equalOutSpan * paperCenterMain.arcSymmetry

                        // screen check
                        readonly property real arrowHalfReachDeg : (Math.max(effectiveInSpan, effectiveOutSpan) * 0.5) + discSlideWrapper.computedTipDeg
                        readonly property bool hasScreenSliver : (Math.abs(currentAngle) - arrowHalfReachDeg) < 90.0
                        readonly property real horizonFade : Math.max(0.0, Math.min(1.0, (92.0 - (Math.abs(currentAngle) - arrowHalfReachDeg)) / 10.0))

                        width : paperCenterMain.implicitWidth
                        height : paperCenterMain.implicitHeight
                        x : 0
                        y : 0
                        cx : discSlideWrapper.discCx
                        cy : discSlideWrapper.discCy

                        rIn : curRIn
                        rOut : curROut
                        spanOutDeg : effectiveOutSpan
                        spanInDeg : effectiveInSpan
                        tipDeg : discSlideWrapper.computedTipDeg
                        segmentAngle : currentAngle

                        isCenterActive : isCenterSlot
                        isHovered : paperCenterMain.hoveredSlot === slotOffset
                        z : isCenterSlot ? 30 : (15 - Math.abs(slotOffset))
                        visible : hasScreenSliver

                        // lazy img
                        imageSource : (hasScreenSliver && paperCenterMain.totalCount > 0)
                            ? "file://" + paperCenterMain.wallpaperDb[dbIdx]
                            : ""
                        imageOpacity : (isCenterSlot ? 1.0 : (isHovered ? 0.90 : 0.65)) * horizonFade
                    }
                }
            }

            // hit test
            MouseArea{
                anchors.fill : parent
                hoverEnabled : true
                acceptedButtons : Qt.LeftButton | Qt.RightButton

                function getPolarHit(mx, my){
                    let dx = mx - discSlideWrapper.discCx
                    let dy = my - discSlideWrapper.discCy
                    let dist = Math.sqrt(dx * dx + dy * dy)
                    let angleFromTop = Math.atan2(dy, dx) * 180.0 / Math.PI + 90.0
                    return { dist : dist, angle : angleFromTop }
                }

                function resolveSlotFromAngle(angle){
                    let centerHalfAngle = discSlideWrapper.centerPitchDeg * 0.5
                    if(Math.abs(angle) <= centerHalfAngle){
                        return 0
                    }
                    if(angle > 0){
                        return Math.ceil((angle - centerHalfAngle) / discSlideWrapper.sidePitchDeg)
                    }else{
                        return -Math.ceil((-angle - centerHalfAngle) / discSlideWrapper.sidePitchDeg)
                    }
                }

                onPositionChanged : (mouse) => {
                    let hit = getPolarHit(mouse.x, mouse.y)
                    let maxAllowedSlot = Math.ceil(paperCenterMain.visibleArrowCount / 2)
                    let slot = resolveSlotFromAngle(hit.angle)
                    let maxR = discSlideWrapper.rOuter + (slot === 0 ? paperCenterMain.centerRadiusBoost + 4 : 6)
                    if(hit.dist >= discSlideWrapper.rInner - 6 && hit.dist <= maxR && Math.abs(slot) <= maxAllowedSlot && Math.abs(hit.angle) <= 92){
                        paperCenterMain.hoveredSlot = slot
                        cursorShape = Qt.PointingHandCursor
                    }else{
                        paperCenterMain.hoveredSlot = -99
                        cursorShape = Qt.ArrowCursor
                    }
                }

                onExited : paperCenterMain.hoveredSlot = -99

                onClicked : (mouse) => {
                    let hit = getPolarHit(mouse.x, mouse.y)
                    let maxAllowedSlot = Math.ceil(paperCenterMain.visibleArrowCount / 2)
                    let clickedSlot = resolveSlotFromAngle(hit.angle)
                    let maxR = discSlideWrapper.rOuter + (clickedSlot === 0 ? paperCenterMain.centerRadiusBoost + 4 : 6)
                    if(hit.dist >= discSlideWrapper.rInner - 6 && hit.dist <= maxR && Math.abs(clickedSlot) <= maxAllowedSlot && Math.abs(hit.angle) <= 92){
                        if(clickedSlot === 0){
                            paperCenterMain.applyCurrentWallpaper()
                        }else{
                            paperCenterMain.rotateManual(clickedSlot)
                        }
                    }else{
                        discKeyScope.forceActiveFocus()
                    }
                }

                onWheel : (wheel) => paperCenterMain.handleScroll(wheel)
            }

            // hub
            Item{
                id : centerHub
                anchors.fill : parent

                Item{
                    id : hubArtSource
                    anchors.fill : parent
                    visible : false

                    Rectangle{
                        anchors.fill : parent
                        color : Theme.flakeBg
                    }

                    Item{
                        id : hubBgClip
                        x : discSlideWrapper.discCx - discSlideWrapper.rHub
                        y : discSlideWrapper.discCy - discSlideWrapper.rHub
                        width : discSlideWrapper.rHub * 2
                        height : discSlideWrapper.rHub
                        clip : true

                        AnimatedImage{
                            id : hubBgImgAnm
                            anchors.top : parent.top
                            anchors.topMargin : -20
                            anchors.horizontalCenter : parent.horizontalCenter

                            source : hubBgImgAnm.status === AnimatedImage.Error
                                ? (paperCenterMain.activePath ? "file://" + paperCenterMain.activePath : "")
                                : paperCenterMain.hubBackgroundSource

                            readonly property real coverScale : (implicitWidth > 0 && implicitHeight > 0)
                                ? Math.max(parent.width / implicitWidth, parent.height / implicitHeight)
                                : 1.0

                            width : implicitWidth * coverScale
                            height : implicitHeight * coverScale
                            smooth : true
                            asynchronous : true
                        }
                    }

                    Rectangle{
                        x : discSlideWrapper.discCx - discSlideWrapper.rHub
                        y : discSlideWrapper.discCy - discSlideWrapper.rHub
                        width : discSlideWrapper.rHub * 2
                        height : discSlideWrapper.rHub
                        gradient : Gradient{
                            GradientStop{ position : 0.0; color : Qt.rgba(0, 0, 0, 0.08) }
                            GradientStop{ position : 0.65; color : Qt.rgba(0, 0, 0, 0.25) }
                            GradientStop{ position : 1.0; color : Qt.rgba(0, 0, 0, 0.68) }
                        }
                    }
                }

                Shape{
                    id : hubMask
                    anchors.fill : parent
                    visible : false
                    antialiasing : true
                    layer.enabled : true
                    preferredRendererType : Shape.CurveRenderer

                    ShapePath{
                        fillColor : "black"
                        strokeWidth : 0
                        startX : discSlideWrapper.discCx - discSlideWrapper.rHub
                        startY : discSlideWrapper.discCy

                        PathAngleArc{
                            centerX : discSlideWrapper.discCx
                            centerY : discSlideWrapper.discCy
                            radiusX : discSlideWrapper.rHub
                            radiusY : discSlideWrapper.rHub
                            startAngle : 180
                            sweepAngle : 180
                            moveToStart : false
                        }

                        PathLine{
                            x : discSlideWrapper.discCx - discSlideWrapper.rHub
                            y : discSlideWrapper.discCy
                        }
                    }
                }

                MultiEffect{
                    anchors.fill : parent
                    source : hubArtSource
                    maskEnabled : true
                    maskSource : hubMask
                }

                Shape{
                    anchors.fill : parent
                    antialiasing : true
                    preferredRendererType : Shape.CurveRenderer

                    ShapePath{
                        fillColor : "transparent"
                        strokeWidth : 2
                        strokeColor : paperCenterMain.appliedFlash ? Theme.flakeActiveIndicator : Theme.invArrowshapeCol

                        startX : discSlideWrapper.discCx - discSlideWrapper.rHub
                        startY : discSlideWrapper.discCy

                        PathAngleArc{
                            centerX : discSlideWrapper.discCx
                            centerY : discSlideWrapper.discCy
                            radiusX : discSlideWrapper.rHub
                            radiusY : discSlideWrapper.rHub
                            startAngle : 180
                            sweepAngle : 180
                            moveToStart : false
                        }
                    }
                }

                // dec btn
                Rectangle{
                    readonly property bool canDec : paperCenterMain.visibleArrowCount > paperCenterMain.minVisibleArrows
                    x : discSlideWrapper.discCx - discSlideWrapper.rHub + 10
                    y : discSlideWrapper.discCy - 26
                    width : 20
                    height : 20
                    radius : 10
                    color : decMouse.containsMouse && canDec
                        ? Theme.invArrowshapeCol
                        : Qt.rgba(0, 0, 0, canDec ? 0.48 : 0.22)
                    border.width : 1
                    border.color : Qt.alpha(Theme.invArrowshapeCol, canDec ? 0.55 : 0.2)
                    scale : decMouse.pressed && canDec ? 0.86 : 1.0

                    Behavior on color{ ColorAnimation{ duration : 120 } }
                    Behavior on scale{ NumberAnimation{ duration : 110; easing.type : Easing.OutBack } }

                    Text{
                        anchors.centerIn : parent
                        text : "−"
                        font.family : Theme.fontFamily
                        font.pixelSize : 12
                        font.weight : Font.Black
                        color : decMouse.containsMouse && parent.canDec
                            ? Theme.flakeOnAccentTextCol
                            : (parent.canDec ? "#FFFFFF" : Qt.rgba(1, 1, 1, 0.3))
                    }

                    MouseArea{
                        id : decMouse
                        anchors.fill : parent
                        anchors.margins : -4
                        hoverEnabled : true
                        cursorShape : parent.canDec ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked : paperCenterMain.adjustVisibleCount(-1)
                    }
                }

                // inc btn
                Rectangle{
                    readonly property bool canInc : paperCenterMain.visibleArrowCount < paperCenterMain.maxVisibleArrows
                    x : discSlideWrapper.discCx + discSlideWrapper.rHub - 30
                    y : discSlideWrapper.discCy - 26
                    width : 20
                    height : 20
                    radius : 10
                    color : incMouse.containsMouse && canInc
                        ? Theme.invArrowshapeCol
                        : Qt.rgba(0, 0, 0, canInc ? 0.48 : 0.22)
                    border.width : 1
                    border.color : Qt.alpha(Theme.invArrowshapeCol, canInc ? 0.55 : 0.2)
                    scale : incMouse.pressed && canInc ? 0.86 : 1.0

                    Behavior on color{ ColorAnimation{ duration : 120 } }
                    Behavior on scale{ NumberAnimation{ duration : 110; easing.type : Easing.OutBack } }

                    Text{
                        anchors.centerIn : parent
                        text : "+"
                        font.family : Theme.fontFamily
                        font.pixelSize : 12
                        font.weight : Font.Black
                        color : incMouse.containsMouse && parent.canInc
                            ? Theme.flakeOnAccentTextCol
                            : (parent.canInc ? "#FFFFFF" : Qt.rgba(1, 1, 1, 0.3))
                    }

                    MouseArea{
                        id : incMouse
                        anchors.fill : parent
                        anchors.margins : -4
                        hoverEnabled : true
                        cursorShape : parent.canInc ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked : paperCenterMain.adjustVisibleCount(1)
                    }
                }

                // search
                Column{
                    width : Math.min(244, discSlideWrapper.rHub * 1.44)
                    anchors.horizontalCenter : parent.horizontalCenter
                    y : discSlideWrapper.discCy - 64
                    spacing : 5

                    Rectangle{
                        anchors.horizontalCenter : parent.horizontalCenter
                        width : Math.min(parent.width, titleRow.implicitWidth + 16)
                        height : 20
                        radius : 10
                        color : Qt.rgba(0, 0, 0, 0.42)
                        border.width : 1
                        border.color : Qt.alpha(Theme.invArrowshapeCol, 0.45)

                        Row{
                            id : titleRow
                            anchors.centerIn : parent
                            spacing : 6

                            Text{
                                anchors.verticalCenter : parent.verticalCenter
                                text : paperCenterMain.appliedFlash
                                    ? "APPLIED ✓"
                                    : (paperCenterMain.totalCount > 0 ? (paperCenterMain.activeIndex + 1) + "/" + paperCenterMain.totalCount : "0/0")
                                font.family : Theme.fontFamily
                                font.pixelSize : 9
                                font.weight : Font.Black
                                color : paperCenterMain.appliedFlash ? Theme.flakeActiveIndicator : Theme.invArrowshapeCol
                            }

                            Text{
                                anchors.verticalCenter : parent.verticalCenter
                                text : paperCenterMain.activeFileName
                                font.family : Theme.fontFamily
                                font.pixelSize : 10
                                font.weight : Font.Bold
                                color : "#FFFFFF"
                                elide : Text.ElideMiddle
                                width : Math.min(implicitWidth, 145)
                            }

                            Text{
                                anchors.verticalCenter : parent.verticalCenter
                                text : "• " + paperCenterMain.visibleArrowCount
                                font.family : Theme.fontFamily
                                font.pixelSize : 9
                                font.weight : Font.Black
                                color : Theme.invArrowshapeCol
                            }
                        }
                    }

                    Rectangle{
                        width : parent.width
                        height : 28
                        radius : 7
                        color : searchInput.activeFocus ? Qt.rgba(0, 0, 0, 0.36) : Qt.rgba(0, 0, 0, 0.22)
                        border.width : 1
                        border.color : searchInput.activeFocus
                            ? Theme.invArrowshapeCol
                            : Qt.alpha(Theme.invArrowshapeCol, 0.45)

                        Behavior on color{ ColorAnimation{ duration : 150 } }
                        Behavior on border.color{ ColorAnimation{ duration : 150 } }

                        Row{
                            anchors.fill : parent
                            anchors.leftMargin : 9
                            anchors.rightMargin : 8
                            spacing : 6

                            Text{
                                anchors.verticalCenter : parent.verticalCenter
                                text : "󰍉"
                                font.pixelSize : 13
                                color : searchInput.activeFocus ? Theme.invArrowshapeCol : "#FFFFFF"
                                style : Text.Outline
                                styleColor : Qt.rgba(0, 0, 0, 0.75)
                            }

                            Item{
                                width : parent.width - 38
                                height : parent.height

                                TextInput{
                                    id : searchInput
                                    anchors.fill : parent
                                    verticalAlignment : TextInput.AlignVCenter
                                    font.family : Theme.fontFamily
                                    font.pixelSize : 11
                                    font.bold : true
                                    color : "#FFFFFF"
                                    selectionColor : Theme.invArrowshapeCol
                                    clip : true

                                    onTextEdited :{
                                        paperCenterMain.searchAndRotate(text)
                                    }

                                    Keys.onLeftPressed : (event) => {
                                        paperCenterMain.rotateManual(-1)
                                        event.accepted = true
                                    }
                                    Keys.onRightPressed : (event) => {
                                        paperCenterMain.rotateManual(1)
                                        event.accepted = true
                                    }
                                    Keys.onReturnPressed : (event) => {
                                        paperCenterMain.applyCurrentWallpaper()
                                        event.accepted = true
                                    }
                                    Keys.onEnterPressed : (event) => {
                                        paperCenterMain.applyCurrentWallpaper()
                                        event.accepted = true
                                    }
                                    Keys.onEscapePressed : (event) => {
                                        if(text !== ""){
                                            text = ""
                                        }else{
                                            focus = false
                                            paperSwapperAnchor.visibility = false
                                        }
                                        event.accepted = true
                                    }
                                }

                                Text{
                                    anchors.verticalCenter : parent.verticalCenter
                                    visible : searchInput.text === "" && !searchInput.activeFocus
                                    text : "Search wallpaper..."
                                    font.family : Theme.fontFamily
                                    font.pixelSize : 10
                                    font.bold : true
                                    color : Qt.rgba(1, 1, 1, 0.82)
                                    style : Text.Outline
                                    styleColor : Qt.rgba(0, 0, 0, 0.75)
                                }
                            }

                            Text{
                                visible : searchInput.text !== ""
                                anchors.verticalCenter : parent.verticalCenter
                                text : "✕"
                                font.pixelSize : 10
                                font.bold : true
                                color : clearMouse.containsMouse ? Theme.invArrowshapeCol : "#FFFFFF"
                                style : Text.Outline
                                styleColor : Qt.rgba(0, 0, 0, 0.75)

                                MouseArea{
                                    id : clearMouse
                                    anchors.fill : parent
                                    anchors.margins : -4
                                    hoverEnabled : true
                                    cursorShape : Qt.PointingHandCursor
                                    onClicked :{
                                        searchInput.text = ""
                                        discKeyScope.forceActiveFocus()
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