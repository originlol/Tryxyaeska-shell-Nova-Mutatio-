import Quickshell
import QtQuick
import Quickshell.Services.SystemTray
import "../../.."

ArrowShape {
    id: trayRoot
    height: parent ? parent.height : 28
    arrowLeft: -1
    arrowRight: 0
    hovered: trayHover.hovered

    readonly property var filteredItems: SystemTray.items
        ? SystemTray.items.values.filter(x => !["Network", "blueman"].includes(x.title))
        : []

    width: Math.round(Math.max(76, trayRow.implicitWidth + leftInset + rightInset + 6))

    Behavior on width {
        NumberAnimation { duration: 220; easing.type: Easing.OutQuint }
    }

    HoverHandler {
        id: trayHover
    }

    Row {
        id: trayRow
        anchors.centerIn: parent
        spacing: 10
        height: parent.height

        Repeater {
            model: trayRoot.filteredItems

            delegate: Item {
                id: trayDelegate
                required property var modelData
                anchors.verticalCenter: parent.verticalCenter
                height: 20
                width: 20

                Image {
                    anchors.centerIn: parent
                    height: 16
                    width: 16
                    source: trayDelegate.modelData.icon
                    antialiasing: true
                    smooth: true
                    scale: iconMouse.containsMouse ? 1.18 : 1.0
                    Behavior on scale {
                        NumberAnimation { duration: 150; easing.type: Easing.OutBack }
                    }
                }

                MouseArea {
                    id: iconMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    onClicked: (mouse) => {
                        if (mouse.button === Qt.LeftButton) {
                            trayDelegate.modelData.activate()
                            myPopup.close()
                        } else if (mouse.button === Qt.RightButton && trayDelegate.modelData.menu) {
                            myPopup.toggle()
                        }
                    }
                }

                HoverHandler {
                    id: barHover
                    onHoveredChanged: {
                        if (hovered && trayDelegate.modelData.menu) {
                            myPopup.open()
                        }
                    }
                }

                Timer {
                    interval: 150
                    running: myPopup.isOpen && !barHover.hovered && !myPopup.isHovered && myPopup.openSubmenuCount === 0
                    onTriggered: myPopup.close()
                }

                AnimatedPopup {
                    id: myPopup
                    anchorItem: trayDelegate
                    parentWindow: statusBar
                    popupHeight: mainRoot.children ? mainRoot.children.values.filter(x => !x.isSeparator).length * 35 + 15 : 40
                    property int openSubmenuCount: 0
                    menuGap: -8
                    src: Theme.traypopupbackground
                    blurEnabled: Theme.trayblurEnabled
                    blur: Theme.trayblur
                    blurMax: Theme.trayblurmax
                    contrast: Theme.traycontrast
                    saturation: Theme.traysaturation
                    imgOpac: Theme.trayimageopacity
                    brightness: Theme.traybrightness
                    colorization: Theme.traycolorization
                    colorizationColor: Theme.colorizationColor

                    QsMenuOpener {
                        id: mainRoot
                        menu: trayDelegate.modelData.menu
                    }

                    property int maxCharCount: {
                        if (!mainRoot.children) return 0;
                        let max = 0;
                        let items = mainRoot.children.values.filter(x => !x.isSeparator);
                        for (let i = 0; i < items.length; i++) {
                            if (items[i].text && items[i].text.length > max) {
                                max = items[i].text.length;
                            }
                        }
                        return max;
                    }
                    popupWidth: Math.max(130, Math.min(230, (maxCharCount * 8) + 50))

                    Column {
                        height: parent.height
                        width: parent.width
                        spacing: 5
                        anchors.bottomMargin: 15

                        Repeater {
                            model: mainRoot.children ? mainRoot.children.values.filter(x => !x.isSeparator) : []

                            Rectangle {
                                id: mainMenuItem
                                required property var modelData
                                height: 30
                                width: parent.width
                                color: "transparent"

                                property bool hasSubmenu: modelData.hasChildren

                                Text {
                                    font.pixelSize: Theme.trayFontSize
                                    font.family: Theme.trayFont
                                    color: btn1.containsMouse ? "white" : Theme.traypopuptextCol
                                    text: mainMenuItem.modelData.text
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    anchors.leftMargin: 15
                                    width: parent.width - 30
                                    horizontalAlignment: Text.AlignLeft
                                    elide: Text.ElideRight
                                    font.bold: true
                                    Behavior on color { ColorAnimation { duration: 150 } }
                                }

                                HoverHandler {
                                    id: itemHover
                                    onHoveredChanged: {
                                        if (hovered && mainMenuItem.hasSubmenu) {
                                            childPopup.open()
                                        }
                                    }
                                }

                                Timer {
                                    interval: 150
                                    running: childPopup.isOpen && !itemHover.hovered && !childPopup.isHovered
                                    onTriggered: childPopup.close()
                                }

                                MouseArea {
                                    id: btn1
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor

                                    onClicked: {
                                        if (!mainMenuItem.hasSubmenu) {
                                            mainMenuItem.modelData.triggered()
                                            myPopup.close()
                                        }
                                    }
                                }

                                AnimatedPopup {
                                    id: childPopup
                                    anchorItem: mainMenuItem
                                    parentWindow: statusBar
                                    menuGap: -12
                                    popupAnchorEdges: Edges.Left | Edges.Top
                                    popupAnchorGravity: Edges.Left | Edges.Bottom
                                    animatesLeft: true
                                    src: Theme.trayCpopupbackground
                                    blurEnabled: Theme.trayCblurEnabled
                                    blur: Theme.trayCblur
                                    blurMax: Theme.trayCblurmax
                                    contrast: Theme.trayCcontrast
                                    saturation: Theme.trayCsaturation
                                    imgOpac: Theme.trayCimageopacity
                                    brightness: Theme.trayCbrightness
                                    colorization: Theme.trayCcolorization
                                    colorizationColor: Theme.trayCcolorizationCol

                                    onIsOpenChanged: {
                                        if (isOpen) myPopup.openSubmenuCount++
                                        else myPopup.openSubmenuCount--
                                    }

                                    QsMenuOpener {
                                        id: subMenu
                                        menu: mainMenuItem.hasSubmenu ? mainMenuItem.modelData : null
                                    }

                                    popupHeight: subMenu.children ? subMenu.children.values.filter(x => !x.isSeparator).length * 35 + 15 : 0

                                    property int maxCharCount: {
                                        if (!subMenu.children) return 0;
                                        let max = 0;
                                        let items = subMenu.children.values.filter(x => !x.isSeparator);
                                        for (let i = 0; i < items.length; i++) {
                                            if (items[i].text && items[i].text.length > max) {
                                                max = items[i].text.length;
                                            }
                                        }
                                        return max;
                                    }

                                    popupWidth: Math.max(130, Math.min(200, (maxCharCount * 8) + 50))

                                    Column {
                                        height: parent.height
                                        width: parent.width
                                        spacing: 5
                                        anchors.bottomMargin: 15

                                        Repeater {
                                            model: subMenu.children ? subMenu.children.values.filter(x => !x.isSeparator) : null

                                            Rectangle {
                                                required property var modelData
                                                height: 30
                                                width: parent.width
                                                color: "transparent"

                                                Text {
                                                    font.pixelSize: Theme.trayCFontSize
                                                    font.family: Theme.trayFont
                                                    color: btn2.containsMouse ? "white" : Theme.trayCpopuptextCol
                                                    text: modelData.text
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    anchors.left: parent.left
                                                    anchors.leftMargin: 15
                                                    width: parent.width - 30
                                                    horizontalAlignment: Text.AlignLeft
                                                    elide: Text.ElideRight
                                                    font.bold: true
                                                    Behavior on color { ColorAnimation { duration: 150 } }
                                                }

                                                MouseArea {
                                                    id: btn2
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        modelData.triggered()
                                                        childPopup.close()
                                                        myPopup.close()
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

// QsMenuOpener {
                //     id: mainRoot
                //     menu: modelData.menu
                // }

                // QsMenuOpener {
                //     id: subMenu
                //     menu:mainRoot.children.values[2]
                // }

                // Text {
                //     anchors.centerIn: parent
                //     color: "white"
                //     text: subMenu.children.values[0].text
                // }