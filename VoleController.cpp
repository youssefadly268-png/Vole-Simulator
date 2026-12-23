#include "VoleController.h"

#include <QFile>
#include <QFileInfo>
#include <QRegularExpression>
#include <QTemporaryFile>
#include <QTextStream>
#include <cmath>
#include <exception>

VoleController::VoleController(QObject* parent)
    : QObject(parent)
{
    for (int i = 0; i < 16; ++i) m_prevRegs[i] = 0;
    for (int i = 0; i < 256; ++i) m_prevMem[i] = 0;

    m_runTimer = new QTimer(this);
    connect(m_runTimer, &QTimer::timeout, this, &VoleController::onTimerTick);

    rebuildModels();
    logMessage("Simulator initialized. Ready to load program.");
}

QString VoleController::toHex2(int val) {
    return QString("%1").arg(val & 0xFF, 2, 16, QChar('0')).toUpper();
}

int VoleController::pc() const {
    return m_machine.getCPU().getPC();
}

QString VoleController::pcHex() const {
    return "0x" + toHex2(m_machine.getCPU().getPC());
}

QString VoleController::statusText() const {
    if (m_machine.getCPU().isHalted()) return "HALTED";
    if (m_runTimer->isActive()) return "RUNNING";
    return m_machine.isProgramLoaded() ? "LOADED" : "READY";
}

QString VoleController::statusKind() const {
    if (m_machine.getCPU().isHalted()) return "halted";
    if (m_runTimer->isActive()) return "running";
    return "ready";
}

QString VoleController::irHex() const {
    return m_irHex;
}

QString VoleController::irOpcode() const {
    return m_irOpcode;
}

QString VoleController::irDecoded() const {
    return m_irDecoded;
}

bool VoleController::programLoaded() const {
    return m_machine.isProgramLoaded();
}

bool VoleController::isHalted() const {
    return m_machine.getCPU().isHalted();
}

bool VoleController::isRunning() const {
    return m_runTimer->isActive();
}

int VoleController::stepCount() const {
    return m_stepCount;
}

QString VoleController::screenFFHex() const {
    return "0x" + toHex2(m_machine.getMemory().readCell(255).getValue());
}

int VoleController::screenFFDec() const {
    return static_cast<int>(m_machine.getMemory().readCell(255).getValue());
}

QString VoleController::screenFFAscii() const {
    return formatAsciiLabel(m_machine.getMemory().readCell(255).getValue());
}

QString VoleController::screen00Hex() const {
    return "0x" + toHex2(m_machine.getMemory().readCell(0).getValue());
}

int VoleController::screen00Dec() const {
    return static_cast<int>(m_machine.getMemory().readCell(0).getValue());
}

QString VoleController::screen00Ascii() const {
    return formatAsciiLabel(m_machine.getMemory().readCell(0).getValue());
}

QString VoleController::formatAsciiLabel(uint8_t byteVal) {
    if (byteVal >= 32 && byteVal <= 126) {
        return QString("'%1'").arg(static_cast<char>(byteVal));
    }
    return "non-printable";
}

void VoleController::setStartAddress(int addr) {
    int clamped = qBound(0, addr, 254);
    if (m_startAddress != clamped) {
        m_startAddress = clamped;
        emit configChanged();
    }
}

void VoleController::setEntryPoint(int pc) {
    int clamped = qBound(0, pc, 254);
    if (m_entryPoint != clamped) {
        m_entryPoint = clamped;
        emit configChanged();
    }
}

void VoleController::setSpeedMs(int ms) {
    int clamped = qBound(20, ms, 1000);
    if (m_timerIntervalMs != clamped) {
        m_timerIntervalMs = clamped;
        if (m_runTimer->isActive()) {
            m_runTimer->setInterval(m_timerIntervalMs);
        }
        emit configChanged();
    }
}

void VoleController::snapshotState() {
    m_prevPC = m_machine.getCPU().getPC();
    for (int i = 0; i < 16; ++i) {
        m_prevRegs[i] = m_machine.getCPU().getRegisters().read(i).getValue();
    }
    for (int i = 0; i < 256; ++i) {
        m_prevMem[i] = m_machine.getMemory().readCell(i).getValue();
    }
}

