// Foto's in plaats van iconen (schakelaar "photoIcons"): bij elk woord (activiteit, eten, weer, seizoen)
// zoekt de kiosk één passende foto op Unsplash en bewaart die. Zo blijft een activiteit steeds dezelfde foto houden.
// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once

#include <QDateTime>
#include <QJsonArray>
#include <QJsonObject>
#include <QNetworkAccessManager>
#include <QObject>
#include <QStringList>
#include <QTimer>
#include <QVariantMap>

class Agenda;

class PhotoIcons : public QObject
{
    Q_OBJECT
    Q_PROPERTY(int revision READ revision NOTIFY changed)
    Q_PROPERTY(bool enabled READ enabled NOTIFY changed)

public:
    explicit PhotoIcons(Agenda *agenda, QObject *parent = nullptr);

    int revision() const { return m_revision; }
    bool enabled() const { return m_enabled; }

    // Adres van de foto bij dit woord ("" als er (nog) geen is). Zonder foto: ophalen in de wachtrij.
    // query: zoekwoord voor Unsplash als het woord nog niet bekend is (bijvoorbeeld "bewolkt lucht").
    Q_INVOKABLE QString url(const QString &word, const QString &query = QString());
    // Fotograaf en links bij het woord: {credit, creditUrl, photoUrl}
    Q_INVOKABLE QVariantMap info(const QString &word) const;
    Q_INVOKABLE void setTestPhoto(const QString &word, const QString &file);   // rooktest

    // Beheer
    QJsonArray list() const;
    void setQuery(const QString &word, const QString &query);   // ander zoekwoord: nieuwe foto
    void next(const QString &word);                              // volgende foto bij hetzelfde zoekwoord
    void remove(const QString &word);
    void clearAll();

    static QString keyOf(const QString &word);

Q_SIGNALS:
    void changed();

private:
    void settingsChanged();
    void load();
    void save() const;
    void queue(const QString &key);
    void fetchNext();
    QString unsplashKey() const;
    QString file() const;

    Agenda *m_agenda;
    QNetworkAccessManager m_network;
    QJsonObject m_photos;        // sleutel -> {word, query, index, file, credit, creditUrl, photoUrl}
    QStringList m_queue;
    QTimer m_timer;
    QDateTime m_pauseUntil;      // na "te veel verzoeken" even wachten
    bool m_busy = false;
    bool m_enabled = false;
    int m_revision = 0;
};
