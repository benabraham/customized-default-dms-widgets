import QtQuick
import qs.Common
import qs.Modules.Plugins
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
BasePill {
    id: root

    // Custom: was upstream's MonitorPill, removed with the single System Monitor widget (#4377).
    // Same properties as before; each value is drawn by upstream's SysmonBarItem in its "icon" style.
    property var widgetData: null
    property var dgopModules: null
    property string iconName: ""
    property real level: 0
    property real warnLevel: 0
    property real dangerLevel: 0
    property string verticalText: "--"
    property string verticalSecondaryText: ""
    property string horizontalText: "--"
    // Always reserved: upstream's minimumWidth option, default true, went away with MonitorPill.
    property string reserveText: ""
    property string sortKey: ""
    readonly property real iconSize: Theme.barIconSize(barThickness, undefined, barConfig?.maximizeWidgetIcons, barConfig?.iconScale)
    readonly property real textSize: Theme.barTextSize(barThickness, barConfig?.fontScale, barConfig?.maximizeWidgetText)
    // SysmonBarItem's tone scale: 0 normal, 1 warning, 2 danger.
    readonly property int levelIndex: level > dangerLevel ? 2 : (level > warnLevel ? 1 : 0)
    readonly property var items: {
        const main = {
            "main": true,
            "plain": true,
            "icon": iconName,
            "text": horizontalText,
            "vtext": verticalText,
            "reserve": reserveText,
            "level": levelIndex
        };
        if (!isVerticalOrientation || verticalSecondaryText === "")
            return [main];
        return [main, {
                "plain": true,
                "muted": true,
                "text": "",
                "vtext": verticalSecondaryText
            }];
    }

    property string pluginId: ""
    property string triggerSource: ""
    property bool holdsGpu: false
    property int dataVersion: 0
    property bool pendingOpen: false
    property string heldPciId: ""

    readonly property var gpu: holdsGpu ? (DgopService.availableGpus?.[0] ?? null) : null
    readonly property string gpuPciId: gpu?.pciId ?? ""

    popoutTarget: PopoutService.processListPopoutLoader?.item ?? null

    Ref {
        service: DgopService
        modules: root.dgopModules
        active: root.visible && root.enabled && (root.Window.window?.visible ?? false)
    }

    content: Component {
        Item {
            implicitWidth: root.isVerticalOrientation ? root.contentThickness : layout.implicitWidth
            implicitHeight: layout.implicitHeight

            Column {
                id: layout
                anchors.centerIn: parent
                spacing: Theme.hairline(root.dpr)

                Repeater {
                    model: root.items.length

                    SysmonBarItem {
                        required property int index

                        anchors.horizontalCenter: parent.horizontalCenter
                        value: root.items[index] ?? ({})
                        vertical: root.isVerticalOrientation
                        iconSize: root.iconSize
                        textSize: root.textSize
                        thickness: root.widgetThickness
                        dpr: root.dpr
                        textColor: root.contentColor

                        // Custom: tabular figures on the number, like CustomNetworkMonitor.
                        // SysmonBarItem's NumericText has no id, so find it by its reserveText.
                        Component.onCompleted: {
                            for (const child of children) {
                                if (child.reserveText !== undefined)
                                    child.font.features = {
                                        "tnum": 1
                                    };
                            }
                        }
                    }
                }
            }
        }
    }

    MouseArea {
        visible: root.sortKey !== ""
        x: -root.leftMargin
        y: -root.topMargin
        width: root.width + root.leftMargin + root.rightMargin
        height: root.height + root.topMargin + root.bottomMargin
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton
        onPressed: mouse => {
            root.triggerRipple(this, mouse.x, mouse.y);
            DgopService.setSortBy(root.sortKey);
            root.openProcessList();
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