void VoleController::rebuildModels() {
    const int currentPc = m_machine.getCPU().getPC();

    // Update instruction preview
    if (currentPc >= 0 && currentPc <= 254) {
        uint8_t h = m_machine.getMemory().readCell(currentPc).getValue();
        uint8_t l = m_machine.getMemory().readCell(currentPc + 1).getValue();
        m_irHex = QString("0x%1%2").arg(toHex2(h), toHex2(l));
        try {
            Instructions ir = Instructions::decode(Cell(h), Cell(l));
            m_irOpcode = QString::number(ir.getOpcode(), 16).toUpper();
            m_irDecoded = decodeInstruction(ir, h, l);
        } catch (...) {
            m_irOpcode = "?";
            m_irDecoded = "Non-instruction or invalid code at current PC.";
        }
    } else {
        m_irHex = "0x----";
        m_irOpcode = "-";
        m_irDecoded = "PC out of memory bounds.";
    }

    // Build registers list
    QVariantList regList;
    regList.reserve(16);
    for (int i = 0; i < 16; ++i) {
        uint8_t val = m_machine.getCPU().getRegisters().read(i).getValue();
        bool changed = (val != m_prevRegs[i] && m_stepCount > 0);

        QVariantMap row;
        row["index"] = i;
        row["name"] = QString("R%1").arg(QString::number(i, 16).toUpper());
        row["hex"] = toHex2(val);
        row["dec"] = static_cast<int>(val);
        row["flt"] = formatFloat(val);
        row["changed"] = changed;
        regList.append(row);

        m_prevRegs[i] = val;
    }
    m_registers = std::move(regList);

    // Build memory list (256 bytes)
    QVariantList memList;
    memList.reserve(256);
    for (int addr = 0; addr < 256; ++addr) {
        uint8_t val = m_machine.getMemory().readCell(addr).getValue();
        bool changed = (val != m_prevMem[addr] && m_stepCount > 0);

        QVariantMap cell;
        cell["address"] = addr;
        cell["addrHex"] = toHex2(addr);
        cell["hex"] = toHex2(val);
        cell["dec"] = static_cast<int>(val);
        cell["isPcHigh"] = (addr == currentPc);
        cell["isPcLow"] = (addr == currentPc + 1 && currentPc < 255);
        cell["isScreen"] = (addr == 255);
        cell["changed"] = changed;
        memList.append(cell);

        m_prevMem[addr] = val;
    }
    m_memory = std::move(memList);

    emit stateChanged();
}

void VoleController::logMessage(const QString& msg) {
    if (!m_traceLog.isEmpty()) {
        m_traceLog.append('\n');
    }
    m_traceLog.append(msg);
    // Keep log bounded on mobile devices
    if (m_traceLog.size() > 60000) {
        m_traceLog = m_traceLog.right(45000);
    }
    emit logChanged();
}

void VoleController::setStatusMessage(const QString& msg) {
    if (m_statusMessage != msg) {
        m_statusMessage = msg;
        emit statusMessageChanged();
    }
}

void VoleController::detectHeadersFromCode(const QString& code) {
    const QStringList lines = code.split('\n');
    static const QRegularExpression rePc(
        R"(;\s*pc\s*[:=]\s*([0-9a-fA-F]+))",
        QRegularExpression::CaseInsensitiveOption);
    static const QRegularExpression reStart(
        R"(;\s*start(?:\s*address)?\s*[:=]?\s*([0-9a-fA-F]+))",
        QRegularExpression::CaseInsensitiveOption);

    for (const QString& rawLine : lines) {
        QString line = rawLine.trimmed();
        if (!line.startsWith(';')) continue;

        QRegularExpressionMatch matchPc = rePc.match(line);
        if (matchPc.hasMatch()) {
            bool ok = false;
            int pcVal = matchPc.captured(1).toInt(&ok, 16);
            if (ok && pcVal >= 0 && pcVal <= 254) {
                setEntryPoint(pcVal);
                logMessage(QString("Auto-detected Starting PC from comments: 0x%1 (%2)")
                           .arg(toHex2(pcVal)).arg(pcVal));
            }
        }

        QRegularExpressionMatch matchStart = reStart.match(line);
        if (matchStart.hasMatch()) {
            bool ok = false;
            int startVal = matchStart.captured(1).toInt(&ok, 16);
            if (ok && startVal >= 0 && startVal <= 254) {
                setStartAddress(startVal);
                logMessage(QString("Auto-detected Load Address from comments: 0x%1")
                           .arg(toHex2(startVal)));
            }
        }
    }
}

