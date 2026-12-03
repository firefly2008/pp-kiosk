// SPDX-License-Identifier: GPL-2.0-or-later
#include "photoicons.h"
#include "agenda.h"
#include "paths.h"

#include <QCryptographicHash>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QImage>
#include <QJsonDocument>
#include <QNetworkReply>
#include <QRegularExpression>
#include <QSettings>
#include <QUrl>
#include <QUrlQuery>

namespace {
QNetworkRequest request(const QUrl &url, const QString &key)
{
    QNetworkRequest req(url);
    req.setRawHeader("Accept-Version", "v1");
    if (!key.isEmpty()) {
        req.setRawHeader("Authorization", "Client-ID " + key.toLatin1());
    }
    req.setHeader(QNetworkRequest::UserAgentHeader, QStringLiteral("PPKiosk"));
    req.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::NoLessSafeRedirectPolicy);
    req.setTransferTimeout(20000);
    return req;
}
const QString ref = QStringLiteral("utm_source=pp_kiosk&utm_medium=referral");
}

PhotoIcons::PhotoIcons(Agenda *agenda, QObject *parent)
    : QObject(parent)
    , m_agenda(agenda)
{
    load();
    // Rustig ophalen: Unsplash staat (gratis) 50 verzoeken per uur toe, elke foto kost er 2
    m_timer.setInterval(6000);
    connect(&m_timer, &QTimer::timeout, this, &PhotoIcons::fetchNext);
    connect(m_agenda, &Agenda::changed, this, &PhotoIcons::settingsChanged);
    settingsChanged();
}

QString PhotoIcons::file() const
{
    return appDataDir() + QStringLiteral("/photo-icons.json");
}

QString PhotoIcons::keyOf(const QString &word)
{
    static const QRegularExpression spaces(QStringLiteral("\\s+"));
    return word.toLower().replace(spaces, QStringLiteral(" ")).trimmed().left(60);
}

QString PhotoIcons::unsplashKey() const
{
    return QSettings(appSettingsFile(), QSettings::IniFormat).value(QStringLiteral("unsplash/key")).toString();
}

void PhotoIcons::load()
{
    QFile f(file());
    if (f.open(QIODevice::ReadOnly)) {
        m_photos = QJsonDocument::fromJson(f.readAll()).object();
    }
}

void PhotoIcons::save() const
{
    QDir().mkpath(appDataDir());
    QFile f(file());
    if (f.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        f.write(QJsonDocument(m_photos).toJson(QJsonDocument::Compact));
    }
}

void PhotoIcons::settingsChanged()
{
    const QVariantMap cfg = m_agenda->settings();
    const bool on = cfg.value(QStringLiteral("photoIcons")).toBool() && !cfg.value(QStringLiteral("offline")).toBool();
    if (on != m_enabled) {
        m_enabled = on;
        ++m_revision;
        Q_EMIT changed();
    }
    if (m_enabled && !m_queue.isEmpty() && !m_timer.isActive()) {
        m_timer.start();
    }
}

QString PhotoIcons::url(const QString &word, const QString &query)
{
    const QString key = keyOf(word);
    if (!m_enabled || key.isEmpty()) {
        return QString();
    }
    const QJsonObject o = m_photos.value(key).toObject();
    const QString name = o.value(QStringLiteral("file")).toString();
    const QString path = m_agenda->pictoDir() + QLatin1Char('/') + name;
    if (!name.isEmpty() && QFileInfo(path).isFile()) {
        return QUrl::fromLocalFile(path).toString();
    }
    if (!o.contains(QStringLiteral("query"))) {
        QJsonObject n{{QStringLiteral("word"), word.trimmed().left(60)},
                      {QStringLiteral("query"), (query.isEmpty() ? word : query).trimmed().left(80)}, {QStringLiteral("index"), 0}};
        m_photos.insert(key, n);
    }
    if (!o.value(QStringLiteral("none")).toBool()) {   // "niets gevonden": niet steeds opnieuw vragen
        queue(key);
    }
    return QString();
}

QVariantMap PhotoIcons::info(const QString &word) const
{
    const QJsonObject o = m_photos.value(keyOf(word)).toObject();
    return QVariantMap{{QStringLiteral("credit"), o.value(QStringLiteral("credit")).toString()},
                       {QStringLiteral("creditUrl"), o.value(QStringLiteral("creditUrl")).toString()},
                       {QStringLiteral("photoUrl"), o.value(QStringLiteral("photoUrl")).toString()}};
}

