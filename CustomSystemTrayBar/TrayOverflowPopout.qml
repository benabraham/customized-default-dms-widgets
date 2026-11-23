import QtQuick
import qs.Widgets

// Custom: plugin-local copy of upstream's TrayOverflowPopout.qml; `tray` is untyped because
// upstream types it as SystemTrayBar, which this plugin's root is not.
DPopout {
    required property var tray

    layerNamespace: "dms:tray-overflow"
    screen: tray.parentScreen
    popupWidth: tray.overflowRawWidth
    popupHeight: tray.overflowRawHeight
    content: tray.overflowContent
}
