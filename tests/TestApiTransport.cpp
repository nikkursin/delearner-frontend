#include "Auth/DLApiOrigin.h"
#include "Sync/DLSyncRequestBuilder.h"

#include <QCoreApplication>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QSslCertificate>
#include <QSslConfiguration>
#include <QTimer>
#include <QTextStream>

// The Python fixture supplies two TLS listeners and a temporary test trust root.
int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    const auto args = app.arguments();
    if (args.size() == 2 && args.at(1) == "--origin") {
        QTextStream(stdout) << DLApiOrigin::configured().toString();
        return 0;
    }
    if (args.size() != 5)
        return 2;

    const QUrl origin = args.at(1) == "--configured" ? DLApiOrigin::configured() : QUrl(args.at(1));
    DLAuthSession session;
    session.userId = "synthetic-user";
    session.deviceId = "b3ceec6b-ecbd-4b54-9ae5-eacfd0be814a";
    session.priorSuccessfulAuthentication = true;
    session.sessionToken = "synthetic";
    QNetworkRequest request = DLSyncRequestBuilder::jsonRequest(origin, args.at(2), session);
    if (DLApiOrigin::request(origin, "//elsewhere.invalid/").url().isValid())
        return 3;
    if (args.at(3) != "-") {
        auto tls = request.sslConfiguration();
        tls.setCaCertificates(QSslCertificate::fromPath(args.at(3)));
        request.setSslConfiguration(tls);
    }

    QNetworkAccessManager network;
    auto *reply = network.get(request);
    QObject::connect(reply, &QNetworkReply::finished, &app, &QCoreApplication::quit);
    QTimer::singleShot(5000, &app, &QCoreApplication::quit);
    app.exec();

    qInfo() << reply->error() << reply->errorString();
    const auto expected = args.at(4);
    if (expected == "ok")
        return !(reply->isFinished() && reply->error() == QNetworkReply::NoError
                 && reply->readAll() == "ok");
    if (expected == "redirect")
        return reply->error() != QNetworkReply::InsecureRedirectError;
    return reply->error() != QNetworkReply::SslHandshakeFailedError;
}
