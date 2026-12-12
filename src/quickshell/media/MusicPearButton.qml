import QtQuick
import QtQuick.Layouts
import "../"
import "../reusables"

// Botão pequeno das ações do Pear (curtir, não curtir, salvar, compartilhar).
// Fica apagado quando o player da janela não é o Pear ou o API Server está desligado.
IconButton {
    required property var root
    property bool isOn: false
    Layout.preferredWidth: root.s(30)
    Layout.preferredHeight: root.s(30)
    Layout.alignment: Qt.AlignVCenter
    cornerRadius: ThemeBackend.borderRadius
    iconFontSize: root.s(14)
    enabled: root.pearReady
    opacity: root.pearReady ? 1.0 : 0.35
    accentColor: isOn ? Qt.alpha(ThemeBackend.mauve || "#cba6f7", 0.18) : "transparent"
    textColor: isOn ? (ThemeBackend.mauve || "#cba6f7") : (isHoveredOrHighlighted ? (ThemeBackend.text || "#cdd6f4") : (ThemeBackend.subtext0 || "#a6adc8"))
    Behavior on opacity { NumberAnimation { duration: 250 } }
}
