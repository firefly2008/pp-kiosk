// Berichtenbord: de begeleiding stuurt via de beheerpagina een kort bericht naar het scherm,
// en de praatkaart op het scherm kan een melding terugsturen ("Ik heb pijn").
// Zo'n melding gaat (als dat is ingesteld) ook als pushbericht naar de telefoon van de
// begeleiding via ntfy (gratis app). Met "Ik kom eraan" in dat bericht of op de beheerpagina
// ziet de cliënt op het scherm dat de melding gezien is.
// Bewaard in %LOCALAPPDATA%\PPKiosk\berichten.json (de laatste 60).
// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once

#include <QJsonArray>
#include <QJsonObject>
#include <QNetworkAccessManager>
#include <QObject>
#include <QVariantMap>
#include <functional>

class MessageBoard : public QObject
{
    Q_OBJECT
    // Het oudste nog niet gelezen bericht voor het scherm (leeg: niets)
    Q_PROPERTY(QVariantMap current READ current NOTIFY changed)
    // De laatste melding van de praatkaart: id, text, status (sending, sent, failed, local), seen, seenBy
    Q_PROPERTY(QVariantMap lastAlert READ lastAlert NOTIFY changed)
    // Is er een telefoonmelding (ntfy) ingesteld?
    Q_PROPERTY(bool pushReady READ pushReady NOTIFY changed)

public:
    explicit MessageBoard(QObject *parent = nullptr);

    QVariantMap current() const;
    QVariantMap lastAlert() const;
    QJsonArray list() const;   // zonder de sleutels van de meldingen
    // Van de beheerpagina naar het scherm
    Q_INVOKABLE QJsonObject post(const QString &text, const QString &from);
    void clear();

    Q_INVOKABLE void markRead(const QString &id);
    // Van het scherm naar de begeleiding (praatkaart). urgent: hoogste prioriteit op de telefoon
    Q_INVOKABLE QString alert(const QString &text, bool urgent = false);
    // "Ik kom eraan": vanaf de beheerpagina (ingelogd) of vanuit het pushbericht (met de sleutel van die melding)
    Q_INVOKABLE bool ack(const QString &id, const QString &by);
    bool ackWithToken(const QString &id, const QString &token);
    int openAlerts() const;

    // Telefoonmelding via ntfy: adres van het onderwerp, bijvoorbeeld https://ntfy.sh/zorg-de-linde-x7k2
    static QString pushUrl();
    static bool validPushUrl(const QString &url);
    static void setPushUrl(const QString &url);
    bool pushReady() const { return !pushUrl().isEmpty(); }
    Q_INVOKABLE void sendTest();
    // Adres van de beheerpagina (http://192.168.1.20:8642), voor de knoppen in het pushbericht
    void setAddressProvider(std::function<QString()> f) { m_address = std::move(f); }

Q_SIGNALS:
    void changed();
    void arrived();   // nieuw bericht voor het scherm
    void acked(const QString &text, const QString &by);   // begeleiding heeft de melding gezien
    void testResult(bool ok, const QString &message);

private:
    void save() const;
    void push(const QJsonObject &alert, bool urgent);
    void setStatus(const QString &id, const QString &status);
    QJsonArray m_items;
    QNetworkAccessManager m_net;
    std::function<QString()> m_address;
};
