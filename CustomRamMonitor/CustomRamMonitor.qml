import qs.Services
import "../.monitor-common"

// Custom: copy of upstream's RamMonitor.qml, figure-padded and opening the process list.
// showInGb/showSwap live in PluginService (plugin bar entries carry no widget options);
// showInGb defaults to true here, upstream's default is false.
CustomMonitorPill {
    id: root

    readonly property bool showSwap: dataVersion >= 0 && option("showSwap", false)
    readonly property bool showInGb: dataVersion >= 0 && option("showInGb", true)
    readonly property real usage: DgopService.memoryUsage
    readonly property real swapUsage: DgopService.totalSwapKB > 0 ? (DgopService.usedSwapKB / DgopService.totalSwapKB) * 100 : 0
    readonly property bool swapShown: showSwap && DgopService.totalSwapKB > 0
    // Integer digits of the total, so the used value keeps one width (e.g. " 8.5" next to 64 GB).
    readonly property int gbDigits: Math.max(1, Math.round(DgopService.totalMemoryMB / 1024).toString().length)
    readonly property string usedText: showInGb ? (DgopService.usedMemoryMB / 1024).toFixed(1) : usage.toFixed(0)
    readonly property string paddedUsed: showInGb ? pad(usedText, gbDigits + 2) + " GB" : pad(usedText, 3) + "%"

    pluginId: "CustomRamMonitor"
    triggerSource: "memory"
    widgetType: "memUsage"
    dgopModules: ["memory"]
    iconName: "developer_board"
    level: usage
    warnLevel: 75
    dangerLevel: 90
    verticalText: usage ? usedText : "--"
    verticalSecondaryText: swapShown ? swapUsage.toFixed(0) : ""
    horizontalText: {
        if (!usage)
            return showInGb ? pad("--", gbDigits + 2) + " GB" : pad("--", 3) + "%";
        return swapShown ? paddedUsed + " · " + pad(swapUsage.toFixed(0), 3) + "%" : paddedUsed;
    }
    reserveText: {
        const base = showInGb ? "8".repeat(gbDigits) + ".8 GB" : "100%";
        return showSwap ? base + " · 100%" : base;
    }
    sortKey: "memory"
}
