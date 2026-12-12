pragma Singleton
import QtQuick
import "../../"

ScreenToggleController {
    id: root

    // Tab the clipboard opens on: "history" or "emoji"
    property string requestedTab: "history"
    property int revision: 0

    JsonStreamProcess {
        active: true
        command: ["serpantinum-core", "watch", "clipboard"]
        onMessage: root.revision++
    }
}