bool VoleController::loadFromEditor(const QString& code) {
    stopRun();
    const QString trimmed = code.trimmed();
    if (trimmed.isEmpty()) {
        emit infoMessage("Editor Error", "Code editor is empty. Enter instructions or choose a sample.");
        return false;
    }

    QTemporaryFile tempFile;
    if (!tempFile.open()) {
        emit errorOccurred("Editor Error", "Could not create temporary file for loading.", "");
        return false;
    }

    QTextStream out(&tempFile);
    out << trimmed;
    out.flush();
    tempFile.close();

    m_initialEntryPoint = m_entryPoint;

    try {
        m_machine.loadProgram(tempFile.fileName().toStdString(), m_startAddress, m_entryPoint);
        m_stepCount = 0;
        snapshotState();
        if (m_loadedFileName.isEmpty()) {
            m_loadedFileName = "Editor";
        }

        logMessage(QString("Program loaded (Start: 0x%1, PC: 0x%2).")
                   .arg(toHex2(m_startAddress), toHex2(m_entryPoint)));
        rebuildModels();
        setStatusMessage(QString("Loaded at 0x%1 (PC: 0x%2).")
                         .arg(toHex2(m_startAddress), toHex2(m_entryPoint)));
        return true;
    } catch (const std::exception& ex) {
        QString msg = QString::fromUtf8(ex.what());
        logMessage(QString("[ERROR] Failed to load code: %1").arg(msg));
        emit errorOccurred("Program Load Error", "Failed to load program: " + msg, "");
        return false;
    }
}

QString VoleController::readProgramFile(const QUrl& fileUrl) {
    // Handles both local paths and Android content:// URIs transparently via QFile
    QString path = fileUrl.isLocalFile() ? fileUrl.toLocalFile() : fileUrl.toString();
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        QString err = file.errorString();
        logMessage(QString("[ERROR] Cannot open file '%1': %2").arg(path, err));
        emit errorOccurred("File Open Error", QString("Cannot open selected file:\n%1").arg(err), "");
        return {};
    }

    QTextStream in(&file);
    QString content = in.readAll();
    file.close();

    m_loadedFileName = QFileInfo(path).fileName();
    if (m_loadedFileName.isEmpty()) {
        m_loadedFileName = path;
    }
    detectHeadersFromCode(content);
    emit stateChanged();
    return content;
}

bool VoleController::loadFromFileUrl(const QUrl& fileUrl) {
    QString content = readProgramFile(fileUrl);
    if (content.isEmpty()) {
        return false;
    }
    return loadFromEditor(content);
}

QStringList VoleController::sampleNames() const {
    return {
        "Select a sample program...",
        "1. Test Program (test.txt)",
        "2. Brookshear Floating Point Add",
        "3. Bitwise Logic & Rotate",
        "4. Screen Print Loop (ASCII)"
    };
}

