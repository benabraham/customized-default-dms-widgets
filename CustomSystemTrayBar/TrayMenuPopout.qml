import QtQuick
import qs.Widgets

// Custom: plugin-local copy of upstream's TrayMenuPopout.qml; `tray` is untyped because
// upstream types it as SystemTrayBar, which this plugin's root is not.
DPopout {
    required property var tray
    readonly property bool openedByHover: tray.trayMenuOpenedByHover

    layerNamespace: "dms:tray-menu"
    screen: tray.parentScreen
    popupWidth: tray.trayMenuWidth
    popupHeight: tray.trayMenuHeight
    content: tray.trayMenuContent
    contentHandlesKeys: true
    onOpened: {
        contentLoader.item?.entryStack?.clear();
        contentLoader.item?.forceActiveFocus();
    }
}
