// Kijk & luister: tv en video (websites), radio (speelt hier) en podcasts/muziek (websites).
// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: page
    color: glass ? "#0A0F1E" : "#F7F4EE"
    required property real s
    signal back()

    // Glas-thema (gekozen op de beheerpagina): donker met gloed en doorschijnende kaarten
    readonly property bool glass: agenda.settings.theme === "glas" && agenda.settings.contrast !== true
    readonly property real glassAlpha: 1 - Math.max(50, Math.min(95, agenda.settings.glassTransparency || 80)) / 100
    readonly property color cardBg: glass ? Qt.rgba(1, 1, 1, glassAlpha) : "#FFFFFF"
    readonly property color pressBg: glass ? "#40FFFFFF" : "#DDE3EA"
    readonly property color lineColor: glass ? "#40FFFFFF" : "#14000000"
    GlassBackground { anchors.fill: parent; visible: page.glass }

    readonly property color ink: glass ? "#FFFFFF" : "#1F2A44"
    readonly property color soft: glass ? "#C3CAE0" : "#4A5266"
    property string section: "video"

    readonly property var sections: [
        { key: "video", title: "Tv en video", icon: "📺", model: webVideo },
        { key: "radio", title: "Radio", icon: "📻", model: radio },
        { key: "podcasts", title: "Podcasts", icon: "🎙️", model: webPodcasts },
        { key: "muziek", title: "Muziek", icon: "🎵", model: webMusic }
    ]
    readonly property var current: sections.find(x => x.key === section)

    // De radio speelt in het startscherm (Main.qml), zodat hij doorspeelt op andere schermen
    required property var home
    readonly property int radioRow: home.radioRow
    function playRadio(row) { home.playRadio(row) }
    function stopRadio() { home.stopRadio() }

    function open(model, row) {
        if (model === radio) {
            if (radio.isStation(row)) playRadio(row)
            return
        }
        stopRadio()
        model.launch(row)
        homeBridge.externalLaunched()
        console.info("Stream opened: " + model.nameAt(row))
        stats.count("stream", model.nameAt(row))
    }

    // ---------- Kop ----------
    RowLayout {
        id: top
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 40 * page.s }
        height: 120 * page.s
        spacing: 24 * page.s

        Rectangle {
            Layout.preferredWidth: 220 * page.s; Layout.preferredHeight: 100 * page.s
            radius: 24 * page.s
            color: backTap.pressed ? page.pressBg : page.cardBg
            border.color: page.lineColor; border.width: 2
            Text { anchors.centerIn: parent; text: "‹  Terug"; font.pixelSize: 40 * page.s; font.bold: true; color: page.ink }
            TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; id: backTap; onTapped: page.back() }
        }
        Text {
            Layout.fillWidth: true
            text: "🎧  Kijk & luister"
            font.pixelSize: 64 * page.s; font.bold: true; color: page.ink
        }
    }

    // ---------- Soorten ----------
    Row {
        id: tabs
        anchors { left: parent.left; top: top.bottom; leftMargin: 40 * page.s; topMargin: 16 * page.s }
        spacing: 20 * page.s
        Repeater {
            model: page.sections
            delegate: Rectangle {
                required property var modelData
                readonly property bool on: page.section === modelData.key
                width: 380 * page.s; height: 110 * page.s
                radius: 28 * page.s
                color: on ? (page.glass ? "#B32E8B57" : "#2E8B57") : (tabTap.pressed ? page.pressBg : page.cardBg)
                border.color: page.lineColor; border.width: on ? 0 : 2
                Row {
                    anchors.centerIn: parent
                    spacing: 16 * page.s
                    Text { text: modelData.icon; font.family: Qt.platform.os === "windows" ? "Segoe UI Emoji" : "Noto Color Emoji"; font.pixelSize: 52 * page.s; anchors.verticalCenter: parent.verticalCenter }
                    Text { text: modelData.title; font.pixelSize: 40 * page.s; font.bold: true; color: on ? "#FFFFFF" : page.ink; anchors.verticalCenter: parent.verticalCenter }
                }
                TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; id: tabTap; onTapped: page.section = modelData.key }
            }
        }
    }

    // ---------- Tegels ----------
    GridView {
        id: grid
        anchors { left: parent.left; right: parent.right; top: tabs.bottom; bottom: nowPlaying.visible ? nowPlaying.top : parent.bottom; margins: 40 * page.s; topMargin: 32 * page.s
                  bottomMargin: overflow ? 140 * page.s : 40 * page.s }
        // Passen niet alle tegels? Dan onderaan ruimte voor de knop "Meer" (cellHeight hangt alleen van de breedte af)
        readonly property bool overflow: Math.ceil(count / columns) * cellHeight > page.height - tabs.y - tabs.height - 72 * page.s - (nowPlaying.visible ? nowPlaying.height + 40 * page.s : 40 * page.s)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        readonly property int columns: 5
        cellWidth: width / columns
        cellHeight: cellWidth * 0.72
        model: page.current.model

        delegate: Item {
            required property int index
            required property string name
            required property var iconSource
            required property var accent
            readonly property bool isAdd: page.current.model === radio && !radio.isStation(index)
            readonly property bool playing: page.current.model === radio && page.radioRow === index
            width: grid.cellWidth; height: grid.cellHeight
            visible: !isAdd

            Rectangle {
                anchors { fill: parent; margins: 12 * page.s }
                radius: 28 * page.s
                color: tileTap.pressed ? Qt.darker(String(accent || "#3A4A6B"), 1.2) : String(accent || "#3A4A6B")
                border.color: playing ? "#F2B33D" : "transparent"
                border.width: 8 * page.s

                Image {
                    id: logo
                    anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: parent.height * 0.14 }
                    width: parent.width * 0.42; height: parent.height * 0.42
                    fillMode: Image.PreserveAspectFit
                    source: String(iconSource || "").startsWith("glyph:") ? "" : (iconSource || "")
                    asynchronous: true
                    sourceSize.width: 256
                }
                // Nog geen logo (bijvoorbeeld nog geen internet gehad): de naam groot in het midden,
                // zodat NPO Start en Netflix niet allebei een "N" zijn
                Text {
                    anchors { fill: parent; margins: 18 * page.s }
                    visible: logo.status !== Image.Ready
                    text: (playing ? "▶ " : "") + name
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    wrapMode: Text.WordWrap; maximumLineCount: 2
                    font.pixelSize: 54 * page.s; font.bold: true; color: "#FFFFFF"
                    fontSizeMode: Text.Fit; minimumPixelSize: 34 * page.s
                    style: Text.Raised; styleColor: "#40000000"
                }
                Text {
                    visible: logo.status === Image.Ready
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 16 * page.s }
                    horizontalAlignment: Text.AlignHCenter
                    text: (playing ? "▶ " : "") + name
                    font.pixelSize: 34 * page.s; font.bold: true; color: "#FFFFFF"
                    elide: Text.ElideRight
                    style: Text.Raised; styleColor: "#40000000"
                }
                TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; id: tileTap; onTapped: page.open(page.current.model, index) }
            }
        }
    }

    // Er staan meer tegels onder de rand: duidelijke knop "Meer" (tik = een rij verder)
    Rectangle {
        id: moreHint
        visible: grid.overflow
        opacity: grid.atYEnd ? 0.35 : 1
        anchors { horizontalCenter: grid.horizontalCenter; top: grid.bottom; topMargin: 24 * page.s }
        width: moreText.implicitWidth + 72 * page.s; height: 88 * page.s
        radius: height / 2
        color: moreTap.pressed ? "#000000" : "#E61F2A44"
        border.color: "#FFFFFF"; border.width: 3 * page.s
        Text { id: moreText; anchors.centerIn: parent; text: "Meer  ↓"; font.pixelSize: 42 * page.s; font.bold: true; color: "#FFFFFF" }
        TapHandler {
            id: moreTap
            gesturePolicy: TapHandler.ReleaseWithinBounds
            onTapped: grid.contentY = Math.min(grid.contentY + grid.cellHeight, grid.contentHeight - grid.height + grid.originY)
        }
    }

    // ---------- Nu op de radio ----------
    Rectangle {
        id: nowPlaying
        visible: page.radioRow >= 0
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 40 * page.s }
        height: 140 * page.s
        radius: 28 * page.s
        color: "#1F2A44"
        RowLayout {
            anchors { fill: parent; leftMargin: 32 * page.s; rightMargin: 24 * page.s }
            spacing: 24 * page.s
            Text {
                Layout.fillWidth: true
                text: page.radioRow >= 0 ? "📻  " + radio.nameAt(page.radioRow) + (page.home.radioPlaying ? "" : "  (laden…)") : ""
                font.pixelSize: 44 * page.s; font.bold: true; color: "#FFFFFF"
                elide: Text.ElideRight
            }
            Rectangle {
                Layout.preferredWidth: 260 * page.s; Layout.preferredHeight: 96 * page.s
                radius: 24 * page.s
                color: stopTap.pressed ? "#B03A2E" : "#E74C3C"
                Text { anchors.centerIn: parent; text: "■  Stop"; font.pixelSize: 40 * page.s; font.bold: true; color: "#FFFFFF" }
                TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; id: stopTap; onTapped: page.stopRadio() }
            }
        }
    }

    Component.onCompleted: console.info("Stream screen opened; video " + webVideo.count + " radio " + radio.count + " podcasts " + webPodcasts.count)
}
