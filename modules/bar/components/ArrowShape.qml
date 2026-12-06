import QtQuick
import QtQuick.Shapes
import "../../.."

Item{
    id : root
    implicitWidth : 100
    implicitHeight : 28

    property color boxColor : Theme.arrowshapeCol
    property color hoverColor : Qt.lighter(boxColor, 1.16)
    property color activeColor : Theme.invArrowshapeCol

    property int arrowDepth : 8
    property real cornerRadius : 6

    property int border : 1
    property int borderWidth : border
    property color borderColor : Theme.arrowborderCol
    property color activeBorderColor : Theme.flakeAccentCol

    property bool borderTop : true
    property bool borderBottom : true
    property bool borderLeft : true
    property bool borderRight : true

    // slant dirs
    property int arrowLeft : -1
    property int arrowRight : 1

    property bool hovered : false
    property bool active : false

    // progress
    property real fillProgress : 0.0
    property color fillProgressColor : Theme.invArrowshapeCol

    readonly property int w : Math.round(width)
    readonly property int h : Math.round(height)
    readonly property real d : Math.min(arrowDepth, Math.floor(w * 0.25))
    readonly property real r : Math.min(cornerRadius, Math.floor(h * 0.35))

    // edge coords
    readonly property real tlX : arrowLeft === 1 ? d : 0
    readonly property real blX : arrowLeft === -1 ? d : 0
    readonly property real trX : w - (arrowRight === -1 ? d : 0)
    readonly property real brX : w - (arrowRight === 1 ? d : 0)

    readonly property int leftInset : Math.round(Math.max(tlX, blX) + 8)
    readonly property int rightInset : Math.round(w - Math.min(trX, brX) + 8)

    default property alias innerContent : container.data

    property color resolvedBoxColor : root.active
        ? root.activeColor
        : (root.hovered ? root.hoverColor : root.boxColor)

    property color resolvedBorderColor : (root.active || root.hovered)
        ? root.activeBorderColor
        : root.borderColor

    Behavior on resolvedBoxColor{
        ColorAnimation{ duration : 150; easing.type : Easing.OutCubic }
    }

    Behavior on resolvedBorderColor{
        ColorAnimation{ duration : 150; easing.type : Easing.OutCubic }
    }

    Behavior on fillProgress{
        NumberAnimation{ duration : 350; easing.type : Easing.OutQuint }
    }

    // shape
    Shape{
        anchors.fill : parent
        antialiasing : true
        preferredRendererType : Shape.CurveRenderer

        // fill
        ShapePath{
            fillColor : root.resolvedBoxColor
            strokeWidth : 0
            strokeColor : "transparent"

            startX : root.tlX + root.r; startY : 0
            PathLine{ x : root.trX - root.r; y : 0 }
            PathQuad{ x : root.trX; y : root.r; controlX : root.trX; controlY : 0 }
            PathLine{ x : root.brX; y : root.h - root.r }
            PathQuad{ x : root.brX - root.r; y : root.h; controlX : root.brX; controlY : root.h }
            PathLine{ x : root.blX + root.r; y : root.h }
            PathQuad{ x : root.blX; y : root.h - root.r; controlX : root.blX; controlY : root.h }
            PathLine{ x : root.tlX; y : root.r }
            PathQuad{ x : root.tlX + root.r; y : 0; controlX : root.tlX; controlY : 0 }
        }

        // sheen
        ShapePath{
            fillColor : Qt.rgba(1, 1, 1, root.hovered ? 0.07 : 0.035)
            strokeWidth : 0
            strokeColor : "transparent"

            startX : root.tlX + root.r; startY : 0
            PathLine{ x : root.trX - root.r; y : 0 }
            PathQuad{ x : root.trX; y : root.r; controlX : root.trX; controlY : 0 }
            PathLine{ x : (root.trX + root.brX) / 2; y : root.h / 2 }
            PathLine{ x : (root.tlX + root.blX) / 2; y : root.h / 2 }
            PathLine{ x : root.tlX; y : root.r }
            PathQuad{ x : root.tlX + root.r; y : 0; controlX : root.tlX; controlY : 0 }
        }

        // border
        ShapePath{
            fillColor : "transparent"
            strokeWidth : root.borderWidth
            strokeColor : root.resolvedBorderColor
            joinStyle : ShapePath.RoundJoin

            startX : root.tlX + root.r; startY : 0.5
            PathLine{ x : root.trX - root.r; y : 0.5 }
            PathQuad{ x : root.trX - 0.5; y : root.r; controlX : root.trX - 0.5; controlY : 0.5 }
            PathLine{ x : root.brX - 0.5; y : root.h - root.r }
            PathQuad{ x : root.brX - root.r; y : root.h - 0.5; controlX : root.brX - 0.5; controlY : root.h - 0.5 }
            PathLine{ x : root.blX + root.r; y : root.h - 0.5 }
            PathQuad{ x : root.blX + 0.5; y : root.h - root.r; controlX : root.blX + 0.5; controlY : root.h - 0.5 }
            PathLine{ x : root.tlX + 0.5; y : root.r }
            PathQuad{ x : root.tlX + root.r; y : 0.5; controlX : root.tlX + 0.5; controlY : 0.5 }
        }
    }

    // progress bar
    Rectangle{
        visible : root.fillProgress > 0.005
        anchors.bottom : parent.bottom
        anchors.bottomMargin : 2
        x : Math.max(root.tlX, root.blX) + root.r
        height : 2
        radius : 1
        width : Math.max(0, (Math.min(root.trX, root.brX) - Math.max(root.tlX, root.blX) - root.r * 2) * Math.max(0, Math.min(1, root.fillProgress)))
        color : root.fillProgressColor
        opacity : 0.9
    }

    Item{
        id : container
        anchors.fill : parent
        anchors.leftMargin : root.leftInset
        anchors.rightMargin : root.rightInset
    }
}