QString VoleController::sampleCode(int index) {
    switch (index) {
        case 1:
            return
                "; Vole Machine test.txt from project\n"
                "; Variables at 0x00, 0x01, 0x02\n"
                "; pc: 03  start address: 00\n"
                "01      ; Mem[0x00] = 1\n"
                "02      ; Mem[0x01] = 2\n"
                "0A      ; Mem[0x02] = 10\n"
                "1000    ; R0 <- Mem[0x00]\n"
                "1101    ; R1 <- Mem[0x01]\n"
                "1202    ; R2 <- Mem[0x02]\n"
                "5301    ; R3 <- R0 + R1\n"
                "5423    ; R4 <- R2 + R3\n"
                "34FF    ; Store R4 to Screen (0xFF)\n"
                "C000    ; Halt\n";
        case 2:
            return
                "; Brookshear Floating Point Addition\n"
                "; 2.75 in hex = 0x5B, -1.25 in hex = 0xD4\n"
                "215B    ; R1 <- 0x5B (+2.75)\n"
                "22D4    ; R2 <- 0xD4 (-1.25)\n"
                "6312    ; R3 <- R1 + R2 (Float: +1.50 = 0x54)\n"
                "33FF    ; Output result to Screen\n"
                "C000    ; Halt\n";
        case 3:
            return
                "; Bitwise Logic & Rotation Demonstration\n"
                "21AA    ; R1 <- 0xAA (10101010)\n"
                "220F    ; R2 <- 0x0F (00001111)\n"
                "7312    ; R3 <- R1 OR R2  (0xAF)\n"
                "8412    ; R4 <- R1 AND R2 (0x0A)\n"
                "9512    ; R5 <- R1 XOR R2 (0xA5)\n"
                "A602    ; R6 <- R6 rotated right by 2\n"
                "C000    ; Halt\n";
        case 4:
            return
                "; Print Characters 'A', 'B', 'C' to Screen\n"
                "2141    ; R1 <- 'A' (0x41)\n"
                "31FF    ; Screen <- 'A'\n"
                "2201    ; R2 <- 1\n"
                "5112    ; R1 <- R1 + 1 ('B')\n"
                "31FF    ; Screen <- 'B'\n"
                "5112    ; R1 <- R1 + 1 ('C')\n"
                "31FF    ; Screen <- 'C'\n"
                "C000    ; Halt\n";
        default:
            return {};
    }
}

void VoleController::applySampleDefaults(int index) {
    if (index == 1) {
        setStartAddress(0);
        setEntryPoint(3);
        m_loadedFileName = "test.txt";
    } else if (index >= 2 && index <= 4) {
        setStartAddress(0);
        setEntryPoint(0);
        m_loadedFileName = QString("Sample %1").arg(index);
    }
}

void VoleController::appendScreenOutput(uint8_t val, uint8_t addr) {
    QString addrStr = (addr == 0xFF) ? "0xFF" : "0x00";
    QString valHex = toHex2(val);

    QString entry;
    if (val >= 32 && val <= 126) {
        entry = QString("[Screen %1] ASCII: '%2'  (Hex: 0x%3, Dec: %4)\n")
                    .arg(addrStr).arg(static_cast<char>(val)).arg(valHex).arg(val);
    } else if (val == 10) {
        entry = QString("[Screen %1] Newline (\\n)\n").arg(addrStr);
    } else {
        entry = QString("[Screen %1] Value: %2  (Hex: 0x%3)\n")
                    .arg(addrStr).arg(val).arg(valHex);
    }

    m_screenTerminal.append(entry);
    emit screenChanged();
}

bool VoleController::stepSimulation() {
    if (!m_machine.isProgramLoaded() || m_machine.getCPU().isHalted()) return false;

    int currentPc = m_machine.getCPU().getPC();
    uint8_t prevScreenFF = m_machine.getMemory().readCell(255).getValue();
    uint8_t prevScreen00 = m_machine.getMemory().readCell(0).getValue();

    uint8_t highByte = 0;
    uint8_t lowByte = 0;
    if (currentPc >= 0 && currentPc <= 254) {
        highByte = m_machine.getMemory().readCell(currentPc).getValue();
        lowByte = m_machine.getMemory().readCell(currentPc + 1).getValue();
    }
    uint8_t op = (highByte >> 4) & 0x0F;
    uint8_t r = highByte & 0x0F;
    uint8_t xy = lowByte;
    uint8_t rVal = m_machine.getCPU().getRegisters().read(r).getValue();

    m_machine.stepOnce();
    m_stepCount++;

    if (op == 3 && (xy == 0xFF || xy == 0x00)) {
        appendScreenOutput(rVal, xy);
    } else {
        uint8_t curScreenFF = m_machine.getMemory().readCell(255).getValue();
        uint8_t curScreen00 = m_machine.getMemory().readCell(0).getValue();
        if (curScreenFF != prevScreenFF) {
            appendScreenOutput(curScreenFF, 0xFF);
        }
        if (curScreen00 != prevScreen00 && m_stepCount > 1) {
            appendScreenOutput(curScreen00, 0x00);
        }
    }

    return true;
}

