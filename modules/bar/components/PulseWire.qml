import Quickshell
import QtQuick
import Quickshell.Io
import Quickshell.Services.Pipewire
import "../../.."

ArrowShape {
    id: pulseMain
    height: parent ? parent.height : 28
    width: Math.round(volOuterRow.implicitWidth + leftInset + rightInset + 4)
    arrowLeft: -1
    arrowRight: -1
    hovered: pipeWireCtrl.containsMouse

    PwObjectTracker {
        objects: Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : []
    }

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property real currAudioSinkVolume: (sink && sink.audio) ? sink.audio.volume : 0
    readonly property bool currAudioSinkMuted: (sink && sink.audio) ? sink.audio.muted : false
    readonly property string volumeDb: currAudioSinkVolume > 0 ? (60 * Math.log10(currAudioSinkVolume)).toFixed(1) : "-Inf"

    fillProgress: currAudioSinkMuted ? 0.0 : Math.min(1.0, currAudioSinkVolume)
    fillProgressColor: currAudioSinkVolume > 1.0 ? Theme.flakeErrorCol : Theme.invArrowshapeCol

    Behavior on width {
        NumberAnimation { duration: 200; easing.type: Easing.OutQuint }
    }

    Process {
        id: openPavucontrol
        command: ["sh", "-c", "pavucontrol &"]
    }

    Row {
        id: volOuterRow
        anchors.centerIn: parent
        spacing: 7

        Item {
            anchors.verticalCenter: parent.verticalCenter
            height: 17
            width: 17

            Image {
                anchors.fill: parent
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
                antialiasing: true
                visible: !pulseMain.sink || pulseMain.sink.nickname !== "Headphones"
                source: {
                    if (pulseMain.currAudioSinkMuted || pulseMain.currAudioSinkVolume === 0) return "svgs/pulsewire/speakerMute2.svg";
                    if (pulseMain.currAudioSinkVolume >= 0.74) return "svgs/pulsewire/speakerFull.svg";
                    if (pulseMain.currAudioSinkVolume >= 0.30) return "svgs/pulsewire/speakerMid.svg";
                    return "svgs/pulsewire/speakerLow.svg";
                }
            }

            Image {
                anchors.fill: parent
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
                antialiasing: true
                visible: pulseMain.sink && pulseMain.sink.nickname === "Headphones"
                source: "svgs/pulsewire/headphone.svg"
            }
        }

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            Text {
                anchors.verticalCenter: parent.verticalCenter
                font.pixelSize: 12
                font.family: Theme.pulseFont
                font.weight: Font.Black
                font.letterSpacing: 0.2
                color: pulseMain.currAudioSinkMuted ? Qt.alpha(Theme.pulseVolfontCol, 0.5) : Theme.pulseVolfontCol
                text: pulseMain.currAudioSinkMuted ? "MUTE" : (Math.round(pulseMain.currAudioSinkVolume * 100) + "%")
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                font.pixelSize: 10
                font.family: Theme.pulseDBFont
                font.weight: Font.DemiBold
                color: Qt.alpha(Theme.pulseDBfontCol, 0.65)
                text: {
                    if (pulseMain.volumeDb === "-Inf") return "-∞dB";
                    let num = parseFloat(pulseMain.volumeDb);
                    return (num > 0 ? "+" : "") + pulseMain.volumeDb + "dB";
                }
            }
        }
    }

    MouseArea {
        id: pipeWireCtrl
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.AllButtons

        onClicked: (mouse) => {
            if (!pulseMain.sink || !pulseMain.sink.audio) return;
            if (mouse.button === Qt.LeftButton || mouse.button === Qt.RightButton) {
                pulseMain.sink.audio.muted = !pulseMain.currAudioSinkMuted;
            } else if (mouse.button === Qt.MiddleButton) {
                openPavucontrol.running = false;
                openPavucontrol.running = true;
            }
        }

        onWheel: (wheel) => {
            if (!pulseMain.sink || !pulseMain.sink.audio) return;
            if (wheel.angleDelta.y > 0) {
                pulseMain.sink.audio.volume = Math.min(1.5, pulseMain.sink.audio.volume + 0.05);
            } else if (wheel.angleDelta.y < 0) {
                pulseMain.sink.audio.volume = Math.max(0.0, pulseMain.sink.audio.volume - 0.05);
            }
        }
    }
}