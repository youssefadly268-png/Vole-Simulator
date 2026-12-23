#pragma once

#include <QObject>
#include <QString>
#include <QStringList>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>
#include <QUrl>

#include "Machine.h"
#include "Instructions.h"

class VoleController : public QObject {
    Q_OBJECT

    Q_PROPERTY(int pc READ pc NOTIFY stateChanged)
    Q_PROPERTY(QString pcHex READ pcHex NOTIFY stateChanged)
    Q_PROPERTY(QString statusText READ statusText NOTIFY stateChanged)
    Q_PROPERTY(QString statusKind READ statusKind NOTIFY stateChanged) // "ready", "running", "halted"
    Q_PROPERTY(QString irHex READ irHex NOTIFY stateChanged)
    Q_PROPERTY(QString irOpcode READ irOpcode NOTIFY stateChanged)
    Q_PROPERTY(QString irDecoded READ irDecoded NOTIFY stateChanged)
    Q_PROPERTY(bool programLoaded READ programLoaded NOTIFY stateChanged)
    Q_PROPERTY(bool isHalted READ isHalted NOTIFY stateChanged)
    Q_PROPERTY(bool isRunning READ isRunning NOTIFY runningChanged)
    Q_PROPERTY(int stepCount READ stepCount NOTIFY stateChanged)
    Q_PROPERTY(int startAddress READ startAddress WRITE setStartAddress NOTIFY configChanged)
    Q_PROPERTY(int entryPoint READ entryPoint WRITE setEntryPoint NOTIFY configChanged)
    Q_PROPERTY(int speedMs READ speedMs WRITE setSpeedMs NOTIFY configChanged)
    Q_PROPERTY(QString loadedFileName READ loadedFileName NOTIFY stateChanged)

    Q_PROPERTY(QVariantList registers READ registers NOTIFY stateChanged)
    Q_PROPERTY(QVariantList memory READ memory NOTIFY stateChanged)

    Q_PROPERTY(QString screenFFHex READ screenFFHex NOTIFY stateChanged)
    Q_PROPERTY(int screenFFDec READ screenFFDec NOTIFY stateChanged)
    Q_PROPERTY(QString screenFFAscii READ screenFFAscii NOTIFY stateChanged)
    Q_PROPERTY(QString screen00Hex READ screen00Hex NOTIFY stateChanged)
    Q_PROPERTY(int screen00Dec READ screen00Dec NOTIFY stateChanged)
    Q_PROPERTY(QString screen00Ascii READ screen00Ascii NOTIFY stateChanged)
    Q_PROPERTY(QString screenTerminal READ screenTerminal NOTIFY screenChanged)

    Q_PROPERTY(QString traceLog READ traceLog NOTIFY logChanged)
    Q_PROPERTY(QString statusMessage READ statusMessage NOTIFY statusMessageChanged)
    Q_PROPERTY(QString lastErrorTitle READ lastErrorTitle NOTIFY errorOccurred)
    Q_PROPERTY(QString lastErrorDetail READ lastErrorDetail NOTIFY errorOccurred)
    Q_PROPERTY(QString lastErrorHelp READ lastErrorHelp NOTIFY errorOccurred)

public:
    explicit VoleController(QObject* parent = nullptr);
    ~VoleController() override = default;

    // Property getters
    int pc() const;
    QString pcHex() const;
    QString statusText() const;
    QString statusKind() const;
    QString irHex() const;
    QString irOpcode() const;
    QString irDecoded() const;
    bool programLoaded() const;
    bool isHalted() const;
    bool isRunning() const;
    int stepCount() const;
    int startAddress() const { return m_startAddress; }
    int entryPoint() const { return m_entryPoint; }
    int speedMs() const { return m_timerIntervalMs; }
    QString loadedFileName() const { return m_loadedFileName; }

    QVariantList registers() const { return m_registers; }
    QVariantList memory() const { return m_memory; }

    QString screenFFHex() const;
    int screenFFDec() const;
    QString screenFFAscii() const;
    QString screen00Hex() const;
    int screen00Dec() const;
    QString screen00Ascii() const;
    QString screenTerminal() const { return m_screenTerminal; }

    QString traceLog() const { return m_traceLog; }
    QString statusMessage() const { return m_statusMessage; }
    QString lastErrorTitle() const { return m_lastErrorTitle; }
    QString lastErrorDetail() const { return m_lastErrorDetail; }
    QString lastErrorHelp() const { return m_lastErrorHelp; }

    // Property setters
    void setStartAddress(int addr);
    void setEntryPoint(int pc);
    void setSpeedMs(int ms);

    // Invokable actions for QML
    Q_INVOKABLE bool loadFromEditor(const QString& code);
    Q_INVOKABLE QString readProgramFile(const QUrl& fileUrl);
    Q_INVOKABLE bool loadFromFileUrl(const QUrl& fileUrl);
    Q_INVOKABLE QString sampleCode(int index);
    Q_INVOKABLE QStringList sampleNames() const;
    Q_INVOKABLE void applySampleDefaults(int index);

    Q_INVOKABLE void step();
    Q_INVOKABLE void toggleRun();
    Q_INVOKABLE void stopRun();
    Q_INVOKABLE void runToHalt();
    Q_INVOKABLE void reset();
    Q_INVOKABLE bool setPc(int newPc);

    Q_INVOKABLE bool editRegister(int index, const QString& hexStr);
    Q_INVOKABLE bool editMemory(int address, const QString& hexStr);

    Q_INVOKABLE void clearScreen();
    Q_INVOKABLE void clearLog();
    Q_INVOKABLE void detectHeadersFromCode(const QString& code);

signals:
    void stateChanged();
    void runningChanged();
    void configChanged();
    void screenChanged();
    void logChanged();
    void statusMessageChanged();
    void errorOccurred(const QString& title, const QString& detail, const QString& help);
    void infoMessage(const QString& title, const QString& text);

private slots:
    void onTimerTick();

private:
    bool stepSimulation();
    void appendScreenOutput(uint8_t val, uint8_t addr);
    void logMessage(const QString& msg);
    void setStatusMessage(const QString& msg);
    void snapshotState();
    void rebuildModels();
    void reportExecutionError(const QString& context, const QString& errorMsg);
    static QString decodeInstruction(const Instructions& ir, uint8_t highByte, uint8_t lowByte);
    static QString formatFloat(uint8_t byteVal);
    static QString formatAsciiLabel(uint8_t byteVal);
    static QString toHex2(int val);

    Machine m_machine;
    uint8_t m_prevRegs[16];
    uint8_t m_prevMem[256];
    int m_prevPC = 0;
    int m_stepCount = 0;
    int m_startAddress = 0;
    int m_entryPoint = 0;
    int m_initialEntryPoint = 0;
    int m_timerIntervalMs = 150;
    QString m_loadedFileName;

    QTimer* m_runTimer = nullptr;

    QVariantList m_registers;
    QVariantList m_memory;

    QString m_irHex = "0x0000";
    QString m_irOpcode = "-";
    QString m_irDecoded = "Decoded: (None)";
    QString m_screenTerminal;
    QString m_traceLog;
    QString m_statusMessage = "Vole Simulator Ready.";
    QString m_lastErrorTitle;
    QString m_lastErrorDetail;
    QString m_lastErrorHelp;
};