void VoleController::reportExecutionError(const QString& context, const QString& errorMsg) {
    stopRun();
    logMessage(QString("[ERROR %1] %2").arg(context, errorMsg));
    setStatusMessage("Execution halted: " + errorMsg);
    rebuildModels();

    m_lastErrorTitle = "Execution Error";
    m_lastErrorDetail = errorMsg;
    m_lastErrorHelp =
        "Brookshear Instruction Set Reference:\n"
        "- Valid opcodes are 0x1 to 0xC (1 to 12).\n\n"
        "Troubleshooting:\n"
        "1. Check for typos in your hex instructions.\n"
        "2. End your program with C000 (HALT) so execution doesn't run into data cells.\n"
        "3. If variables are placed at the start, make sure Starting PC points to the first instruction.";
    emit errorOccurred(m_lastErrorTitle, m_lastErrorDetail, m_lastErrorHelp);
}

void VoleController::step() {
    if (!m_machine.isProgramLoaded()) {
        emit infoMessage("Notice", "Please load a program first.");
        return;
    }

    if (m_machine.getCPU().isHalted()) {
        emit infoMessage("Halted", "CPU is currently halted. Reset the machine to run again.");
        return;
    }

    int currentPc = m_machine.getCPU().getPC();
    uint8_t highByte = 0;
    uint8_t lowByte = 0;
    if (currentPc >= 0 && currentPc <= 254) {
        highByte = m_machine.getMemory().readCell(currentPc).getValue();
        lowByte = m_machine.getMemory().readCell(currentPc + 1).getValue();
    }

    try {
        stepSimulation();
        Instructions ir = m_machine.getCPU().getIR();
        QString desc = decodeInstruction(ir, highByte, lowByte);

        logMessage(QString("[Step %1] PC=0x%2 | %3")
                   .arg(m_stepCount)
                   .arg(toHex2(currentPc), desc));
        rebuildModels();

        if (m_machine.getCPU().isHalted()) {
            logMessage("=== Machine execution reached HALT (C000) ===");
            setStatusMessage("CPU HALTED.");
        } else {
            setStatusMessage(QString("Step %1 executed. Next PC: 0x%2")
                             .arg(m_stepCount)
                             .arg(toHex2(m_machine.getCPU().getPC())));
        }
    } catch (const std::exception& ex) {
        reportExecutionError(
            QString("during step %1").arg(m_stepCount + 1),
            QString::fromUtf8(ex.what()));
    }
}

void VoleController::toggleRun() {
    if (!m_machine.isProgramLoaded()) {
        emit infoMessage("Notice", "Please load a program first.");
        return;
    }

    if (m_runTimer->isActive()) {
        stopRun();
        setStatusMessage("Execution paused.");
        return;
    }

    if (m_machine.getCPU().isHalted()) {
        emit infoMessage("Halted", "CPU is already halted. Reset machine to run again.");
        return;
    }

    m_runTimer->start(m_timerIntervalMs);
    emit runningChanged();
    emit stateChanged();
    setStatusMessage("Running program step-by-step...");
}

void VoleController::stopRun() {
    if (m_runTimer->isActive()) {
        m_runTimer->stop();
        emit runningChanged();
        emit stateChanged();
    }
}

void VoleController::onTimerTick() {
    if (m_machine.getCPU().isHalted()) {
        stopRun();
        rebuildModels();
        return;
    }
    step();
    if (m_machine.getCPU().isHalted()) {
        stopRun();
    }
}

