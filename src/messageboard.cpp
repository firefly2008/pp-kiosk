// SPDX-License-Identifier: GPL-2.0-or-later
#include "messageboard.h"
#include "paths.h"

#include <QDateTime>
#include <QDebug>
#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkReply>
#include <QRegularExpression>
#include <QNetworkRequest>
#include <QRandomGenerator>
#include <QSaveFile>
#include <QSettings>
#include <QUrl>

namespace {
QString fileName() { return appDataDir() + QStringLiteral("/berichten.json"); }
QString newId() { return QString::number(QDateTime::currentMSecsSinceEpoch(), 36) + QString::number(QRandomGenerator::global()->bounded(1296), 36); }
QString newToken()
{
    QByteArray raw(16, Qt::Uninitialized);
    QRandomGenerator::system()->fillRange(reinterpret_cast<quint32 *>(raw.data()), raw.size() / 4);
    return QString::fromLatin1(raw.toHex());
}
bool sameToken(const QString &a, const QString &b)
{
    if (a.size() != b.size() || a.isEmpty()) {
        return false;
    }
    int diff = 0;
    for (int i = 0; i < a.size(); ++i) {
        diff |= a.at(i).unicode() ^ b.at(i).unicode();
    }
    return diff == 0;
}
}

MessageBoard::MessageBoard(QObject *parent)
    : QObject(parent)
{
    QFile f(fileName());
    if (f.open(QIODevice::ReadOnly)) {
        m_items = QJsonDocument::fromJson(f.readAll()).array();
    }
}

QVariantMap MessageBoard::current() const
{
    for (const QJsonValue &v : m_items) {
        const QJsonObject o = v.toObject();
        if (o.value(QStringLiteral("kind")).toString() == QLatin1String("screen") && !o.value(QStringLiteral("read")).toBool()) {
            return o.toVariantMap();
        }
    }
    return {};
}

QVariantMap MessageBoard::lastAlert() const
{
    for (qsizetype i = m_items.size() - 1; i >= 0; --i) {
        QJsonObject o = m_items.at(i).toObject();
        if (o.value(QStringLiteral("kind")).toString() == QLatin1String("alert")) {
            o.remove(QStringLiteral("token"));
            return o.toVariantMap();
        }
    }
    return {};
}

QJsonArray MessageBoard::list() const
{
    QJsonArray out;
    for (const QJsonValue &v : m_items) {
        QJsonObject o = v.toObject();
        o.remove(QStringLiteral("token"));
        out.append(o);
    }
    return out;
}

int MessageBoard::openAlerts() const
{
    int n = 0;
    for (const QJsonValue &v : m_items) {
        const QJsonObject o = v.toObject();
        if (o.value(QStringLiteral("kind")).toString() == QLatin1String("alert") && o.value(QStringLiteral("seenAt")).toString().isEmpty()) {
            ++n;
        }
    }
    return n;
}

QJsonObject MessageBoard::post(const QString &text, const QString &from)
{
    const QJsonObject o{
        {QStringLiteral("id"), newId()},
        {QStringLiteral("kind"), QStringLiteral("screen")},
        {QStringLiteral("text"), text.trimmed().left(300)},
        {QStringLiteral("from"), from.trimmed().left(40)},
        {QStringLiteral("time"), QDateTime::currentDateTime().toString(Qt::ISODate)},
        {QStringLiteral("read"), false},
    };
    m_items.append(o);
    while (m_items.size() > 60) {
        m_items.removeFirst();
    }
    save();
    qInfo() << "Board: message for the screen";
    Q_EMIT changed();
    Q_EMIT arrived();
    return o;
}

void MessageBoard::clear()
{
    m_items = {};
    save();
    Q_EMIT changed();
}

void MessageBoard::markRead(const QString &id)
{
    for (int i = 0; i < m_items.size(); ++i) {
        QJsonObject o = m_items.at(i).toObject();
        if (o.value(QStringLiteral("id")).toString() == id && !o.value(QStringLiteral("read")).toBool()) {
            o.insert(QStringLiteral("read"), true);
            o.insert(QStringLiteral("readAt"), QDateTime::currentDateTime().toString(Qt::ISODate));
            m_items.replace(i, o);
            save();
            qInfo() << "Board: read";
            Q_EMIT changed();
            return;
        }
    }
}

QString MessageBoard::alert(const QString &text, bool urgent)
{
    const bool remote = pushReady();
    const QJsonObject o{
        {QStringLiteral("id"), newId()},
        {QStringLiteral("kind"), QStringLiteral("alert")},
        {QStringLiteral("text"), text.trimmed().left(120)},
        {QStringLiteral("time"), QDateTime::currentDateTime().toString(Qt::ISODate)},
        {QStringLiteral("urgent"), urgent},
        {QStringLiteral("status"), remote ? QStringLiteral("sending") : QStringLiteral("local")},
        {QStringLiteral("token"), newToken()},
    };
    m_items.append(o);
    while (m_items.size() > 60) {
        m_items.removeFirst();
    }
    save();
    qInfo().noquote() << "Board: alert from the screen:" << text << (remote ? "(push)" : "(admin page only)");
    Q_EMIT changed();
    if (remote) {
        push(o, urgent);
    }
    return o.value(QStringLiteral("id")).toString();
}

