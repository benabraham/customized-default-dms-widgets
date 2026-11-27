import QtQuick
import qs.Common
import qs.Services
import qs.Modules.DBar.Widgets
import qs.DCommon.Widgets

// Custom: shared base of the Custom*Monitor / Custom*Temperature / CustomGpu* plugins.
// Not a plugin: lives in a hidden directory, which PluginService's folder scan skips.
// - Opens the process list on click. Built-ins get that from SurfaceWidgetFactory's
//   openWidgetPopout; plugins are not wired there, so this repeats its click path.
// - Pads numbers with figure spaces (U+2007), so digits stay put as values change.
// - Holds the first GPU in DgopService when holdsGpu is set: dgop reports live GPU stats only for
//   held GPUs, and plugin bar entries carry no pciId.
// - Bumps dataVersion when this plugin's PluginService data changes; bindings read it.
MonitorPill {
    id: root

    property string pluginId: ""
    property string triggerSource: ""
    property bool holdsGpu: false
    property int dataVersion: 0
    property bool pendingOpen: false
    property string heldPciId: ""

    readonly property var gpu: holdsGpu ? (DgopService.availableGpus?.[0] ?? null) : null
    readonly property string gpuPciId: gpu?.pciId ?? ""

    popoutTarget: PopoutService.processListPopoutLoader?.item ?? null
    onActivated: openProcessList()

    // Custom: copy of MonitorPill's content with tabular figures ("tnum") on every number, like
    // CustomNetworkMonitor. MonitorPill's own NumericText items can't be reached from outside.
    content: Component {
        Item {
            implicitWidth: root.isVerticalOrientation ? root.contentThickness : row.implicitWidth
            implicitHeight: root.isVerticalOrientation ? column.implicitHeight : row.implicitHeight

            Column {
                id: column
                visible: root.isVerticalOrientation
                anchors.centerIn: parent
                spacing: Theme.hairline(root.dpr)

                DIcon {
                    name: root.iconName
                    size: root.iconSize
                    color: root.levelColor
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                NumericText {
                    text: root.verticalText
                    font.pixelSize: root.textSize
                    font.features: {
                        "tnum": 1
                    }
                    color: root.contentColor
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                NumericText {
                    visible: root.verticalSecondaryText !== ""
                    text: root.verticalSecondaryText
                    font.pixelSize: root.textSize
                    font.features: {
                        "tnum": 1
                    }
                    color: Theme.surfaceVariantText
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }

            Row {
                id: row
                visible: !root.isVerticalOrientation
                anchors.centerIn: parent
                spacing: Theme.spacingXS

                DIcon {
                    name: root.iconName
                    size: root.iconSize
                    color: root.levelColor
                    anchors.verticalCenter: parent.verticalCenter
                }

                StyledText {
                    visible: root.horizontalLabel !== ""
                    text: root.horizontalLabel
                    font.pixelSize: root.textSize
                    color: root.contentColor
                    elide: Text.ElideNone
                    wrapMode: Text.NoWrap
                    anchors.verticalCenter: parent.verticalCenter
                }

                NumericText {
                    text: root.horizontalText
                    reserveText: root.minimumWidth ? root.reserveText : ""
                    font.pixelSize: root.textSize
                    font.features: {
                        "tnum": 1
                    }
                    color: root.contentColor
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }
    }

    function pad(value, digits) {
        return String(value).padStart(digits, " ");
    }

    function option(key, defaultValue) {
        return PluginService.loadPluginData(pluginId, key, defaultValue);
    }

    function openProcessList() {
        const loader = PopoutService.processListPopoutLoader;
        if (!loader)
            return;
        loader.active = true;
        if (!loader.item) {
            pendingOpen = true;
            return;
        }
        showPopout(loader.item);
    }

    function showPopout(popout) {
        if (popout.setBarContext) {
            const edge = root.axis?.edge;
            const barPosition = edge === "left" ? 2 : (edge === "right" ? 3 : (edge === "top" ? 0 : 1));
            popout.setBarContext(barPosition, root.barConfig?.bottomGap ?? 0);
        }
        root.positionPopout(popout);
        if (typeof popout.prepareForTrigger === "function")
            popout.prepareForTrigger(root.triggerSource, "click");
        PopoutManager.requestPopout(popout, undefined, root.triggerSource);
    }

    Connections {
        target: root.pendingOpen ? PopoutService.processListPopoutLoader : null
        function onLoaded() {
            root.pendingOpen = false;
            const popout = PopoutService.processListPopoutLoader?.item;
            if (popout)
                root.showPopout(popout);
        }
    }

    // pluginDataChanged carries only the plugin id.
    Connections {
        target: PluginService
        function onPluginDataChanged(pluginId) {
            if (pluginId === root.pluginId)
                root.dataVersion++;
        }
    }

    function holdGpu() {
        if (gpuPciId === heldPciId)
            return;
        if (heldPciId)
            DgopService.removeGpuPciId(heldPciId);
        heldPciId = gpuPciId;
        if (heldPciId)
            DgopService.addGpuPciId(heldPciId);
    }

    onGpuPciIdChanged: holdGpu()
    Component.onCompleted: holdGpu()
    Component.onDestruction: {
        if (heldPciId)
            DgopService.removeGpuPciId(heldPciId);
    }
}