void PhotoIcons::setTestPhoto(const QString &word, const QString &name)
{
    m_photos.insert(keyOf(word), QJsonObject{{QStringLiteral("word"), word}, {QStringLiteral("query"), word}, {QStringLiteral("index"), 0},
                                            {QStringLiteral("file"), QFileInfo(name).fileName()}, {QStringLiteral("credit"), QStringLiteral("Test Fotograaf")},
                                            {QStringLiteral("creditUrl"), QStringLiteral("https://unsplash.com/@test")},
                                            {QStringLiteral("photoUrl"), QStringLiteral("https://unsplash.com/photos/test")}});
    ++m_revision;
    Q_EMIT changed();
}

void PhotoIcons::queue(const QString &key)
{
    if (m_queue.contains(key)) {
        return;
    }
    m_queue.append(key);
    if (m_enabled && !m_timer.isActive()) {
        m_timer.start();
        QTimer::singleShot(500, this, &PhotoIcons::fetchNext);
    }
}

void PhotoIcons::fetchNext()
{
    if (m_busy) {
        return;
    }
    if (!m_enabled || m_queue.isEmpty()) {
        m_timer.stop();
        return;
    }
    if (m_pauseUntil.isValid() && QDateTime::currentDateTime() < m_pauseUntil) {
        return;
    }
    const QString apiKey = unsplashKey();
    if (apiKey.isEmpty()) {
        qInfo() << "Unsplash: photo icons need a key";
        m_timer.stop();
        return;
    }
    const QString key = m_queue.takeFirst();
    const QJsonObject o = m_photos.value(key).toObject();
    const int index = o.value(QStringLiteral("index")).toInt();
    QUrl url(QStringLiteral("https://api.unsplash.com/search/photos"));
    QUrlQuery uq;
    uq.addQueryItem(QStringLiteral("query"), o.value(QStringLiteral("query")).toString());
    uq.addQueryItem(QStringLiteral("lang"), QStringLiteral("nl"));
    uq.addQueryItem(QStringLiteral("per_page"), QStringLiteral("10"));
    uq.addQueryItem(QStringLiteral("page"), QString::number(index / 10 + 1));
    uq.addQueryItem(QStringLiteral("content_filter"), QStringLiteral("high"));
    url.setQuery(uq);
    m_busy = true;
    QNetworkReply *reply = m_network.get(request(url, apiKey));
    connect(reply, &QNetworkReply::finished, this, [this, reply, key, index, apiKey] {
        reply->deleteLater();
        const int status = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
        const QJsonArray results = QJsonDocument::fromJson(reply->readAll()).object().value(QStringLiteral("results")).toArray();
        if (reply->error() != QNetworkReply::NoError) {
            qInfo() << "Unsplash: photo icon search failed" << key << status << reply->errorString();
            m_busy = false;
            if (status == 403 || status == 429) {
                m_pauseUntil = QDateTime::currentDateTime().addSecs(3600);   // te veel verzoeken: een uur wachten
                m_queue.prepend(key);
            }
            return;
        }
        QJsonObject entry = m_photos.value(key).toObject();
        if (results.isEmpty()) {
            qInfo() << "Unsplash: no photo for" << key;
            entry.insert(QStringLiteral("none"), true);
            m_photos.insert(key, entry);
            save();
            m_busy = false;
            return;
        }
        const QJsonObject p = results.at(index % 10 < results.size() ? index % 10 : 0).toObject();
        const QString raw = p.value(QStringLiteral("urls")).toObject().value(QStringLiteral("raw")).toString();
        const QString id = p.value(QStringLiteral("id")).toString();
        const QString ping = p.value(QStringLiteral("links")).toObject().value(QStringLiteral("download_location")).toString();
        if (!ping.isEmpty()) {
            QNetworkReply *r = m_network.get(request(QUrl(ping), apiKey));
            connect(r, &QNetworkReply::finished, r, &QObject::deleteLater);
        }
        const QJsonObject user = p.value(QStringLiteral("user")).toObject();
        entry.insert(QStringLiteral("credit"), user.value(QStringLiteral("name")).toString().left(80));
        entry.insert(QStringLiteral("creditUrl"), user.value(QStringLiteral("links")).toObject().value(QStringLiteral("html")).toString() + QLatin1Char('?') + ref);
        entry.insert(QStringLiteral("photoUrl"), p.value(QStringLiteral("links")).toObject().value(QStringLiteral("html")).toString() + QLatin1Char('?') + ref);
        QNetworkReply *img = m_network.get(request(QUrl(raw + QStringLiteral("&w=400&h=400&fit=crop&q=80&fm=jpg")), QString()));
        connect(img, &QNetworkReply::finished, this, [this, img, key, id, entry]() mutable {
            img->deleteLater();
            m_busy = false;
            QImage image;
            if (img->error() != QNetworkReply::NoError || !image.loadFromData(img->readAll())) {
                qInfo() << "Unsplash: photo icon download failed" << key << img->errorString();
                return;
            }
            const QString dir = m_agenda->pictoDir();
            QDir().mkpath(dir);
            const QString hash = QString::fromLatin1(QCryptographicHash::hash(key.toUtf8(), QCryptographicHash::Md5).toHex().left(8));
            const QString name = QStringLiteral("icoon-%1-%2.jpg").arg(hash, id);
            image.save(dir + QLatin1Char('/') + name, "JPG", 85);
            const QString old = m_photos.value(key).toObject().value(QStringLiteral("file")).toString();
            if (!old.isEmpty() && old != name && old.startsWith(QLatin1String("icoon-"))) {
                QFile::remove(dir + QLatin1Char('/') + old);
            }
            entry.insert(QStringLiteral("file"), name);
            entry.remove(QStringLiteral("none"));
            m_photos.insert(key, entry);
            save();
            ++m_revision;
            qInfo() << "Unsplash: photo icon" << key << name;
            Q_EMIT changed();
        });
    });
}

