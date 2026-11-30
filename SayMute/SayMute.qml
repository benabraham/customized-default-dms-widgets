import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Modules.Plugins
import qs.DCommon.Widgets

// Not a copy of an upstream widget: a toggle for ~/.local/bin/say-mute (~/nixos/scripts/say-mute.sh).
// The state file "1"/"0" in $XDG_RUNTIME_DIR is the single source of truth; this pill only
// watches it, so a toggle from a key or a shell shows here too.
BasePill {
    id: root

    property var widgetData: null
    property bool muted: false
    readonly property string sayMute: Quickshell.env("HOME") + "/.local/bin/say-mute"

    function readState() {
        root.muted = stateFile.text().trim() === "1";
    }

    FileView {
        id: stateFile
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/say-mute"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.readState()
    }

    Process {
        id: initProc
        command: [root.sayMute, "init"]
        running: true
        onExited: stateFile.reload()
    }

    Process {
        id: toggleProc
        command: [root.sayMute, "toggle"]
        onExited: stateFile.reload()
    }

    content: Component {
        Item {
            implicitWidth: icon.width
            implicitHeight: root.contentThickness

            DIcon {
                id: icon
                anchors.centerIn: parent
                name: root.muted ? "voice_over_off" : "record_voice_over"
                size: Theme.barIconSize(root.barThickness, -4, root.barConfig?.maximizeWidgetIcons, root.barConfig?.iconScale)
                filled: root.muted
                color: root.muted ? Theme.error : Theme.widgetTextColor
            }
        }
    }

    onClicked: {
        if (!toggleProc.running)
            toggleProc.running = true;
    }
}