void VoleController::runToHalt() {
    if (!m_machine.isProgramLoaded()) {
        emit infoMessage("Notice", "Please load a program first.");
        return;
    }

    stopRun();

    try {
        logMessage("Executing runToHalt()...");
        const int MAX_STEPS = 100000;
        int executed = 0;
        while (!m_machine.getCPU().isHalted() && executed < MAX_STEPS) {
            stepSimulation();
            executed++;
        }

        rebuildModels();
        if (m_machine.getCPU().isHalted()) {
            logMessage(QString("=== Program executed to HALT (%1 instructions executed) ===").arg(executed));
            setStatusMessage(QString("HALTED after %1 steps.").arg(executed));
        } else {
            logMessage("[WARNING] Step limit reached without HALT.");
            setStatusMessage("Stopped: step limit reached.");
        }
    } catch (const std::exception& ex) {
        reportExecutionError("in runToHalt", QString::fromUtf8(ex.what()));
    }
}

void VoleController::reset() {
    stopRun();
    m_machine.reset();
    m_stepCount = 0;
    m_prevPC = m_initialEntryPoint;
    m_machine.setPc(m_initialEntryPoint);
    for (int i = 0; i < 16; ++i) m_prevRegs[i] = 0;
    for (int i = 0; i < 256; ++i) m_prevMem[i] = 0;

    logMessage(QString("Machine state reset. PC restored to 0x%1.").arg(toHex2(m_initialEntryPoint)));
    rebuildModels();
    setStatusMessage(QString("Machine reset (PC: 0x%1).").arg(toHex2(m_initialEntryPoint)));
}

bool VoleController::setPc(int newPc) {
    try {
        m_machine.setPc(newPc);
        logMessage(QString("PC changed to 0x%1").arg(toHex2(newPc)));
        rebuildModels();
        setStatusMessage(QString("PC set to 0x%1").arg(toHex2(newPc)));
        return true;
    } catch (const std::exception& ex) {
        emit errorOccurred("Set PC Error", QString::fromUtf8(ex.what()), "");
        return false;
    }
}

bool VoleController::editRegister(int index, const QString& hexStr) {
    QString trimmed = hexStr.trimmed();
    if (trimmed.isEmpty()) return false;

    try {
        bool ok = false;
        int val = trimmed.toInt(&ok, 16);
        if (!ok || val < 0 || val > 255) {
            emit errorOccurred("Edit Error", "Enter a valid hex byte between 00 and FF.", "");
            return false;
        }
        Cell c(static_cast<uint8_t>(val));
        m_machine.editRegister(index, c);
        logMessage(QString("Register R%1 updated to 0x%2")
                   .arg(QString::number(index, 16).toUpper(), toHex2(val)));
        rebuildModels();
        return true;
    } catch (const std::exception& ex) {
        emit errorOccurred("Edit Error", QString("Invalid register value: %1").arg(ex.what()), "");
        return false;
    }
}

bool VoleController::editMemory(int address, const QString& hexStr) {
    QString trimmed = hexStr.trimmed();
    if (trimmed.isEmpty()) return false;

    try {
        bool ok = false;
        int val = trimmed.toInt(&ok, 16);
        if (!ok || val < 0 || val > 255) {
            emit errorOccurred("Edit Error", "Enter a valid hex byte between 00 and FF.", "");
            return false;
        }
        Cell c(static_cast<uint8_t>(val));
        m_machine.editMemory(address, c);
        logMessage(QString("Memory [0x%1] updated to 0x%2")
                   .arg(toHex2(address), toHex2(val)));
        rebuildModels();
        return true;
    } catch (const std::exception& ex) {
        emit errorOccurred("Edit Error", QString("Invalid memory value: %1").arg(ex.what()), "");
        return false;
    }
}

void VoleController::clearScreen() {
    m_screenTerminal.clear();
    m_machine.getMemory().clearScreen();
    emit screenChanged();
    rebuildModels();
    logMessage("Screen terminal and buffer cleared.");
}

