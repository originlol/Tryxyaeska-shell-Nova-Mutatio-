import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import "../.."

Item{
    id : root
    width : 820
    height : 412

    property url imageSource : ""
    property real imageOpacity : 1.0
    property int slideDirection : 1

    property color boxColor : Theme.arrowshapeCol
    property color borderColor : Theme.arrowborderCol
    property int border : 1
    property int borderWidth : border

    // polar geometry
    property real cx : width / 2
    property real cy : height
    property real rIn : 180
    property real rOut : 362

    // spans
    property real spanOutDeg : 40.0
    property real spanInDeg : 40.0
    property real tipDeg : 5.0
    property real segmentAngle : 0

    property bool isCenterActive : false
    property bool isHovered : false

    readonly property real rMid : (rIn + rOut) / 2
    readonly property real startOutDeg : -90 - (spanOutDeg / 2)
    readonly property real endOutDeg : -90 + (spanOutDeg / 2)
    readonly property real startInDeg : -90 - (spanInDeg / 2)
    readonly property real endInDeg : -90 + (spanInDeg / 2)
    readonly property real midSpanDeg : (spanOutDeg + spanInDeg) / 2
    readonly property real startMidDeg : -90 - (midSpanDeg / 2)
    readonly property real endMidDeg : -90 + (midSpanDeg / 2)

    // bounds
    readonly property real outHalfRad : Math.min(Math.PI * 0.49, (spanOutDeg * 0.5) * Math.PI / 180.0)
    readonly property real inHalfRad : Math.min(Math.PI * 0.49, (spanInDeg * 0.5) * Math.PI / 180.0)
    readonly property real tipHalfRad : Math.min(Math.PI * 0.49, (midSpanDeg * 0.5 + tipDeg) * Math.PI / 180.0)

    readonly property real wedgeHalfW : Math.max(
        rOut * Math.sin(outHalfRad),
        rMid * Math.sin(tipHalfRad),
        rIn * Math.sin(inHalfRad)
    ) + 6

    readonly property real wedgeTopY : cy - rOut - 4
    readonly property real wedgeBottomY : cy - (rIn * Math.cos(inHalfRad)) + 4
    readonly property real wedgeHeight : Math.max(40, wedgeBottomY - wedgeTopY)

    property color resolvedBorderColor : isCenterActive
        ? Theme.invArrowshapeCol
        : (isHovered ? Qt.lighter(Theme.invArrowshapeCol, 1.15) : borderColor)

    Behavior on resolvedBorderColor{
        ColorAnimation{ duration : 150; easing.type : Easing.OutCubic }
    }

    function polarX(r, deg){
        return root.cx + r * Math.cos(deg * Math.PI / 180.0)
    }

    function polarY(r, deg){
        return root.cy + r * Math.sin(deg * Math.PI / 180.0)
    }

    transform : Rotation{
        origin.x : root.cx
        origin.y : root.cy
        angle : root.segmentAngle
    }

    // img container
    Item{
        id : imgContainer
        anchors.fill : parent
        visible : false

        Rectangle{
            x : root.cx - root.wedgeHalfW
            y : root.wedgeTopY
            width : root.wedgeHalfW * 2
            height : root.wedgeHeight
            color : root.boxColor
        }

        Image{
            id : bgImg
            x : root.cx - root.wedgeHalfW
            y : root.wedgeTopY
            width : root.wedgeHalfW * 2
            height : root.wedgeHeight
            source : root.imageSource
            fillMode : Image.PreserveAspectCrop
            asynchronous : true
            cache : true
            smooth : true
            sourceSize.width : 520
            sourceSize.height : 320
        }
    }

    // mask
    Shape{
        id : maskPolygon
        anchors.fill : parent
        visible : false
        antialiasing : true
        layer.enabled : true
        preferredRendererType : Shape.CurveRenderer

        ShapePath{
            fillColor : "black"
            strokeWidth : 0

            startX : root.polarX(root.rOut, root.startOutDeg)
            startY : root.polarY(root.rOut, root.startOutDeg)

            PathAngleArc{
                centerX : root.cx
                centerY : root.cy
                radiusX : root.rOut
                radiusY : root.rOut
                startAngle : root.startOutDeg
                sweepAngle : root.spanOutDeg
                moveToStart : false
            }

            PathLine{
                x : root.polarX(root.rMid, root.endMidDeg + root.tipDeg)
                y : root.polarY(root.rMid, root.endMidDeg + root.tipDeg)
            }
            PathLine{
                x : root.polarX(root.rIn, root.endInDeg)
                y : root.polarY(root.rIn, root.endInDeg)
            }

            PathAngleArc{
                centerX : root.cx
                centerY : root.cy
                radiusX : root.rIn
                radiusY : root.rIn
                startAngle : root.endInDeg
                sweepAngle : -root.spanInDeg
                moveToStart : false
            }

            PathLine{
                x : root.polarX(root.rMid, root.startMidDeg + root.tipDeg)
                y : root.polarY(root.rMid, root.startMidDeg + root.tipDeg)
            }
            PathLine{
                x : root.polarX(root.rOut, root.startOutDeg)
                y : root.polarY(root.rOut, root.startOutDeg)
            }
        }
    }

    // thumb
    MultiEffect{
        anchors.fill : parent
        source : imgContainer
        maskEnabled : true
        maskSource : maskPolygon
        visible : root.imageSource.toString() !== ""
        opacity : root.imageOpacity
    }

    // border
    Shape{
        anchors.fill : parent
        antialiasing : true
        preferredRendererType : Shape.CurveRenderer

        ShapePath{
            fillColor : root.imageSource.toString() !== ""
                ? (root.isCenterActive ? "transparent" : Qt.rgba(0, 0, 0, 0.24))
                : root.boxColor
            strokeWidth : root.isCenterActive ? 2 : root.borderWidth
            strokeColor : root.resolvedBorderColor
            joinStyle : ShapePath.RoundJoin

            startX : root.polarX(root.rOut, root.startOutDeg)
            startY : root.polarY(root.rOut, root.startOutDeg)

            PathAngleArc{
                centerX : root.cx
                centerY : root.cy
                radiusX : root.rOut
                radiusY : root.rOut
                startAngle : root.startOutDeg
                sweepAngle : root.spanOutDeg
                moveToStart : false
            }

            PathLine{
                x : root.polarX(root.rMid, root.endMidDeg + root.tipDeg)
                y : root.polarY(root.rMid, root.endMidDeg + root.tipDeg)
            }
            PathLine{
                x : root.polarX(root.rIn, root.endInDeg)
                y : root.polarY(root.rIn, root.endInDeg)
            }

            PathAngleArc{
                centerX : root.cx
                centerY : root.cy
                radiusX : root.rIn
                radiusY : root.rIn
                startAngle : root.endInDeg
                sweepAngle : -root.spanInDeg
                moveToStart : false
            }

            PathLine{
                x : root.polarX(root.rMid, root.startMidDeg + root.tipDeg)
                y : root.polarY(root.rMid, root.startMidDeg + root.tipDeg)
            }
            PathLine{
                x : root.polarX(root.rOut, root.startOutDeg)
                y : root.polarY(root.rOut, root.startOutDeg)
            }
        }
    }
}