// Weer: het weer van nu groot, met vandaag, morgen en overmorgen. Zelfde thema als het startscherm.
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
    signal back()
    readonly property color glassCard: glass ? "#1FFFFFFF" : "#FFFFFF"
    readonly property color glassLine: glass ? "#40FFFFFF" : "#1F000000"
    readonly property string emojiFont: Qt.platform.os === "windows" ? "Segoe UI Emoji" : "Noto Color Emoji"

    Timer { interval: 3 * 60 * 1000; running: true; onTriggered: page.back() }
    GlassBackground { anchors.fill: parent; visible: page.glass }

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
        Text {
            Layout.fillWidth: true
            text: "Het weer" + (weather.place ? " in " + weather.place : "")
            font.pixelSize: 72 * page.s; font.bold: true; color: page.ink
            elide: Text.ElideRight
        }
    }

    Text {
        anchors.centerIn: parent
        visible: !weather.available
        text: "⛅  Het weer is er even niet."
        font.pixelSize: 48 * page.s; color: page.soft
    }

    ColumnLayout {
        visible: weather.available
        anchors { left: parent.left; right: parent.right; top: top.bottom; bottom: parent.bottom; margins: 40 * page.s; topMargin: 24 * page.s }
        spacing: 32 * page.s
        // Nu
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 330 * page.s
            radius: 40 * page.s
            color: page.glassCard; border.color: page.glassLine; border.width: 2
            RowLayout {
                anchors.centerIn: parent
                spacing: 60 * page.s
                Text { text: weather.icon; font.family: page.emojiFont; font.pixelSize: 220 * page.s }
                Column {
                    Text { text: "NU"; font.pixelSize: 40 * page.s; font.bold: true; color: page.accent }
                    Text { text: weather.temperature + "°"; font.pixelSize: 170 * page.s; font.bold: true; color: page.ink }
                    Text { text: weather.text; font.pixelSize: 54 * page.s; color: page.soft2 }
                }
            }
        }
        // Drie dagen
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 32 * page.s
            Repeater {
                model: weather.days
                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 36 * page.s
                    color: page.glassCard; border.color: page.glassLine; border.width: 2
                    Column {
                        anchors.centerIn: parent
                        spacing: 8 * page.s
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.day; font.pixelSize: 54 * page.s; font.bold: true; color: page.ink; font.capitalization: Font.Capitalize }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.icon; font.family: page.emojiFont; font.pixelSize: 120 * page.s }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.text; font.pixelSize: 40 * page.s; color: page.soft2 }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.max + "°  /  " + modelData.min + "°"
                            font.pixelSize: 56 * page.s; font.bold: true; color: page.ink
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "☂ kans op regen " + modelData.rain + "%"
                            font.pixelSize: 34 * page.s; color: modelData.rain >= 50 ? (page.glass ? "#8FC8FF" : "#1F6FB2") : page.soft
                        }
                    }
                }
            }
        }
    }
    Component.onCompleted: console.info("Weather page opened: " + (weather.available ? "yes" : "no") + ", days " + weather.days.length)
}
