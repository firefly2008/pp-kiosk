// Mijn week: tik op "Mijn dag" op het startscherm. Vandaag en de 6 dagen erna op één scherm,
// zonder scrollen: rijen worden kleiner als een dag veel activiteiten heeft.
// Zelfde thema als het startscherm (licht, volwassen, Glas, hoog contrast).
// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: page
    required property real s
    required property var home
    signal back()

    readonly property bool glass: home.glass
    readonly property bool contrast: home.contrast
    readonly property real f: home.f
    color: contrast ? "#000000" : glass ? "#0A0F1E" : "#F7F4EE"
    readonly property color ink: home.ink
    readonly property color soft: home.soft
    readonly property color accent: home.green
    readonly property color cardBg: home.card
    readonly property color lineColor: home.line
    readonly property color pressBg: contrast ? "#333333" : glass ? "#40FFFFFF" : "#DDE3EA"
    readonly property string emojiFont: home.emojiFont

    property var days: agenda.week()
    Connections { target: agenda; function onChanged() { page.days = agenda.week() } }

    // Na 3 minuten vanzelf terug naar het startscherm
    Timer { interval: 3 * 60 * 1000; running: true; onTriggered: page.back() }
    GlassBackground { anchors.fill: parent; visible: page.glass }

    // ---------- Kop ----------
    RowLayout {
        id: top
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 32 * page.s }
        height: 100 * page.s
        spacing: 24 * page.s
        Rectangle {
            Layout.preferredWidth: 220 * page.s; Layout.preferredHeight: 96 * page.s
            radius: height / 2
            color: backTap.pressed ? page.pressBg : page.cardBg
            border.color: page.contrast ? "#FFFFFF" : page.lineColor; border.width: 2
            Text { anchors.centerIn: parent; text: "‹  Terug"; font.pixelSize: 40 * page.s; font.bold: true; color: page.ink }
            TapHandler { id: backTap; gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: page.back() }
        }
        Text {
            Layout.fillWidth: true
            text: "Mijn week"
            font.pixelSize: 64 * page.s; font.bold: true; color: page.ink
        }
    }

    // ---------- Zeven dagen naast elkaar ----------
    Row {
        id: cols
        anchors { left: parent.left; right: parent.right; top: top.bottom; bottom: parent.bottom; margins: 32 * page.s; topMargin: 20 * page.s }
        spacing: 14 * page.s
        Repeater {
            model: page.days
            delegate: Rectangle {
                id: day
                required property var modelData
                required property int index
                readonly property bool today: index === 0
                readonly property date d: new Date(modelData.date + "T12:00:00")
                readonly property var items: modelData.items || []
                readonly property var feest: modelData.feest || []
                width: (cols.width - 6 * cols.spacing) / 7
                height: cols.height
                radius: 22 * page.s
                color: page.contrast ? "#000000" : page.glass ? Qt.rgba(1, 1, 1, today ? home.glassAlpha + 0.08 : home.glassAlpha)
                                                                 : today ? "#FFFFFF" : page.cardBg
                border.color: today ? (page.contrast ? "#FFE14D" : page.accent) : (page.contrast ? "#FFFFFF" : page.lineColor)
                border.width: today ? 6 * page.s : 2

                // Dagnaam
                Rectangle {
                    id: head
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: day.border.width }
                    height: 104 * page.s
                    radius: 18 * page.s
                    color: day.today ? (page.contrast ? "#FFE14D" : page.accent) : (page.contrast ? "#000000" : page.glass ? "#1AFFFFFF" : "#EEF1F5")
                    Column {
                        anchors.centerIn: parent
                        width: parent.width - 12 * page.s
                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: day.today ? "Vandaag" : day.index === 1 ? "Morgen" : day.d.toLocaleDateString(Qt.locale("nl_NL"), "dddd")
                            font.pixelSize: 36 * page.f; font.bold: true; font.capitalization: Font.Capitalize
                            fontSizeMode: Text.HorizontalFit; minimumPixelSize: 26 * page.s
                            color: day.today ? (page.contrast ? "#000000" : "#FFFFFF") : page.ink
                        }
                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: day.d.toLocaleDateString(Qt.locale("nl_NL"), day.index <= 1 ? "ddd d MMM" : "d MMMM")
                            font.pixelSize: 28 * page.f
                            fontSizeMode: Text.HorizontalFit; minimumPixelSize: 22 * page.s
                            color: day.today ? (page.contrast ? "#000000" : "#F0FFFFFF") : page.soft
                        }
                    }
                }

                // Feest, activiteiten: alles past in de kolom (geen scrollen)
                Column {
                    id: body
                    anchors { left: parent.left; right: parent.right; top: head.bottom; bottom: foot.top; margins: 10 * page.s }
                    spacing: 6 * page.s
                    readonly property real feestHeight: feestCol.height + (day.feest.length ? spacing : 0)
                    readonly property real rowHeight: day.items.length === 0 ? 0
                        : Math.min(96 * page.s, (height - feestHeight - (day.items.length - 1) * spacing) / day.items.length)

                    Column {
                        id: feestCol
                        width: body.width
                        Repeater {
                            model: day.feest
                            delegate: Row {
                                required property string modelData
                                readonly property int cut: modelData.indexOf(" ")
                                width: feestCol.width
                                spacing: 6 * page.s
                                bottomPadding: 4 * page.s
                                Text { text: modelData.substring(0, cut); font.family: page.emojiFont; font.pixelSize: 28 * page.s }
                                Text {
                                    width: parent.width - 44 * page.s
                                    text: modelData.substring(cut + 1)
                                    font.pixelSize: 26 * page.f; font.bold: true; color: page.contrast ? "#FFE14D" : page.glass ? "#FF8A80" : "#B03A2E"
                                    wrapMode: Text.WordWrap; maximumLineCount: 2
                                    fontSizeMode: Text.HorizontalFit; minimumPixelSize: 18 * page.s
                                }
                            }
                        }
                    }

                    Repeater {
                        model: day.items
                        delegate: Rectangle {
                            id: row
                            required property var modelData
                            readonly property bool isNow: modelData.state === "now"
                            readonly property bool isPast: modelData.state === "past"
                            readonly property real h: body.rowHeight
                            width: body.width
                            height: h
                            radius: Math.min(14 * page.s, h / 3)
                            color: page.contrast ? "#000000" : isNow ? home.tone(modelData.color || "#DDE3EA") : "transparent"
                            border.color: page.contrast ? (isNow ? "#FFE14D" : "#666666") : "transparent"
                            border.width: page.contrast ? 2 : 0
                            opacity: isPast ? 0.45 : 1
                            // Zachte kleur van de activiteit
                            Rectangle {
                                anchors.fill: parent; radius: parent.radius
                                visible: !page.contrast && !row.isNow
                                color: modelData.color || "#DDE3EA"; opacity: page.glass ? 0.36 : 0.26
                            }
                            // Links: pictogram met de tijd eronder
                            Column {
                                id: ic
                                anchors { left: parent.left; leftMargin: 4 * page.s; verticalCenter: parent.verticalCenter }
                                width: 64 * page.s
                                readonly property real iconSize: Math.max(24 * page.s, Math.min(48 * page.s, row.h - timeText.height - 8 * page.s))
                                Item {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: ic.iconSize; height: width
                                    Image {
                                        anchors.fill: parent
                                        visible: !!modelData.imageUrl
                                        source: modelData.imageUrl || ""
                                        fillMode: Image.PreserveAspectFit
                                        sourceSize.width: 128
                                        asynchronous: true
                                    }
                                    Text {
                                        anchors.centerIn: parent
                                        visible: !modelData.imageUrl
                                        text: modelData.icon || ""
                                        font.family: page.emojiFont
                                        font.pixelSize: ic.iconSize * 0.8
                                    }
                                }
                                Text {
                                    id: timeText
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: modelData.start || ""
                                    font.pixelSize: 20 * page.f; font.bold: row.isNow
                                    color: row.isNow && !page.contrast ? "#3A4560" : page.soft
                                }
                            }
                            // Rechts: de hele titel, zo nodig op twee regels en iets kleiner (niet afkappen)
                            Text {
                                anchors { left: ic.right; right: parent.right; leftMargin: 4 * page.s; rightMargin: 4 * page.s; verticalCenter: parent.verticalCenter }
                                height: row.h - 4 * page.s
                                text: modelData.title || ""
                                font.pixelSize: Math.min(28 * page.f, row.h * 0.42); font.bold: true
                                color: row.isNow && !page.contrast ? "#1F2A44" : page.ink
                                font.strikeout: row.isPast
                                wrapMode: Text.WordWrap
                                maximumLineCount: row.h >= 100 * page.s ? 3 : 2
                                fontSizeMode: Text.Fit; minimumPixelSize: 16 * page.s
                                verticalAlignment: Text.AlignVCenter
                                elide: Text.ElideRight
                            }
                            TapHandler {
                                gesturePolicy: TapHandler.ReleaseWithinBounds
                                enabled: home.tapSpeak
                                onTapped: speaker.say((day.today ? "Vandaag" : day.index === 1 ? "Morgen" : day.d.toLocaleDateString(Qt.locale("nl_NL"), "dddd"))
                                                      + " om " + modelData.start + ": " + modelData.title)
                            }
                        }
                    }
                }

                Text {
                    anchors { left: body.left; right: body.right; top: body.top; topMargin: body.feestHeight + 20 * page.s }
                    visible: day.items.length === 0
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: "Niets gepland"
                    font.pixelSize: 26 * page.f; color: page.soft
                }

                // Eten van die dag
                Rectangle {
                    id: foot
                    visible: day.modelData.dish !== ""
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 10 * page.s }
                    height: visible ? Math.max(64 * page.s, dish.implicitHeight + 16 * page.s) : 0
                    radius: 14 * page.s
                    color: page.contrast ? "#000000" : page.glass ? "#33FFD970" : "#FFF4CC"
                    border.color: page.contrast ? "#FFFFFF" : "transparent"; border.width: page.contrast ? 2 : 0
                    Text {
                        id: dishIcon
                        anchors { left: parent.left; verticalCenter: parent.verticalCenter; leftMargin: 8 * page.s }
                        text: "🍽️"
                        font.family: page.emojiFont
                        font.pixelSize: 28 * page.s
                    }
                    Text {
                        id: dish
                        anchors { left: dishIcon.right; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 6 * page.s; rightMargin: 8 * page.s }
                        text: day.modelData.dish
                        font.pixelSize: 26 * page.f; font.bold: true; color: page.ink
                        wrapMode: Text.WordWrap; maximumLineCount: 2
                        fontSizeMode: Text.HorizontalFit; minimumPixelSize: 18 * page.s
                    }
                }
            }
        }
    }

    Component.onCompleted: console.info("Week screen opened: " + days.length + " days, fits " + fits() + ", today " + (days.length ? days[0].items.length : 0) + " items")   // aantal vandaag hangt af van de weekdag: niet in de rooktest
    // Rooktest: past alles zonder scrollen?
    function fits() {
        for (let i = 0; i < days.length; ++i) {
            const n = (days[i].items || []).length
            if (n > 0 && n * 18 * s > cols.height) return false
        }
        return true
    }
}
