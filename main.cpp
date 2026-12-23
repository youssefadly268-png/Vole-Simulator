#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>

#include "VoleController.h"

int main(int argc, char *argv[]) {
    QGuiApplication app(argc, argv);
    app.setApplicationName("Vole Simulator");
    app.setApplicationVersion("2.0");
    app.setWindowIcon(QIcon(":/icon.png"));

    VoleController controller;

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("vole", &controller);

    QObject::connect(
        &engine,
        &QQmlApplicationEngine::objectCreationFailed,
        &app,
        []() { QCoreApplication::exit(-1); },
        Qt::QueuedConnection);

    engine.loadFromModule("Vole_Simulator", "Main");

    return app.exec();
}