bool MessageBoard::ack(const QString &id, const QString &by)
{
    for (int i = 0; i < m_items.size(); ++i) {
        QJsonObject o = m_items.at(i).toObject();
        if (o.value(QStringLiteral("id")).toString() != id || o.value(QStringLiteral("kind")).toString() != QLatin1String("alert")) {
            continue;
        }
        if (!o.value(QStringLiteral("seenAt")).toString().isEmpty()) {
            return true;
        }
        const QString name = by.trimmed().left(40);
        o.insert(QStringLiteral("seenAt"), QDateTime::currentDateTime().toString(Qt::ISODate));
        o.insert(QStringLiteral("seenBy"), name);
        m_items.replace(i, o);
        save();
        qInfo() << "Board: alert seen";
        Q_EMIT changed();
        Q_EMIT acked(o.value(QStringLiteral("text")).toString(), name);
        return true;
    }
    return false;
}

bool MessageBoard::ackWithToken(const QString &id, const QString &token)
{
    for (const QJsonValue &v : std::as_const(m_items)) {
        const QJsonObject o = v.toObject();
        if (o.value(QStringLiteral("id")).toString() == id) {
            return sameToken(o.value(QStringLiteral("token")).toString(), token) && ack(id, QString());
        }
    }
    return false;
}

QString MessageBoard::pushUrl()
{
    return QSettings(appSettingsFile(), QSettings::IniFormat).value(QStringLiteral("alert/ntfy")).toString();
}

bool MessageBoard::validPushUrl(const QString &url)
{
    const QUrl u(url);
    const QString topic = u.path().section(QLatin1Char('/'), -1);
    static const QRegularExpression topicRe(QStringLiteral("^[A-Za-z0-9_-]{6,64}$"));
    return u.isValid() && (u.scheme() == QLatin1String("https") || u.scheme() == QLatin1String("http")) && !u.host().isEmpty()
           && u.query().isEmpty() && topicRe.match(topic).hasMatch();
}

void MessageBoard::setPushUrl(const QString &url)
{
    QSettings(appSettingsFile(), QSettings::IniFormat).setValue(QStringLiteral("alert/ntfy"), url);
}

void MessageBoard::setStatus(const QString &id, const QString &status)
{
    for (int i = 0; i < m_items.size(); ++i) {
        QJsonObject o = m_items.at(i).toObject();
        if (o.value(QStringLiteral("id")).toString() == id) {
            o.insert(QStringLiteral("status"), status);
            m_items.replace(i, o);
            save();
            Q_EMIT changed();
            return;
        }
    }
}

// ntfy: JSON naar de server, met het onderwerp (laatste stuk van het adres) in het bericht
void MessageBoard::push(const QJsonObject &alert, bool urgent)
{
    const QUrl topicUrl(pushUrl());
    if (!validPushUrl(topicUrl.toString())) {
        if (!alert.isEmpty()) {
            setStatus(alert.value(QStringLiteral("id")).toString(), QStringLiteral("failed"));
        }
        return;
    }
    const QString topic = topicUrl.path().section(QLatin1Char('/'), -1);
    QUrl server = topicUrl;
    server.setPath(topicUrl.path().section(QLatin1Char('/'), 0, -2) + QLatin1Char('/'));
    const bool test = alert.isEmpty();
    const QString id = alert.value(QStringLiteral("id")).toString();
    QJsonObject msg{
        {QStringLiteral("topic"), topic},
        {QStringLiteral("title"), test ? QStringLiteral("PP Kiosk: test") : QStringLiteral("PP Kiosk: melding van het scherm")},
        {QStringLiteral("message"), test ? QStringLiteral("Dit is een test. Meldingen van de praatkaart komen zo binnen.") : alert.value(QStringLiteral("text")).toString()},
        {QStringLiteral("priority"), test ? 3 : urgent ? 5 : 4},
        {QStringLiteral("tags"), QJsonArray{test ? QStringLiteral("white_check_mark") : urgent ? QStringLiteral("rotating_light") : QStringLiteral("bell")}},
    };
    const QString base = m_address ? m_address() : QString();
    if (!test && !base.isEmpty()) {
        msg.insert(QStringLiteral("click"), base + QStringLiteral("/#board"));
        msg.insert(QStringLiteral("actions"), QJsonArray{QJsonObject{
            {QStringLiteral("action"), QStringLiteral("http")},
            {QStringLiteral("label"), QStringLiteral("Ik kom eraan")},
            {QStringLiteral("url"), QStringLiteral("%1/api/ack?id=%2&t=%3").arg(base, id, alert.value(QStringLiteral("token")).toString())},
            {QStringLiteral("method"), QStringLiteral("POST")},
            {QStringLiteral("clear"), true},
        }});
    }
    QNetworkRequest req(server);
    req.setHeader(QNetworkRequest::ContentTypeHeader, QStringLiteral("application/json"));
    req.setTransferTimeout(15000);
    QNetworkReply *reply = m_net.post(req, QJsonDocument(msg).toJson(QJsonDocument::Compact));
    connect(reply, &QNetworkReply::finished, this, [this, reply, id, test] {
        reply->deleteLater();
        const int status = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
        const bool ok = reply->error() == QNetworkReply::NoError && status >= 200 && status < 300;
        qInfo() << "Board: push" << (ok ? "sent" : "failed") << status << reply->errorString();
        if (test) {
            Q_EMIT testResult(ok, ok ? QStringLiteral("Verstuurd. Kijk op de telefoon.") : QStringLiteral("Versturen lukt niet (%1). Klopt het adres en is er internet?").arg(status ? QString::number(status) : reply->errorString()));
        } else {
            setStatus(id, ok ? QStringLiteral("sent") : QStringLiteral("failed"));
        }
    });
}

void MessageBoard::sendTest()
{
    push(QJsonObject(), false);
}

void MessageBoard::save() const
{
    QSaveFile f(fileName());
    if (f.open(QIODevice::WriteOnly)) {
        f.write(QJsonDocument(m_items).toJson(QJsonDocument::Compact));
        f.commit();
    }
}
