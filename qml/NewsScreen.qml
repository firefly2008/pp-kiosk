// Nieuws: de berichten van NOS rustig lezen, één bericht per keer. Het hele bericht en de lijst scrollen met de vinger.
// Zelfde thema als het startscherm (bij Glas: donker met zachte gloed en doorschijnende kaarten).
// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: page
    color: glass ? "#0A0F1E" : "#F7F4EE"
    // Zelfde thema als de rest van de kiosk: Glas = donker met gloed, anders licht
    readonly property bool glass: agenda.settings.theme === "glas" && agenda.settings.contrast !== true
    readonly property color ink: glass ? "#FFFFFF" : "#1F2A44"
    readonly property color soft: glass ? "#C3CAE0" : "#4A5266"
    readonly property color soft2: glass ? "#E6EAF5" : "#3A4560"
    readonly property color accent: glass ? "#8BE9C0" : "#2E8B57"
    readonly property color warn: glass ? "#FF8A80" : "#C0392B"
    readonly property color pressBg: glass ? "#40FFFFFF" : "#DDE3EA"
    readonly property color fillBg: glass ? "#26FFFFFF" : "#FFFFFF"
    readonly property color rowBg: glass ? "#14FFFFFF" : "#F2F4F7"
    required property real s
    property int current: 0
    signal back()

    readonly property var items: news.headlines
    readonly property var item: items.length > 0 ? items[Math.min(current, items.length - 1)] : null
    readonly property color glassCard: glass ? "#1FFFFFFF" : "#FFFFFF"
    readonly property color glassLine: glass ? "#40FFFFFF" : "#1F000000"
    readonly property string emojiFont: Qt.platform.os === "windows" ? "Segoe UI Emoji" : "Noto Color Emoji"

    function go(d) {
        if (items.length === 0) return
        current = (current + d + items.length) % items.length
        hideTimer.restart()
    }
    onCurrentChanged: { reader.contentY = 0; headList.positionViewAtIndex(current, ListView.Contain) }
    // Na 3 minuten zonder aanraken terug naar het startscherm
    Timer { id: hideTimer; interval: 3 * 60 * 1000; running: true; onTriggered: page.back() }

    component Pill: Rectangle {
        property string label
        signal hit()
        Layout.preferredHeight: 100 * page.s
        Layout.preferredWidth: 300 * page.s
        radius: height / 2
        color: pt.pressed ? page.pressBg : page.fillBg
        border.color: page.glassLine; border.width: 2
        Text { anchors.centerIn: parent; text: parent.label; font.pixelSize: 40 * page.s; font.bold: true; color: page.ink }
        TapHandler { id: pt; gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: parent.hit() }
    }

    GlassBackground { anchors.fill: parent; visible: page.glass }

    // ---------- Kop ----------
    RowLayout {
        id: top
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 40 * page.s }
        height: 110 * page.s
        spacing: 24 * page.s
        Rectangle {
            Layout.preferredWidth: 220 * page.s; Layout.preferredHeight: 100 * page.s
            radius: height / 2
            color: backTap.pressed ? page.pressBg : page.glassCard
            border.color: page.glassLine; border.width: 2
            Text { anchors.centerIn: parent; text: "‹  Terug"; font.pixelSize: 40 * page.s; font.bold: true; color: page.ink }
            TapHandler { id: backTap; gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: page.back() }
        }
        Rectangle {
            Layout.preferredHeight: 72 * page.s
            Layout.preferredWidth: nosLabel.implicitWidth + 40 * page.s
            radius: 18 * page.s
            color: "#E1251B"
            Text { id: nosLabel; anchors.centerIn: parent; text: "NOS"; font.pixelSize: 40 * page.s; font.bold: true; font.letterSpacing: 3 * page.s; color: "#FFFFFF" }
        }
        Text {
            Layout.fillWidth: true
            text: "Nieuws"
            font.pixelSize: 72 * page.s; font.bold: true; color: page.ink; font.letterSpacing: -1 * page.s
        }
        Text {
            visible: page.items.length > 0
            text: (page.current + 1) + " van " + page.items.length
            font.pixelSize: 36 * page.s; color: page.soft
        }
    }

    // ---------- Het bericht ----------
    Rectangle {
        id: article
        anchors { left: parent.left; top: top.bottom; bottom: parent.bottom; margins: 40 * page.s; topMargin: 24 * page.s }
        width: (parent.width - 120 * page.s) * 0.64
        radius: 40 * page.s
        color: page.glassCard
        border.color: page.glassLine; border.width: 2
        clip: true

        Text {
            anchors.centerIn: parent
            visible: page.item === null
            width: parent.width - 120 * page.s
            horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
            text: "📰  Het nieuws is er even niet."
            font.pixelSize: 44 * page.s; color: page.soft
        }

        ColumnLayout {
            visible: page.item !== null
            anchors { fill: parent; margins: 44 * page.s }
            spacing: 18 * page.s
            // Foto, kop en de hele tekst: scrollt met de vinger (omhoog/omlaag)
            Flickable {
                id: reader
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: width
                contentHeight: readerCol.implicitHeight
                flickableDirection: Flickable.VerticalFlick
                boundsBehavior: Flickable.StopAtBounds
                onMovementStarted: hideTimer.restart()
                Column {
                    id: readerCol
                    width: reader.width
                    spacing: 22 * page.s
                    RowLayout {
                        width: parent.width
                        spacing: 36 * page.s
                        Image {
                            id: photo
                            Layout.alignment: Qt.AlignTop
                            Layout.preferredWidth: visible ? 440 * page.s : 0
                            Layout.preferredHeight: 300 * page.s
                            visible: !!(page.item && page.item.image) && status !== Image.Error
                            source: page.item && page.item.image ? page.item.image : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            sourceSize.width: 900
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignTop
                            spacing: 16 * page.s
                            Text {
                                Layout.fillWidth: true
                                text: page.item ? page.item.title : ""
                                font.pixelSize: 56 * page.s; font.bold: true; color: page.ink
                                wrapMode: Text.WordWrap
                                lineHeight: 1.05
                            }
                            Text {
                                visible: !!(page.item && page.item.time)
                                text: page.item ? "Om " + page.item.time + " uur" : ""
                                font.pixelSize: 32 * page.s; color: page.accent; font.bold: true
                            }
                        }
                    }
                    // De hele tekst van het bericht, niets afgekapt
                    Text {
                        id: bodyBelow
                        width: parent.width
                        visible: !!(page.item && page.item.text)
                        text: page.item ? page.item.text : ""
                        font.pixelSize: 36 * page.s; color: page.soft2
                        lineHeight: 1.2
                        wrapMode: Text.WordWrap
                    }
                    Item { width: 1; height: 20 * page.s }
                }
            }
            // Laat zien dat er nog meer tekst is
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 6 * page.s
                radius: height / 2
                color: page.fillBg
                visible: reader.contentHeight > reader.height + 2
                Rectangle {
                    height: parent.height; radius: height / 2
                    color: page.accent
                    width: Math.max(40 * page.s, parent.width * reader.height / Math.max(1, reader.contentHeight))
                    x: (parent.width - width) * (reader.contentY / Math.max(1, reader.contentHeight - reader.height))
                }
            }
            // Vorige / volgende
            RowLayout {
                Layout.fillWidth: true
                spacing: 20 * page.s
                Pill { label: "‹  Vorige"; onHit: page.go(-1) }
                Item { Layout.fillWidth: true }
                Pill {
                    visible: agenda.settings.readAloud !== false
                    label: "🔊  Voorlezen"
                    onHit: { if (page.item) speaker.say(page.item.title + ". " + (page.item.text || "")); hideTimer.restart() }
                }
                Item { Layout.fillWidth: true }
                Pill { label: "Volgende  ›"; onHit: page.go(1) }
            }
        }
    }

    // ---------- Alle koppen: tik om te lezen (de lijst scrollt met de vinger) ----------
    ListView {
        id: headList
        anchors { left: article.right; right: parent.right; top: article.top; bottom: article.bottom; leftMargin: 40 * page.s; rightMargin: 40 * page.s }
        spacing: 12 * page.s
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: page.items.length
        readonly property real rowHeight: (height - 7 * spacing) / 8
        onMovementStarted: hideTimer.restart()
        Component.onCompleted: positionViewAtIndex(page.current, ListView.Contain)
        delegate: Rectangle {
            required property int index
            readonly property bool on: index === page.current
            width: ListView.view.width; height: headList.rowHeight
            radius: 24 * page.s
            color: on ? "#662E8B57" : rowTap.pressed ? page.pressBg : page.glassCard
            border.color: on ? page.accent : page.glassLine; border.width: on ? 3 : 2
            RowLayout {
                anchors { fill: parent; leftMargin: 22 * page.s; rightMargin: 22 * page.s }
                spacing: 16 * page.s
                Text {
                    text: page.items[index] ? page.items[index].time : ""
                    font.pixelSize: 30 * page.s; color: page.soft
                }
                Text {
                    Layout.fillWidth: true
                    text: page.items[index] ? page.items[index].title : ""
                    font.pixelSize: 28 * page.s; font.bold: on; color: page.ink
                    wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
                }
            }
            TapHandler { id: rowTap; gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: { page.current = index; hideTimer.restart() } }
        }
    }
    // Schuifbalkje naast de lijst
    Rectangle {
        anchors { left: headList.right; leftMargin: 12 * page.s; top: headList.top; bottom: headList.bottom }
        width: 6 * page.s; radius: width / 2
        color: page.fillBg
        visible: headList.contentHeight > headList.height + 2
        Rectangle {
            width: parent.width; radius: width / 2
            color: page.accent
            height: Math.max(40 * page.s, parent.height * headList.height / Math.max(1, headList.contentHeight))
            y: (parent.height - height) * (headList.contentY - headList.originY) / Math.max(1, headList.contentHeight - headList.height)
        }
    }

    // Vegen naar links/rechts over het bericht = volgende/vorige
    DragHandler {
        parent: article
        target: null
        xAxis.enabled: true; yAxis.enabled: false
        onActiveChanged: if (!active && Math.abs(centroid.position.x - centroid.pressPosition.x) > 160 * page.s)
                             page.go(centroid.position.x < centroid.pressPosition.x ? 1 : -1)
    }

    Component.onCompleted: console.info("News page opened: " + items.length + " items, text " + (item && item.text ? "yes" : "no")
                                        + " length " + (item && item.text ? item.text.length : 0) + " list " + headList.count)
}
