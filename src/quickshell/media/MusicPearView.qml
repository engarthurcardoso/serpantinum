import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import "../"
import "../reusables"

// Aba do Pear (índice 0): a fila "A seguir", ou o convite para abrir o Pear.
Item {
    id: pearView
    required property var root
    anchors.top: parent.top
    anchors.bottom: parent.bottom
    width: parent.width
    x: root.bottomSectionSwitch.currentIndex === 0 ? 0 : -parent.width - root.s(24)
    opacity: root.bottomSectionSwitch.currentIndex === 0 ? 1.0 : 0.0
    visible: opacity > 0.0
    clip: true

    Behavior on x { NumberAnimation { duration: 400; easing.type: Easing.OutQuart } }
    Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

    // Pear fechado (ou com o API Server desligado)
    ColumnLayout {
        anchors.centerIn: parent
        spacing: root.s(8)
        visible: !PearApi.online

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: "󰝚"
            font.family: ThemeBackend.iconFont
            font.pixelSize: root.s(28)
            color: ThemeBackend.mauve || "#cba6f7"
        }
        Text {
            Layout.alignment: Qt.AlignHCenter
            text: "O Pear está fechado"
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.s(14)
            font.bold: true
            color: ThemeBackend.text || "#cdd6f4"
        }
        Text {
            Layout.alignment: Qt.AlignHCenter
            text: "Abra por aqui para tocar e controlar suas músicas."
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.s(12)
            color: ThemeBackend.subtext0 || "#a6adc8"
        }
        ClickButton {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: root.s(4)
            Layout.preferredHeight: root.s(30)
            cornerRadius: ThemeBackend.borderRadius
            horizontalPadding: root.s(16)
            buttonIcon: "󰐥"
            buttonText: "Abrir o Pear"
            textFontSize: root.s(12)
            iconFontSize: root.s(13)
            accentColor: ThemeBackend.mauve || "#cba6f7"
            textColor: ThemeBackend.base || "#1e1e2e"
            onClicked: PearApi.launch()
        }
    }

    // Pear aberto: a fila "A seguir"
    ColumnLayout {
        anchors.fill: parent
        spacing: root.s(6)
        visible: PearApi.online

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: "A seguir"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(13)
                font.bold: true
                color: ThemeBackend.text || "#cdd6f4"
            }
            Item { Layout.fillWidth: true }
            Text {
                text: PearApi.queue.length > 0 ? PearApi.queue.length + " músicas" : ""
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(11.5)
                color: ThemeBackend.subtext0 || "#a6adc8"
            }
        }

        ListView {
            id: pearQueueList
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: root.s(2)
            boundsBehavior: Flickable.StopAtBounds
            model: PearApi.queue

            function centerCurrent() {
                if (PearApi.currentIndex >= 0 && PearApi.currentIndex < count)
                    positionViewAtIndex(PearApi.currentIndex, ListView.Beginning);
            }
            onCountChanged: centerCurrent()
            Connections {
                target: PearApi
                function onCurrentIndexChanged() { pearQueueList.centerCurrent(); }
            }

            delegate: Rectangle {
                id: queueRow
                required property var modelData
                width: ListView.view.width
                height: pearView.root.s(46)
                radius: ThemeBackend.borderRadius * 0.6
                color: modelData.selected
                    ? Qt.alpha(ThemeBackend.mauve || "#cba6f7", 0.16)
                    : (rowMouse.containsMouse ? Qt.alpha(ThemeBackend.surface0 || "#313244", 0.8) : "transparent")
                Behavior on color { ColorAnimation { duration: 160 } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: pearView.root.s(6)
                    anchors.rightMargin: pearView.root.s(10)
                    spacing: pearView.root.s(10)

                    Rectangle {
                        Layout.preferredWidth: pearView.root.s(34)
                        Layout.preferredHeight: pearView.root.s(34)
                        radius: pearView.root.s(6)
                        color: ThemeBackend.surface0 || "#313244"
                        clip: true
                        Image {
                            anchors.fill: parent
                            source: queueRow.modelData.thumb
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            sourceSize.width: pearView.root.s(68)
                            sourceSize.height: pearView.root.s(68)
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Text {
                            Layout.fillWidth: true
                            text: queueRow.modelData.title
                            elide: Text.ElideRight
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: pearView.root.s(12.5)
                            font.bold: true
                            color: queueRow.modelData.selected ? (ThemeBackend.mauve || "#cba6f7") : (ThemeBackend.text || "#cdd6f4")
                        }
                        Text {
                            Layout.fillWidth: true
                            text: queueRow.modelData.artist
                            elide: Text.ElideRight
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: pearView.root.s(11)
                            color: ThemeBackend.subtext0 || "#a6adc8"
                        }
                    }

                    Text {
                        text: queueRow.modelData.selected ? "󱐨" : queueRow.modelData.duration
                        font.family: queueRow.modelData.selected ? ThemeBackend.iconFont : ThemeBackend.fontFamily
                        font.pixelSize: pearView.root.s(queueRow.modelData.selected ? 14 : 11)
                        color: queueRow.modelData.selected ? (ThemeBackend.mauve || "#cba6f7") : (ThemeBackend.subtext0 || "#a6adc8")
                    }
                }

                MouseArea {
                    id: rowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (!queueRow.modelData.selected) PearApi.playQueueItem(queueRow.modelData.index)
                }
            }
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            visible: PearApi.queue.length === 0
            text: "A fila está vazia"
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.s(12)
            color: ThemeBackend.subtext0 || "#a6adc8"
        }
    }
}
