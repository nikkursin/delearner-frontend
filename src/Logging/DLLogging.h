#ifndef DLLOGGING_H
#define DLLOGGING_H

#include <QLoggingCategory>
#include <QString>

class QByteArray;
class QNetworkReply;
class QNetworkRequest;
class QUrl;

Q_DECLARE_LOGGING_CATEGORY(dlApp)
Q_DECLARE_LOGGING_CATEGORY(dlDb)
Q_DECLARE_LOGGING_CATEGORY(dlRepo)
Q_DECLARE_LOGGING_CATEGORY(dlService)
Q_DECLARE_LOGGING_CATEGORY(dlQuiz)
Q_DECLARE_LOGGING_CATEGORY(dlAuth)
Q_DECLARE_LOGGING_CATEGORY(dlNetwork)
Q_DECLARE_LOGGING_CATEGORY(dlSync)

namespace DLDiagnostics {
void configureMessagePattern();
QString sanitizedApiOrigin(const QUrl& url);
QString attachRequestId(QNetworkRequest* request);
QString requestId(const QNetworkRequest& request);
QString requestId(const QNetworkReply* reply);
void markRequestStarted(QNetworkReply* reply);
qint64 requestDurationMs(const QNetworkReply* reply);
QString backendErrorCode(const QByteArray& body);
}

#endif // DLLOGGING_H
