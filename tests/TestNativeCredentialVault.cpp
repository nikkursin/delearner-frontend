#include <QtTest>
#include <QUuid>
#include <QFile>
#ifdef Q_OS_ANDROID
#include <QJniObject>
#endif
#ifdef Q_OS_DARWIN
#include <CoreFoundation/CoreFoundation.h>
#include <QDir>
#include <QUrl>
#endif

#include "Auth/DLCredentialVault.h"

class TestNativeCredentialVault : public QObject
{
    Q_OBJECT

private slots:
    void roundTrip()
    {
        const QString key = QUuid::createUuid().toString(QUuid::WithoutBraces);
        QVERIFY(DLCredentialVault::store(key, "synthetic-first"));
        QCOMPARE(DLCredentialVault::read(key), "synthetic-first");
#ifdef Q_OS_DARWIN
        const QString path = QDir::homePath() + "/Library/Application Support/com.delearner.app/session-vault";
        QFile encrypted(path + "/" + key);
#elif defined(Q_OS_ANDROID)
        const QJniObject context(QNativeInterface::QAndroidApplication::context().object());
        const auto directory = context.callObjectMethod("getNoBackupFilesDir", "()Ljava/io/File;");
        const auto path = directory.callObjectMethod("getAbsolutePath", "()Ljava/lang/String;").toString();
        QVERIFY(!path.isEmpty());
        QFile encrypted(path + "/com.delearner.app.session." + key);
#endif
#if defined(Q_OS_DARWIN) || defined(Q_OS_ANDROID)
        QVERIFY(encrypted.open(QIODevice::ReadOnly));
        const auto bytes = encrypted.readAll();
        QVERIFY(!bytes.isEmpty());
        QVERIFY(!bytes.contains("synthetic-first"));
        encrypted.close();
#endif
#ifdef Q_OS_DARWIN
        CFURLRef directory = QUrl::fromLocalFile(path).toCFURL();
        CFTypeRef excluded = nullptr;
        bool found = CFURLCopyResourcePropertyForKey(directory, kCFURLIsExcludedFromBackupKey, &excluded, nullptr);
        CFRelease(directory);
        const bool backupExcluded = found && excluded && CFEqual(excluded, kCFBooleanTrue);
        if (excluded)
            CFRelease(excluded);
        QVERIFY(backupExcluded);
#endif
        QVERIFY(DLCredentialVault::store(key, "synthetic-second"));
        QCOMPARE(DLCredentialVault::read(key), "synthetic-second");
        QVERIFY(DLCredentialVault::remove(key));
        QVERIFY(DLCredentialVault::read(key).isEmpty());
#if defined(Q_OS_DARWIN) || defined(Q_OS_ANDROID)
        QVERIFY(!encrypted.exists());
#endif
        QVERIFY(DLCredentialVault::remove(key));
    }
};

#ifdef Q_OS_IOS
QTEST_MAIN(TestNativeCredentialVault)
#else
QTEST_GUILESS_MAIN(TestNativeCredentialVault)
#endif
#include "TestNativeCredentialVault.moc"
