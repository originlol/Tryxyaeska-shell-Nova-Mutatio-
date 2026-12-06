import Quickshell
import QtQuick
import Quickshell.Services.Mpris
import Quickshell.Io
import "../../.."
import Quickshell.Hyprland

ArrowShape {
    id: pulseMain
    height: parent ? parent.height : 28
    arrowLeft: -1
    arrowRight: 1
    hovered: mprisHover.hovered

    property var sources: Mpris.players.values
    property var spotifyMpris: sources.filter(x => x.identity === "Spotify")
    property var spotifyPl: spotifyMpris.length > 0 ? spotifyMpris[0] : null
    readonly property var activePlayer: spotifyPl
        ? spotifyPl
        : (sources.length > 0 && sources[0].trackTitle.length !== 0 ? sources[0] : null)

    readonly property bool isPlaying: activePlayer ? activePlayer.playbackState === MprisPlaybackState.Playing : false
    readonly property string displayTrack: {
        if (spotifyMpris.length > 0) {
            return spotifyMpris[0].trackTitle + (spotifyMpris[0].trackArtist !== "" ? " — " + spotifyMpris[0].trackArtist : "")
        } else if (sources.length > 0 && sources[0].trackTitle.length !== 0) {
            return sources[0].trackTitle + (sources[0].trackArtist !== "" ? " — " + sources[0].trackArtist : "")
        }
        return "MPRIS • OFFLINE"
    }

    property bool restartPr: false
    property real trackRatio: 0.0

    width: activePlayer ? 240 : 164
    fillProgress: isPlaying ? trackRatio : 0.0
    fillProgressColor: Theme.invArrowshapeCol

    Behavior on width {
        NumberAnimation { duration: 240; easing.type: Easing.OutQuint }
    }

    Timer {
        interval: 1000
        running: pulseMain.activePlayer !== null && pulseMain.isPlaying
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (pulseMain.activePlayer && pulseMain.activePlayer.length > 0) {
                pulseMain.trackRatio = Math.max(0, Math.min(1, pulseMain.activePlayer.position / pulseMain.activePlayer.length))
            } else {
                pulseMain.trackRatio = 0
            }
        }
    }

    Process {
        id: adClearPr
        command: ["sh", "-c", "killall spotify; sleep 1.7; hyprctl dispatch 'hl.dsp.exec_cmd(\"spotify\", { workspace = \"special:magic silent\" })'"]
        running: false
    }

    Timer {
        id: delayLock
        interval: 700
        repeat: false
        onTriggered: {
            if (pulseMain.spotifyPl) {
                pulseMain.spotifyPl.play()
                pulseMain.spotifyPl.next()
            }
            pulseMain.restartPr = false
        }
    }

    function adClear() {
        if (spotifyPl && spotifyPl.trackArtist === "" && !restartPr) {
            restartPr = true
            adClearPr.running = true
        }
    }

    onSpotifyPlChanged: {
        if (spotifyPl && restartPr) {
            delayLock.restart()
        }
    }

    Connections {
        target: pulseMain.spotifyPl
        function onTrackArtistChanged() { pulseMain.adClear() }
        function onTrackTitleChanged() { pulseMain.adClear() }
    }

    HoverHandler {
        id: mprisHover
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: (mouse) => {
            if (mouse.button === Qt.LeftButton && pulseMain.activePlayer && pulseMain.activePlayer.canTogglePlaying) {
                pulseMain.activePlayer.togglePlaying()
            } else if (mouse.button === Qt.RightButton) {
                pulseMain.adClear()
            }
        }
        onWheel: (wheel) => {
            if (!pulseMain.activePlayer) return
            if (wheel.angleDelta.y > 0 && pulseMain.activePlayer.canGoNext) {
                pulseMain.activePlayer.next()
            } else if (wheel.angleDelta.y < 0 && pulseMain.activePlayer.canGoPrevious) {
                pulseMain.activePlayer.previous()
            }
        }
    }

    Item {
        id: marqueeViewport
        anchors.fill: parent
        clip: true
        opacity: (mprisHover.hovered && pulseMain.activePlayer) ? 0.12 : 1.0
        Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

        readonly property bool needsScroll: trackText.implicitWidth > width && pulseMain.isPlaying

        Text {
            id: trackText
            anchors.verticalCenter: parent.verticalCenter
            x: marqueeViewport.needsScroll ? scrollOffset : Math.round(Math.max(0, (marqueeViewport.width - implicitWidth) / 2))
            font.pixelSize: 12
            font.weight: pulseMain.activePlayer ? Font.Black : Font.Bold
            font.letterSpacing: pulseMain.activePlayer ? 0.2 : 0.6
            font.family: Theme.mprisFont
            color: pulseMain.activePlayer ? Theme.mprisfontCol : Qt.alpha(Theme.mprisfontCol, 0.65)
            text: pulseMain.displayTrack

            property real scrollOffset: 0

            SequentialAnimation on scrollOffset {
                running: marqueeViewport.needsScroll
                loops: Animation.Infinite
                PauseAnimation { duration: 1400 }
                NumberAnimation {
                    from: 0
                    to: -(trackText.implicitWidth - marqueeViewport.width + 10)
                    duration: Math.max(1500, (trackText.implicitWidth - marqueeViewport.width) * 28)
                    easing.type: Easing.InOutSine
                }
                PauseAnimation { duration: 1400 }
                NumberAnimation {
                    to: 0
                    duration: 900
                    easing.type: Easing.OutCubic
                }
            }
        }
    }

    Row {
        anchors.centerIn: parent
        spacing: 18
        visible: opacity > 0
        opacity: (mprisHover.hovered && pulseMain.activePlayer) ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

        Text {
            text: "󰒮"
            font.pixelSize: 15
            font.bold: true
            color: prevMouse.containsMouse ? Theme.invArrowshapeCol : Theme.mprisfontCol
            MouseArea {
                id: prevMouse
                anchors.fill: parent
                anchors.margins: -6
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: if (pulseMain.activePlayer && pulseMain.activePlayer.canGoPrevious) pulseMain.activePlayer.previous()
            }
        }

        Text {
            text: pulseMain.isPlaying ? "󰏤" : "󰐊"
            font.pixelSize: 17
            font.bold: true
            color: playMouse.containsMouse ? Theme.invArrowshapeCol : Theme.mprisfontCol
            MouseArea {
                id: playMouse
                anchors.fill: parent
                anchors.margins: -6
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: if (pulseMain.activePlayer && pulseMain.activePlayer.canTogglePlaying) pulseMain.activePlayer.togglePlaying()
            }
        }

        Text {
            text: "󰒭"
            font.pixelSize: 15
            font.bold: true
            color: nextMouse.containsMouse ? Theme.invArrowshapeCol : Theme.mprisfontCol
            MouseArea {
                id: nextMouse
                anchors.fill: parent
                anchors.margins: -6
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: if (pulseMain.activePlayer && pulseMain.activePlayer.canGoNext) pulseMain.activePlayer.next()
            }
        }
    }
}