void VoleController::clearLog() {
    m_traceLog.clear();
    emit logChanged();
}

QString VoleController::decodeInstruction(const Instructions& ir, uint8_t highByte, uint8_t lowByte) {
    uint8_t op = ir.getOpcode();
    uint8_t r = ir.getMain_Register();
    uint8_t s = ir.getRegister1();
    uint8_t t = ir.getRegister2();
    uint8_t xy = ir.getMemoryXY();

    QString hexCode = toHex2(highByte) + toHex2(lowByte);

    switch (op) {
        case 1:
            return QString("[%1] LOAD R%2 <- Mem[0x%3]")
                .arg(hexCode, QString::number(r, 16).toUpper(), toHex2(xy));
        case 2:
            return QString("[%1] LOAD R%2 <- 0x%3 (Immediate)")
                .arg(hexCode, QString::number(r, 16).toUpper(), toHex2(xy));
        case 3:
            if (xy == 0xFF) {
                return QString("[%1] STORE R%2 -> Screen (Mem[0xFF])")
                    .arg(hexCode, QString::number(r, 16).toUpper());
            } else if (xy == 0x00) {
                return QString("[%1] STORE R%2 -> Screen (Mem[0x00])")
                    .arg(hexCode, QString::number(r, 16).toUpper());
            }
            return QString("[%1] STORE R%2 -> Mem[0x%3]")
                .arg(hexCode, QString::number(r, 16).toUpper(), toHex2(xy));
        case 4:
            return QString("[%1] MOVE R%2 <- R%3")
                .arg(hexCode, QString::number(s, 16).toUpper(), QString::number(t, 16).toUpper());
        case 5:
            return QString("[%1] ADD INT: R%2 <- R%3 + R%4 (Two's Comp)")
                .arg(hexCode, QString::number(r, 16).toUpper(),
                     QString::number(s, 16).toUpper(), QString::number(t, 16).toUpper());
        case 6:
            return QString("[%1] ADD FLOAT: R%2 <- R%3 + R%4 (Brookshear Float)")
                .arg(hexCode, QString::number(r, 16).toUpper(),
                     QString::number(s, 16).toUpper(), QString::number(t, 16).toUpper());
        case 7:
            return QString("[%1] OR: R%2 <- R%3 | R%4")
                .arg(hexCode, QString::number(r, 16).toUpper(),
                     QString::number(s, 16).toUpper(), QString::number(t, 16).toUpper());
        case 8:
            return QString("[%1] AND: R%2 <- R%3 & R%4")
                .arg(hexCode, QString::number(r, 16).toUpper(),
                     QString::number(s, 16).toUpper(), QString::number(t, 16).toUpper());
        case 9:
            return QString("[%1] XOR: R%2 <- R%3 ^ R%4")
                .arg(hexCode, QString::number(r, 16).toUpper(),
                     QString::number(s, 16).toUpper(), QString::number(t, 16).toUpper());
        case 0xA:
            return QString("[%1] ROTATE RIGHT: R%2 by %3 bits")
                .arg(hexCode, QString::number(r, 16).toUpper()).arg(t);
        case 0xB:
            return QString("[%1] JUMP: If R%2 == R0 -> PC=0x%3")
                .arg(hexCode, QString::number(r, 16).toUpper(), toHex2(xy));
        case 0xC:
            return QString("[%1] HALT: Stop Execution").arg(hexCode);
        default:
            return QString("[%1] Unknown Opcode 0x%2")
                .arg(hexCode, QString::number(op, 16).toUpper());
    }
}

QString VoleController::formatFloat(uint8_t byteVal) {
    int sign = (byteVal >> 7) & 1;
    int exp = (byteVal >> 4) & 7;
    int mant = byteVal & 0x0F;
    if (mant == 0) return "0.0";
    double fraction = mant / 16.0;
    int power = exp - 4;
    double val = (sign ? -1.0 : 1.0) * fraction * std::pow(2.0, power);
    return QString::number(val, 'g', 4);
}
