// Foto op een tegel van het startscherm (Unsplash), met ronde hoeken en een donkere rand onderaan voor de tekst.
// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Effects

Item {
    id: tp
    property url source
    property real radius: 0
    property bool shade: true      // donker verloop onderaan (voor tekst op de foto)
    readonly property bool ready: photo.status === Image.Ready
    onReadyChanged: if (ready) console.info("Tile photo shown")

    Image {
        id: photo
        anchors.fill: parent
        source: tp.source
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        smooth: true; mipmap: true
        visible: false
    }
    Rectangle {
        id: mask
        anchors.fill: parent
        radius: tp.radius
        layer.enabled: true
        visible: false
    }
    MultiEffect {
        anchors.fill: parent
        source: photo
        maskEnabled: true
        maskSource: mask
        visible: tp.ready
    }
    // Donker verloop onderaan: de naam van de tegel blijft goed leesbaar
    Rectangle {
        anchors.fill: parent
        radius: tp.radius
        visible: tp.ready && tp.shade
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#00000000" }
            GradientStop { position: 0.45; color: "#22000000" }
            GradientStop { position: 1.0; color: "#CC000000" }
        }
    }
}
