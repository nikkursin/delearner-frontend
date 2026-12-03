#include <QtTest>

#include <QFile>
#include <QHostAddress>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QTcpServer>
#include <QTcpSocket>
#include <QTemporaryDir>

#include <functional>
#include <memory>

#include "Auth/DLClientAuthService.h"
#include "Auth/DLRegistrationValidator.h"

namespace {
QByteArray readHttpRequest(QTcpSocket* socket)
{
    QByteArray request;
    int contentLength = 0;
    qsizetype headerEnd = -1;

    for (int attempt = 0; attempt < 100; ++attempt) {
        if (socket->bytesAvailable() == 0) {
            // The in-process client also needs this thread to dispatch network events.
            QTest::qWait(20);
        }
        request.append(socket->readAll());
        headerEnd = request.indexOf("\r\n\r\n");
        if (headerEnd >= 0 && contentLength == 0) {
            const QList<QByteArray> headerLines = request.left(headerEnd).split('\n');
            for (QByteArray line : headerLines) {
                line = line.trimmed();
                if (line.toLower().startsWith("content-length:")) {
                    contentLength = line.mid(QByteArray("content-length:").size()).trimmed().toInt();
                    break;
                }
            }
        }
        if (headerEnd >= 0 && request.size() >= headerEnd + 4 + contentLength) {
            return request;
        }
    }
    return request;
}

QJsonObject requestBody(const QByteArray& request)
{
    const qsizetype headerEnd = request.indexOf("\r\n\r\n");
    return headerEnd >= 0
        ? QJsonDocument::fromJson(request.mid(headerEnd + 4)).object()
        : QJsonObject();
}

void writeErrorResponse(QTcpSocket* socket, const QString& code)
{
    const QByteArray body = QJsonDocument(QJsonObject{
        {QStringLiteral("error"), code},
        {QStringLiteral("message"), QStringLiteral("Safe validation failure.")},
    }).toJson(QJsonDocument::Compact);
    const QByteArray response = QByteArray("HTTP/1.1 400 Bad Request\r\nContent-Type: application/json\r\nContent-Length: ")
        + QByteArray::number(body.size()) + QByteArray("\r\nConnection: close\r\n\r\n") + body;
    socket->write(response);
    socket->flush();
    socket->disconnectFromHost();
}
}

class TestRegistrationValidator : public QObject
{
    Q_OBJECT

private slots:
    void rootFixtureMatchesClientValidation();
    void registrationRequestContainsOnlyServerFields();
};

void TestRegistrationValidator::rootFixtureMatchesClientValidation()
{
#ifdef DELEARNER_ROOT_DIR
    const QString path = QStringLiteral(DELEARNER_ROOT_DIR)
        + QStringLiteral("/contracts/fixtures/v1/registration-input-contract.json");
#else
    const QString path;
#endif
    QVERIFY2(!path.isEmpty(), "DELEARNER_ROOT_DIR must be provided for registration fixture coverage.");

    QFile fixture(path);
    QVERIFY2(fixture.open(QIODevice::ReadOnly), qPrintable(QStringLiteral("Missing fixture: %1").arg(path)));
    const QJsonObject fields = QJsonDocument::fromJson(fixture.readAll())
                                   .object().value(QStringLiteral("fields")).toObject();

    const auto verifyCases = [&fields](const QString& field,
                                       const std::function<QString(const QString&)>& validate) {
        const QJsonObject cases = fields.value(field).toObject();
        for (const QJsonValue& value : cases.value(QStringLiteral("valid")).toArray()) {
            const QJsonObject testCase = value.toObject();
            const QString result = validate(testCase.value(QStringLiteral("value")).toString());
            QVERIFY2(result.isEmpty(), qPrintable(field + QLatin1Char('/')
                                                   + testCase.value(QStringLiteral("id")).toString()));
        }
        for (const QJsonValue& value : cases.value(QStringLiteral("invalid")).toArray()) {
            const QJsonObject testCase = value.toObject();
            const QString result = validate(testCase.value(QStringLiteral("value")).toString());
            QVERIFY2(!result.isEmpty(), qPrintable(field + QLatin1Char('/')
                                                    + testCase.value(QStringLiteral("id")).toString()));
        }
    };

    verifyCases(QStringLiteral("displayName"), DLRegistrationValidator::displayNameError);
    verifyCases(QStringLiteral("email"), DLRegistrationValidator::emailError);
    verifyCases(QStringLiteral("password"), DLRegistrationValidator::passwordError);

    const QVariantMap mismatch = DLRegistrationValidator::validate(
        QStringLiteral("Ada Learner"), QStringLiteral("ada@example.com"),
        QStringLiteral("Password1"), QStringLiteral("Password2"));
    QCOMPARE(mismatch.value(QStringLiteral("repeatPassword")).toString(),
             QStringLiteral("Passwords do not match."));
}

void TestRegistrationValidator::registrationRequestContainsOnlyServerFields()
{
    QTcpServer server;
    QVERIFY(server.listen(QHostAddress::LocalHost));
    QTemporaryDir dir;
    QVERIFY(dir.isValid());
    DLClientAuthService auth(dir.filePath(QStringLiteral("session.json")),
                             QUrl(QStringLiteral("http://127.0.0.1:%1").arg(server.serverPort())));
    QSignalSpy failureSpy(&auth, &DLClientAuthService::authFailed);

    auth.registerAccount(QStringLiteral("  Ada Learner  "),
                         QStringLiteral("ada@example.com"),
                         QStringLiteral("Password1"));
    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> socket(server.nextPendingConnection());
    const QByteArray request = readHttpRequest(socket.get());
    QVERIFY(request.startsWith("POST /api/v1/auth/register "));
    const QJsonObject body = requestBody(request);
    QCOMPARE(body.value(QStringLiteral("displayName")).toString(), QStringLiteral("Ada Learner"));
    QCOMPARE(body.value(QStringLiteral("email")).toString(), QStringLiteral("ada@example.com"));
    QCOMPARE(body.value(QStringLiteral("password")).toString(), QStringLiteral("Password1"));
    QVERIFY(!body.contains(QStringLiteral("repeatPassword")));

    writeErrorResponse(socket.get(), QStringLiteral("invalid_email"));
    QTRY_COMPARE(failureSpy.count(), 1);
    QCOMPARE(auth.lastBackendErrorCode(), QStringLiteral("invalid_email"));
    QCOMPARE(auth.lastError(), QStringLiteral("Enter a valid email address."));
}

QTEST_MAIN(TestRegistrationValidator)
#include "TestRegistrationValidator.moc"
