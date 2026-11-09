#include "DLLogging.h"

#include <QByteArray>
#include <QDateTime>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QRegularExpression>
#include <QUrl>
#include <QUuid>
#include <QtLogging>

Q_LOGGING_CATEGORY(dlApp, "delearner.app")
Q_LOGGING_CATEGORY(dlDb, "delearner.db")
Q_LOGGING_CATEGORY(dlRepo, "delearner.repo")
Q_LOGGING_CATEGORY(dlService, "delearner.service")
Q_LOGGING_CATEGORY(dlQuiz, "delearner.quiz")
Q_LOGGING_CATEGORY(dlAuth, "delearner.auth")
Q_LOGGING_CATEGORY(dlNetwork, "delearner.network")
Q_LOGGING_CATEGORY(dlSync, "delearner.sync")

namespace {
constexpr auto requestStartedProperty = "delearnerRequestStartedAtMs";
}

void DLDiagnostics::configureMessagePattern()
{
    const QString configured = QString::fromUtf8(qgetenv("DELEARNER_MESSAGE_PATTERN")).trimmed();
    qSetMessagePattern(configured.isEmpty()
                           ? QStringLiteral("%{time yyyy-MM-ddTHH:mm:ss.zzzZ} %{type} %{category} %{file}:%{line} %{message}")
                           : configured);
}

QString DLDiagnostics::sanitizedApiOrigin(const QUrl& url)
{
    QUrl sanitized;
    sanitized.setScheme(url.scheme());
    sanitized.setHost(url.host());
    sanitized.setPort(url.port());
    return sanitized.toString(QUrl::RemoveUserInfo | QUrl::RemovePath | QUrl::RemoveQuery | QUrl::RemoveFragment);
}

QString DLDiagnostics::attachRequestId(QNetworkRequest* request)
{
    if (!request) {
        return {};
    }

    const QString requestId = QUuid::createUuid().toString(QUuid::WithoutBraces);
    request->setRawHeader("X-Request-ID", requestId.toUtf8());
    return requestId;
}

QString DLDiagnostics::requestId(const QNetworkRequest& request)
{
    return QString::fromUtf8(request.rawHeader("X-Request-ID"));
}

QString DLDiagnostics::requestId(const QNetworkReply* reply)
{
    return reply ? requestId(reply->request()) : QString();
}

void DLDiagnostics::markRequestStarted(QNetworkReply* reply)
{
    if (reply) {
        reply->setProperty(requestStartedProperty, QDateTime::currentMSecsSinceEpoch());
    }
}

qint64 DLDiagnostics::requestDurationMs(const QNetworkReply* reply)
{
    if (!reply) {
        return 0;
    }

    const qint64 startedAt = reply->property(requestStartedProperty).toLongLong();
    return startedAt > 0 ? qMax<qint64>(0, QDateTime::currentMSecsSinceEpoch() - startedAt) : 0;
}

QString DLDiagnostics::backendErrorCode(const QByteArray& body)
{
    const QJsonDocument document = QJsonDocument::fromJson(body);
    if (!document.isObject()) {
        return {};
    }

    const QString code = document.object().value(QStringLiteral("error")).toString().trimmed();
    static const QRegularExpression safeCode(QStringLiteral("^[A-Za-z0-9_.-]{1,64}$"));
    return safeCode.match(code).hasMatch() ? code : QString();
}
