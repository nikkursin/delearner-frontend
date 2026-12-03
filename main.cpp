#ifdef DELEARNER_MISSING_RELEASE_ORIGIN
#error "Configure DELEARNER_APPROVED_API_ORIGIN before building a release client"
#endif

#include <QGuiApplication>
#include <QQmlApplicationEngine>

#include <QScopedPointer>
#include <QQmlContext>
#include <QStandardPaths>
#include <QDir>
#include <QFileInfo>
#include <QNetworkInformation>
#include <QTimer>

#include "Managers/DLAppStateManager.h"
#include "Logging/DLLogging.h"
#include "Platform/DLSafeArea.h"

int main(int argc, char *argv[])
{
    DLDiagnostics::configureMessagePattern();
    QGuiApplication app(argc, argv);

    QQmlApplicationEngine engine;
    DLSafeArea safeArea;
    QScopedPointer<DLAppStateManager> appStateManager(new DLAppStateManager());
    const QString dbPath =
        QStandardPaths::writableLocation(QStandardPaths::AppDataLocation)
        + "/delearner.sqlite";

    engine.rootContext()->setContextProperty(
        "appStateManager",
        appStateManager.data()
        );
    engine.rootContext()->setContextProperty("DLSafeArea", &safeArea);

    QObject::connect(
        &engine,
        &QQmlApplicationEngine::objectCreationFailed,
        &app,
        [] { QCoreApplication::exit(EXIT_FAILURE); },
        Qt::QueuedConnection
        );
    engine.loadFromModule("delearner", "Main");

    QObject::connect(&app, &QGuiApplication::applicationStateChanged, appStateManager.data(), [appStateManager = appStateManager.data()](Qt::ApplicationState state) {
        appStateManager->setApplicationActive(state == Qt::ApplicationActive);
    });
    appStateManager->setApplicationActive(app.applicationState() == Qt::ApplicationActive);

    if (QNetworkInformation::loadDefaultBackend()) {
        QNetworkInformation* networkInformation = QNetworkInformation::instance();
        const auto applyReachability = [appStateManager = appStateManager.data()](QNetworkInformation::Reachability reachability) {
            appStateManager->setNetworkAvailable(reachability != QNetworkInformation::Reachability::Disconnected);
        };
        applyReachability(networkInformation->reachability());
        QObject::connect(networkInformation, &QNetworkInformation::reachabilityChanged, appStateManager.data(), applyReachability);
    }

    appStateManager->init(dbPath);

    return app.exec();
}
