import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import QtQuick.Dialogs

ApplicationWindow {
    id: win
    visible: true
    width: 412
    height: 860
    title: qsTr("Vole Simulator")

    // Tokyo Night color palette (matching desktop MainWindow)
    readonly property color bgBase:      "#1a1b26"
    readonly property color bgCard:      "#24283b"
    readonly property color bgInput:     "#1f2335"
    readonly property color borderColor: "#414868"
    readonly property color gridLine:    "#292e42"
    readonly property color textPrimary: "#c0caf5"
    readonly property color textMuted:   "#8888aa"
    readonly property color accentBlue:  "#7aa2f7"
    readonly property color accentCyan:  "#7dcfff"
    readonly property color accentStep:  "#2ac3de"
    readonly property color accentGreen: "#9ece6a"
    readonly property color accentPurp:  "#bb9af7"
    readonly property color accentRed:   "#f7768e"
    readonly property color accentAmber: "#e0af68"
    readonly property color pcHighBg:    "#3d59ab"
    readonly property color pcLowBg:     "#2a78b4"
    readonly property color screenCellBg:"#5b21b6"
    readonly property color changedBg:   "#6b4f1b"
    readonly property string monoFont:   Qt.platform.os === "windows" ? "Consolas" : "monospace"

    readonly property bool isWide: win.width >= 960

    color: bgBase

    // Reusable hex formatting helper
    function toHex2(v) {
        let s = (Math.max(0, Math.min(255, parseInt(v) || 0))).toString(16).toUpperCase()
        return s.length < 2 ? "0" + s : s
    }

    function parseHexBounded(txt, maxVal) {
        let cleaned = txt.trim().replace(/^0x/i, "")
        if (cleaned.length === 0) return -1
        let val = parseInt(cleaned, 16)
        if (isNaN(val) || val < 0 || val > maxVal) return -1
        return val
    }

    // Connections to C++ backend signals
    Connections {
        target: vole

        function onErrorOccurred(title, detail, help) {
            errorDialog.dialogTitle = title
            errorDialog.detailText = detail
            errorDialog.helpText = help
            errorDialog.open()
        }

        function onInfoMessage(title, text) {
            infoDialog.dialogTitle = title
            infoDialog.bodyText = text
            infoDialog.open()
        }

        function onConfigChanged() {
            if (!startAddrInput.activeFocus)
                startAddrInput.text = toHex2(vole.startAddress)
            if (!entryPcInput.activeFocus)
                entryPcInput.text = toHex2(vole.entryPoint)
        }
    }

    // File Picker (handles Android content:// URIs through VoleController/QFile)
    FileDialog {
        id: fileDialog
        title: "Select Program File"
        nameFilters: ["Text Files (*.txt)", "All Files (*)"]
        onAccepted: {
            let content = vole.readProgramFile(selectedFile)
            if (content.length > 0) {
                codeEditor.text = content
                vole.loadFromEditor(content)
            }
        }
    }

    // Edit Register / Memory Cell Dialog
    Dialog {
        id: editByteDialog
        modal: true
        anchors.centerIn: parent
        width: Math.min(win.width - 36, 320)
        property string targetType: "reg" // "reg" or "mem"
        property int targetIndex: 0
        property string dialogTitle: ""

        background: Rectangle {
            color: win.bgCard
            border.color: win.accentBlue
            border.width: 1
            radius: 10
        }

        header: Label {
            text: editByteDialog.dialogTitle
            color: win.accentBlue
            font.bold: true
            font.pixelSize: 16
            padding: 14
        }

        contentItem: ColumnLayout {
            spacing: 10
            Label {
                text: "Enter Hex Byte (00 - FF):"
                color: win.textPrimary
                font.pixelSize: 13
            }
            TextField {
                id: editHexField
                Layout.fillWidth: true
                font.family: win.monoFont
                font.pixelSize: 18
                font.bold: true
                color: win.accentRed
                horizontalAlignment: Text.AlignHCenter
                maximumLength: 4
                inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhUppercaseOnly
                background: Rectangle {
                    color: win.bgInput
                    border.color: editHexField.activeFocus ? win.accentBlue : win.borderColor
                    radius: 6
                }
                onAccepted: editByteDialog.accept()
            }
            Label {
                id: editHintLabel
                text: ""
                color: win.accentRed
                font.pixelSize: 12
                visible: text.length > 0
            }
        }

        footer: Item {
            implicitHeight: 52
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                anchors.bottomMargin: 10
                spacing: 8
                Item { Layout.fillWidth: true }
                VoleButton {
                    text: "Cancel"
                    bgColor: "#3b4261"
                    fgColor: win.textPrimary
                    onClicked: editByteDialog.reject()
                }
                VoleButton {
                    text: "OK"
                    bgColor: win.accentBlue
                    fgColor: win.bgBase
                    onClicked: editByteDialog.accept()
                }
            }
        }

        onAccepted: {
            let ok = false
            if (targetType === "reg") {
                ok = vole.editRegister(targetIndex, editHexField.text)
            } else {
                ok = vole.editMemory(targetIndex, editHexField.text)
            }
            if (!ok) {
                editHintLabel.text = "Invalid hex byte (use 00 - FF)."
            }
        }
        onOpened: {
            editHintLabel.text = ""
            editHexField.selectAll()
            editHexField.forceActiveFocus()
        }
    }

    // Execution Error Dialog
    Dialog {
        id: errorDialog
        modal: true
        anchors.centerIn: parent
        width: Math.min(win.width - 32, 400)
        property string dialogTitle: "Error"
        property string detailText: ""
        property string helpText: ""

        background: Rectangle {
            color: win.bgCard
            border.color: win.accentRed
            border.width: 1
            radius: 10
        }

        header: Label {
            text: errorDialog.dialogTitle
            color: win.accentRed
            font.bold: true
            font.pixelSize: 16
            padding: 14
        }

        contentItem: ScrollView {
            implicitHeight: Math.min(contentHeight, 260)
            ColumnLayout {
                width: errorDialog.availableWidth
                spacing: 8
                Label {
                    Layout.fillWidth: true
                    text: errorDialog.detailText
                    color: win.textPrimary
                    font.bold: true
                    font.pixelSize: 13
                    wrapMode: Text.Wrap
                }
                Label {
                    Layout.fillWidth: true
                    visible: errorDialog.helpText.length > 0
                    text: errorDialog.helpText
                    color: win.textMuted
                    font.pixelSize: 12
                    wrapMode: Text.Wrap
                }
            }
        }

        footer: Item {
            implicitHeight: 52
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                anchors.bottomMargin: 10
                Item { Layout.fillWidth: true }
                VoleButton {
                    text: "OK"
                    bgColor: win.accentRed
                    fgColor: win.bgBase
                    onClicked: errorDialog.accept()
                }
            }
        }
    }

    // Info Dialog
    Dialog {
        id: infoDialog
        modal: true
        anchors.centerIn: parent
        width: Math.min(win.width - 36, 340)
        property string dialogTitle: "Notice"
        property string bodyText: ""

        background: Rectangle {
            color: win.bgCard
            border.color: win.accentBlue
            border.width: 1
            radius: 10
        }

        header: Label {
            text: infoDialog.dialogTitle
            color: win.accentBlue
            font.bold: true
            font.pixelSize: 16
            padding: 14
        }

        contentItem: Label {
            text: infoDialog.bodyText
            color: win.textPrimary
            font.pixelSize: 13
            wrapMode: Text.Wrap
        }

        footer: Item {
            implicitHeight: 52
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                anchors.bottomMargin: 10
                Item { Layout.fillWidth: true }
                VoleButton {
                    text: "OK"
                    bgColor: win.accentBlue
                    fgColor: win.bgBase
                    onClicked: infoDialog.accept()
                }
            }
        }
    }

    // Inline reusable components
    component VoleButton: Button {
        property string btnText: text
        property color bgColor: "#3b4261"
        property color fgColor: win.textPrimary
        property int minH: 38
        text: btnText
        implicitHeight: minH
        leftPadding: 10
        rightPadding: 10
        topPadding: 6
        bottomPadding: 6
        contentItem: Text {
            text: parent.text
            color: parent.fgColor
            font.bold: true
            font.pixelSize: 13
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
        background: Rectangle {
            radius: 6
            color: parent.down ? Qt.darker(parent.bgColor, 1.2)
                 : parent.hovered ? Qt.lighter(parent.bgColor, 1.12)
                 : parent.bgColor
            border.color: win.borderColor
            border.width: 1
        }
    }

    component VoleCard: Rectangle {
        property string title: ""
        default property alias body: bodyCol.data
        color: win.bgCard
        border.color: win.borderColor
        border.width: 1
        radius: 8
        implicitHeight: cardCol.implicitHeight + 16

        ColumnLayout {
            id: cardCol
            anchors.fill: parent
            anchors.margins: 8
            spacing: 6

            Label {
                visible: title.length > 0
                text: title
                color: win.accentBlue
                font.bold: true
                font.pixelSize: 13
            }

            ColumnLayout {
                id: bodyCol
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 6
            }
        }
    }

    // =========================================================================
    // REUSABLE SECTION ITEMS
    // =========================================================================

    Component {
        id: cpuHeaderCard
        VoleCard {
            title: "CPU Status & Current Instruction"
            RowLayout {
                Layout.fillWidth: true
                Label {
                    text: "PC: " + vole.pcHex + " (" + vole.pc + ")"
                    color: win.accentCyan
                    font.family: win.monoFont
                    font.bold: true
                    font.pixelSize: 15
                }
                Item { Layout.fillWidth: true }
                Rectangle {
                    radius: 4
                    color: vole.statusKind === "halted" ? win.accentRed
                         : vole.statusKind === "running" ? win.accentStep
                         : "#3b4261"
                    implicitWidth: statusLbl.implicitWidth + 16
                    implicitHeight: statusLbl.implicitHeight + 6
                    Label {
                        id: statusLbl
                        anchors.centerIn: parent
                        text: vole.statusText
                        color: vole.statusKind === "ready" ? win.textPrimary : win.bgBase
                        font.bold: true
                        font.pixelSize: 11
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Label {
                    text: "IR: " + vole.irHex
                    color: win.accentPurp
                    font.family: win.monoFont
                    font.bold: true
                    font.pixelSize: 14
                }
                Item { Layout.fillWidth: true }
                Label {
                    text: "Opcode: " + vole.irOpcode
                    color: win.textPrimary
                    font.family: win.monoFont
                    font.pixelSize: 13
                }
            }
            Rectangle {
                Layout.fillWidth: true
                color: win.bgBase
                border.color: win.borderColor
                radius: 5
                implicitHeight: decodedLbl.implicitHeight + 10
                Label {
                    id: decodedLbl
                    anchors.fill: parent
                    anchors.margins: 5
                    text: vole.irDecoded
                    color: win.accentAmber
                    font.family: win.monoFont
                    font.pixelSize: 12
                    wrapMode: Text.Wrap
                }
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Label {
                    text: "Set PC: 0x"
                    color: win.textPrimary
                    font.pixelSize: 12
                }
                TextField {
                    id: setPcField
                    Layout.preferredWidth: 52
                    text: win.toHex2(vole.pc)
                    font.family: win.monoFont
                    font.bold: true
                    color: win.accentRed
                    maximumLength: 2
                    horizontalAlignment: Text.AlignHCenter
                    inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhUppercaseOnly
                    background: Rectangle {
                        color: win.bgInput
                        border.color: setPcField.activeFocus ? win.accentBlue : win.borderColor
                        radius: 5
                    }
                    Connections {
                        target: vole
                        function onStateChanged() {
                            if (!setPcField.activeFocus)
                                setPcField.text = win.toHex2(vole.pc)
                        }
                    }
                }
                VoleButton {
                    text: "Apply"
                    minH: 32
                    onClicked: {
                        let v = win.parseHexBounded(setPcField.text, 254)
                        if (v >= 0) vole.setPc(v)
                    }
                }
                VoleButton {
                    text: "00"
                    minH: 32
                    onClicked: vole.setPc(0)
                }
                VoleButton {
                    text: "01"
                    minH: 32
                    onClicked: vole.setPc(1)
                }
                Item { Layout.fillWidth: true }
            }
        }
    }

    // Shared Program Editor content
    Item {
        id: sharedEditorPane
        ColumnLayout {
            anchors.fill: parent
            spacing: 8

            VoleCard {
                Layout.fillWidth: true
                title: "Load Settings & File"

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    VoleButton {
                        text: "Browse File..."
                        bgColor: "#3b4261"
                        onClicked: fileDialog.open()
                    }
                    Label {
                        Layout.fillWidth: true
                        text: vole.loadedFileName.length > 0 ? vole.loadedFileName : "No file selected"
                        color: win.textMuted
                        font.pixelSize: 12
                        elide: Text.ElideMiddle
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Label { text: "Load 0x:"; color: win.textPrimary; font.pixelSize: 12 }
                    TextField {
                        id: startAddrInput
                        Layout.preferredWidth: 50
                        text: win.toHex2(vole.startAddress)
                        font.family: win.monoFont
                        font.bold: true
                        color: win.accentRed
                        maximumLength: 2
                        horizontalAlignment: Text.AlignHCenter
                        inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhUppercaseOnly
                        background: Rectangle {
                            color: win.bgInput
                            border.color: startAddrInput.activeFocus ? win.accentBlue : win.borderColor
                            radius: 5
                        }
                        onEditingFinished: {
                            let v = win.parseHexBounded(text, 254)
                            if (v >= 0) vole.startAddress = v
                            text = win.toHex2(vole.startAddress)
                        }
                    }
                    Label { text: "PC 0x:"; color: win.textPrimary; font.pixelSize: 12 }
                    TextField {
                        id: entryPcInput
                        Layout.preferredWidth: 50
                        text: win.toHex2(vole.entryPoint)
                        font.family: win.monoFont
                        font.bold: true
                        color: win.accentRed
                        maximumLength: 2
                        horizontalAlignment: Text.AlignHCenter
                        inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhUppercaseOnly
                        background: Rectangle {
                            color: win.bgInput
                            border.color: entryPcInput.activeFocus ? win.accentBlue : win.borderColor
                            radius: 5
                        }
                        onEditingFinished: {
                            let v = win.parseHexBounded(text, 254)
                            if (v >= 0) vole.entryPoint = v
                            text = win.toHex2(vole.entryPoint)
                        }
                    }
                    Item { Layout.fillWidth: true }
                    Label {
                        text: "Speed: " + vole.speedMs + "ms"
                        color: win.textMuted
                        font.pixelSize: 11
                    }
                }

                Slider {
                    Layout.fillWidth: true
                    from: 20
                    to: 1000
                    stepSize: 10
                    value: vole.speedMs
                    onMoved: vole.speedMs = Math.round(value)
                }
            }

            VoleCard {
                Layout.fillWidth: true
                Layout.fillHeight: true
                title: "Program Editor"

                ComboBox {
                    id: sampleCombo
                    Layout.fillWidth: true
                    model: vole.sampleNames()
                    background: Rectangle {
                        color: win.bgInput
                        border.color: win.borderColor
                        radius: 5
                    }
                    contentItem: Text {
                        text: sampleCombo.displayText
                        color: win.accentRed
                        font.family: win.monoFont
                        font.bold: true
                        font.pixelSize: 12
                        verticalAlignment: Text.AlignVCenter
                        leftPadding: 8
                        elide: Text.ElideRight
                    }
                    delegate: ItemDelegate {
                        width: sampleCombo.width
                        highlighted: sampleCombo.highlightedIndex === index
                        contentItem: Text {
                            text: modelData
                            color: highlighted ? win.bgBase : win.textPrimary
                            font.family: win.monoFont
                            font.pixelSize: 12
                            elide: Text.ElideRight
                            verticalAlignment: Text.AlignVCenter
                        }
                        background: Rectangle {
                            color: highlighted ? win.accentBlue : win.bgCard
                        }
                    }
                    popup: Popup {
                        y: sampleCombo.height
                        width: sampleCombo.width
                        implicitHeight: Math.min(contentItem.implicitHeight + 2, 260)
                        padding: 1
                        contentItem: ListView {
                            clip: true
                            implicitHeight: contentHeight
                            model: sampleCombo.popup.visible ? sampleCombo.delegateModel : null
                            currentIndex: sampleCombo.highlightedIndex
                        }
                        background: Rectangle {
                            color: win.bgCard
                            border.color: win.accentBlue
                            radius: 5
                        }
                    }
                    onActivated: function(idx) {
                        if (idx > 0) {
                            codeEditor.text = vole.sampleCode(idx)
                            vole.applySampleDefaults(idx)
                            startAddrInput.text = win.toHex2(vole.startAddress)
                            entryPcInput.text = win.toHex2(vole.entryPoint)
                        }
                    }
                }

                ScrollView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 160
                    background: Rectangle {
                        color: win.bgInput
                        border.color: win.borderColor
                        radius: 6
                    }
                    TextArea {
                        id: codeEditor
                        placeholderText: "; Write Brookshear hex instructions here\n; Example:\n2105 ; R1 = 5\n2203 ; R2 = 3\n5312 ; R3 = R1 + R2\n33FF ; Screen = R3\nC000 ; Halt"
                        placeholderTextColor: win.textMuted
                        color: win.textPrimary
                        font.family: win.monoFont
                        font.pixelSize: 13
                        selectionColor: "#3d59a1"
                        selectByMouse: true
                        inputMethodHints: Qt.ImhNoPredictiveText
                        background: Rectangle { color: "transparent" }
                    }
                }

                VoleButton {
                    Layout.fillWidth: true
                    text: "Load Code into Machine"
                    bgColor: win.accentBlue
                    fgColor: win.bgBase
                    onClicked: {
                        let s = win.parseHexBounded(startAddrInput.text, 254)
                        let p = win.parseHexBounded(entryPcInput.text, 254)
                        if (s >= 0) vole.startAddress = s
                        if (p >= 0) vole.entryPoint = p
                        vole.detectHeadersFromCode(codeEditor.text)
                        vole.loadFromEditor(codeEditor.text)
                    }
                }
            }
        }
    }

    // Shared Screen Output pane
    Component {
        id: screenOutputComp
        VoleCard {
            title: "Screen Output (0xFF & 0x00)"
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Label {
                    Layout.fillWidth: true
                    text: "FF: " + vole.screenFFHex + " (" + vole.screenFFAscii + ")  |  00: " + vole.screen00Hex + " (" + vole.screen00Ascii + ")"
                    color: win.textPrimary
                    font.family: win.monoFont
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }
                VoleButton {
                    text: "Clear"
                    minH: 28
                    onClicked: vole.clearScreen()
                }
            }
            ScrollView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 72
                background: Rectangle {
                    color: win.bgInput
                    border.color: win.borderColor
                    radius: 6
                }
                TextArea {
                    readOnly: true
                    text: vole.screenTerminal
                    placeholderText: "Output from writes to 0xFF or 0x00 appears here..."
                    placeholderTextColor: win.textMuted
                    color: win.accentGreen
                    font.family: win.monoFont
                    font.pixelSize: 12
                    wrapMode: Text.Wrap
                    background: Rectangle { color: "transparent" }
                }
            }
        }
    }

    // Shared Registers list component
    Component {
        id: registersComp
        VoleCard {
            title: "Registers (R0 - RF)  •  Tap to edit"

            // Table Header
            Rectangle {
                Layout.fillWidth: true
                height: 28
                color: win.bgInput
                border.color: win.borderColor
                radius: 4
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 6
                    anchors.rightMargin: 6
                    spacing: 4
                    Label { Layout.preferredWidth: 44; text: "Reg"; color: win.accentBlue; font.bold: true; font.family: win.monoFont; font.pixelSize: 12; horizontalAlignment: Text.AlignHCenter }
                    Label { Layout.preferredWidth: 50; text: "Hex"; color: win.accentBlue; font.bold: true; font.family: win.monoFont; font.pixelSize: 12; horizontalAlignment: Text.AlignHCenter }
                    Label { Layout.preferredWidth: 54; text: "Dec"; color: win.accentBlue; font.bold: true; font.family: win.monoFont; font.pixelSize: 12; horizontalAlignment: Text.AlignRight }
                    Label { Layout.fillWidth: true; text: "Float (Brookshear)"; color: win.accentBlue; font.bold: true; font.family: win.monoFont; font.pixelSize: 12; horizontalAlignment: Text.AlignRight }
                }
            }

            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                model: vole.registers
                spacing: 2
                delegate: Rectangle {
                    width: ListView.view.width
                    height: 36
                    radius: 4
                    color: modelData.changed ? win.changedBg
                         : (index % 2 === 0 ? win.bgInput : "#202436")
                    border.color: modelData.changed ? win.accentAmber : win.gridLine
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 6
                        anchors.rightMargin: 6
                        spacing: 4
                        Label { Layout.preferredWidth: 44; text: modelData.name; color: win.accentCyan; font.bold: true; font.family: win.monoFont; font.pixelSize: 13; horizontalAlignment: Text.AlignHCenter }
                        Label { Layout.preferredWidth: 50; text: modelData.hex; color: win.textPrimary; font.bold: true; font.family: win.monoFont; font.pixelSize: 13; horizontalAlignment: Text.AlignHCenter }
                        Label { Layout.preferredWidth: 54; text: modelData.dec; color: win.textPrimary; font.family: win.monoFont; font.pixelSize: 13; horizontalAlignment: Text.AlignRight }
                        Label { Layout.fillWidth: true; text: modelData.flt; color: win.accentAmber; font.family: win.monoFont; font.pixelSize: 13; horizontalAlignment: Text.AlignRight }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            editByteDialog.targetType = "reg"
                            editByteDialog.targetIndex = modelData.index
                            editByteDialog.dialogTitle = "Edit Register " + modelData.name
                            editHexField.text = modelData.hex
                            editByteDialog.open()
                        }
                    }
                }
            }
        }
    }

    // Shared Memory Grid component (scrollable 16x16 grid with headers)
    Component {
        id: memoryComp
        VoleCard {
            title: "Memory (256 Bytes)  •  Tap cell to edit"

            Label {
                Layout.fillWidth: true
                text: "Blue = PC  |  Purple = Screen 0xFF  |  Amber = Modified"
                color: win.textMuted
                font.pixelSize: 11
                elide: Text.ElideRight
            }

            Flickable {
                id: memFlick
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                readonly property int cellSize: Math.max(30, Math.floor((width - 34) / 16))
                contentWidth: Math.max(width, 30 + cellSize * 16)
                contentHeight: 24 + cellSize * 16
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    spacing: 0
                    // Column headers
                    Row {
                        spacing: 0
                        Rectangle {
                            width: 30; height: 22
                            color: win.bgCard
                            border.color: win.borderColor
                        }
                        Repeater {
                            model: 16
                            Rectangle {
                                width: memFlick.cellSize; height: 22
                                color: win.bgCard
                                border.color: win.borderColor
                                Label {
                                    anchors.centerIn: parent
                                    text: index.toString(16).toUpperCase()
                                    color: win.accentBlue
                                    font.family: win.monoFont
                                    font.bold: true
                                    font.pixelSize: 11
                                }
                            }
                        }
                    }

                    // 16 Rows
                    Row {
                        spacing: 0
                        // Row headers
                        Column {
                            spacing: 0
                            Repeater {
                                model: 16
                                Rectangle {
                                    width: 30; height: memFlick.cellSize
                                    color: win.bgCard
                                    border.color: win.borderColor
                                    Label {
                                        anchors.centerIn: parent
                                        text: win.toHex2(index * 16)
                                        color: win.accentBlue
                                        font.family: win.monoFont
                                        font.bold: true
                                        font.pixelSize: 10
                                    }
                                }
                            }
                        }

                        // 256 Data cells
                        Grid {
                            columns: 16
                            spacing: 0
                            Repeater {
                                model: vole.memory
                                Rectangle {
                                    width: memFlick.cellSize
                                    height: memFlick.cellSize
                                    border.color: win.gridLine
                                    border.width: 1
                                    color: modelData.isPcHigh ? win.pcHighBg
                                         : modelData.isPcLow ? win.pcLowBg
                                         : modelData.isScreen ? win.screenCellBg
                                         : modelData.changed ? win.changedBg
                                         : win.bgInput

                                    Label {
                                        anchors.centerIn: parent
                                        text: modelData.hex
                                        color: modelData.isPcHigh || modelData.isPcLow ? "#ffffff"
                                             : modelData.isScreen ? "#ffdc64"
                                             : win.textPrimary
                                        font.family: win.monoFont
                                        font.bold: modelData.isPcHigh || modelData.isPcLow || modelData.changed
                                        font.pixelSize: memFlick.cellSize >= 34 ? 12 : 10
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: {
                                            editByteDialog.targetType = "mem"
                                            editByteDialog.targetIndex = modelData.address
                                            editByteDialog.dialogTitle = "Edit Memory 0x" + modelData.addrHex
                                            editHexField.text = modelData.hex
                                            editByteDialog.open()
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Shared Execution Trace pane
    Component {
        id: traceComp
        VoleCard {
            title: "Execution Trace"
            ScrollView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                background: Rectangle {
                    color: win.bgInput
                    border.color: win.borderColor
                    radius: 6
                }
                TextArea {
                    readOnly: true
                    text: vole.traceLog
                    color: win.textPrimary
                    font.family: win.monoFont
                    font.pixelSize: 12
                    wrapMode: Text.Wrap
                    background: Rectangle { color: "transparent" }
                }
            }
            VoleButton {
                Layout.fillWidth: true
                text: "Clear Trace Log"
                onClicked: vole.clearLog()
            }
        }
    }

    // =========================================================================
    // MAIN LAYOUT (Responsive Mobile Tabs vs Wide Desktop 3-Column)
    // =========================================================================
    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: Qt.platform.os === "android" ? 8 : 6
        anchors.bottomMargin: Qt.platform.os === "android" ? 8 : 6
        anchors.leftMargin: 8
        anchors.rightMargin: 8
        spacing: 8

        // Top execution bar (always accessible)
        Rectangle {
            Layout.fillWidth: true
            color: win.bgCard
            border.color: win.borderColor
            border.width: 1
            radius: 8
            implicitHeight: execRow.implicitHeight + 12

            RowLayout {
                id: execRow
                anchors.fill: parent
                anchors.margins: 6
                spacing: 6

                VoleButton {
                    Layout.fillWidth: true
                    text: "Step"
                    bgColor: win.accentStep
                    fgColor: win.bgBase
                    onClicked: vole.step()
                }
                VoleButton {
                    Layout.fillWidth: true
                    text: vole.isRunning ? "Pause" : "Run"
                    bgColor: win.accentGreen
                    fgColor: win.bgBase
                    onClicked: vole.toggleRun()
                }
                VoleButton {
                    Layout.fillWidth: true
                    text: "To Halt"
                    bgColor: win.accentPurp
                    fgColor: win.bgBase
                    onClicked: vole.runToHalt()
                }
                VoleButton {
                    Layout.fillWidth: true
                    text: "Reset"
                    bgColor: win.accentRed
                    fgColor: win.bgBase
                    onClicked: vole.reset()
                }
            }
        }

        // PHONE / NARROW LAYOUT: Tabbed
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !win.isWide
            spacing: 6

            Loader {
                Layout.fillWidth: true
                active: !win.isWide
                sourceComponent: cpuHeaderCard
            }

            TabBar {
                id: mobileTabs
                Layout.fillWidth: true
                background: Rectangle { color: "transparent" }

                Repeater {
                    model: ["Code", "Memory", "Regs", "Trace"]
                    TabButton {
                        text: modelData
                        contentItem: Text {
                            text: parent.text
                            color: parent.checked ? win.accentBlue : win.textMuted
                            font.bold: parent.checked
                            font.pixelSize: 13
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                        background: Rectangle {
                            color: parent.checked ? win.bgCard : win.bgInput
                            border.color: parent.checked ? win.accentBlue : win.borderColor
                            radius: 6
                        }
                    }
                }
            }

            StackLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                currentIndex: mobileTabs.currentIndex

                // Tab 0: Code + Screen Output
                Flickable {
                    clip: true
                    contentWidth: width
                    contentHeight: codeCol.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds
                    ColumnLayout {
                        id: codeCol
                        width: parent.width
                        spacing: 8
                        Item {
                            id: mobileEditorSlot
                            Layout.fillWidth: true
                            Layout.preferredHeight: 400
                            onVisibleChanged: {
                                if (visible && !win.isWide) {
                                    sharedEditorPane.parent = mobileEditorSlot
                                    sharedEditorPane.anchors.fill = mobileEditorSlot
                                }
                            }
                            Component.onCompleted: {
                                if (!win.isWide) {
                                    sharedEditorPane.parent = mobileEditorSlot
                                    sharedEditorPane.anchors.fill = mobileEditorSlot
                                }
                            }
                        }
                        Loader {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 150
                            active: !win.isWide
                            sourceComponent: screenOutputComp
                        }
                    }
                }

                // Tab 1: Memory + Screen Output
                ColumnLayout {
                    spacing: 8
                    Loader {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        active: !win.isWide
                        sourceComponent: memoryComp
                    }
                    Loader {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 140
                        active: !win.isWide
                        sourceComponent: screenOutputComp
                    }
                }

                // Tab 2: Registers
                Loader {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    active: !win.isWide
                    sourceComponent: registersComp
                }

                // Tab 3: Execution Trace
                Loader {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    active: !win.isWide
                    sourceComponent: traceComp
                }
            }
        }

        // WIDE / DESKTOP / TABLET LAYOUT: 3-Column
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: win.isWide
            spacing: 8

            // Left column: CPU + Registers
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 3
                spacing: 8
                Loader {
                    Layout.fillWidth: true
                    active: win.isWide
                    sourceComponent: cpuHeaderCard
                }
                Loader {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    active: win.isWide
                    sourceComponent: registersComp
                }
            }

            // Center column: Memory + Screen Output
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 5
                spacing: 8
                Loader {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: 3
                    active: win.isWide
                    sourceComponent: memoryComp
                }
                Loader {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: 1
                    active: win.isWide
                    sourceComponent: screenOutputComp
                }
            }

            // Right column: Editor + Trace tabs
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 4
                spacing: 6

                TabBar {
                    id: desktopRightTabs
                    Layout.fillWidth: true
                    background: Rectangle { color: "transparent" }
                    Repeater {
                        model: ["Program Editor", "Execution Trace"]
                        TabButton {
                            text: modelData
                            contentItem: Text {
                                text: parent.text
                                color: parent.checked ? win.accentBlue : win.textMuted
                                font.bold: parent.checked
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                            background: Rectangle {
                                color: parent.checked ? win.bgCard : win.bgInput
                                border.color: parent.checked ? win.accentBlue : win.borderColor
                                radius: 6
                            }
                        }
                    }
                }

                StackLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    currentIndex: desktopRightTabs.currentIndex

                    Item {
                        id: desktopEditorSlot
                        onVisibleChanged: {
                            if (visible && win.isWide) {
                                sharedEditorPane.parent = desktopEditorSlot
                                sharedEditorPane.anchors.fill = desktopEditorSlot
                            }
                        }
                    }

                    Loader {
                        active: win.isWide
                        sourceComponent: traceComp
                    }
                }
            }
        }

        // Bottom status strip
        Label {
            Layout.fillWidth: true
            text: vole.statusMessage
            color: win.textMuted
            font.pixelSize: 11
            elide: Text.ElideRight
        }
    }

    onIsWideChanged: {
        if (isWide) {
            sharedEditorPane.parent = desktopEditorSlot
            sharedEditorPane.anchors.fill = desktopEditorSlot
        } else {
            sharedEditorPane.parent = mobileEditorSlot
            sharedEditorPane.anchors.fill = mobileEditorSlot
        }
    }
    Component.onCompleted: {
        if (isWide) {
            sharedEditorPane.parent = desktopEditorSlot
            sharedEditorPane.anchors.fill = desktopEditorSlot
        } else {
            sharedEditorPane.parent = mobileEditorSlot
            sharedEditorPane.anchors.fill = mobileEditorSlot
        }
    }
}