QJsonArray PhotoIcons::list() const
{
    QJsonArray out;
    for (auto it = m_photos.constBegin(); it != m_photos.constEnd(); ++it) {
        QJsonObject o = it.value().toObject();
        o.insert(QStringLiteral("key"), it.key());
        out.append(o);
    }
    return out;
}

void PhotoIcons::setQuery(const QString &word, const QString &query)
{
    const QString key = keyOf(word);
    QJsonObject o = m_photos.value(key).toObject();
    o.insert(QStringLiteral("word"), o.value(QStringLiteral("word")).toString().isEmpty() ? word : o.value(QStringLiteral("word")).toString());
    o.insert(QStringLiteral("query"), query.trimmed().isEmpty() ? word : query.trimmed().left(80));
    o.insert(QStringLiteral("index"), 0);
    o.remove(QStringLiteral("none"));
    m_photos.insert(key, o);
    save();
    m_queue.removeAll(key);
    m_queue.prepend(key);
    if (m_enabled) {
        m_timer.start();
        QTimer::singleShot(200, this, &PhotoIcons::fetchNext);
    }
}

void PhotoIcons::next(const QString &word)
{
    const QString key = keyOf(word);
    QJsonObject o = m_photos.value(key).toObject();
    if (o.isEmpty()) {
        return;
    }
    o.insert(QStringLiteral("index"), o.value(QStringLiteral("index")).toInt() + 1);
    o.remove(QStringLiteral("none"));
    m_photos.insert(key, o);
    save();
    m_queue.removeAll(key);
    m_queue.prepend(key);
    if (m_enabled) {
        m_timer.start();
        QTimer::singleShot(200, this, &PhotoIcons::fetchNext);
    }
}

void PhotoIcons::remove(const QString &word)
{
    const QString key = keyOf(word);
    const QString name = m_photos.value(key).toObject().value(QStringLiteral("file")).toString();
    if (name.startsWith(QLatin1String("icoon-"))) {
        QFile::remove(m_agenda->pictoDir() + QLatin1Char('/') + name);
    }
    m_photos.remove(key);
    m_queue.removeAll(key);
    save();
    ++m_revision;
    Q_EMIT changed();
}

void PhotoIcons::clearAll()
{
    const QStringList keys = m_photos.keys();
    for (const QString &k : keys) {
        remove(k);
    }
}
