import qs.Services
import "../.monitor-common"

// Custom: GPU video memory pill, built like upstream's RamMonitor.qml. Follows the first GPU.
// showInGb lives in PluginService and defaults to true.
CustomMonitorPill {
    id: root

    readonly property bool showInGb: dataVersion >= 0 && option("showInGb", true)
    readonly property bool hasVram: gpu?.memoryUsed !== undefined && gpu?.memoryUsed !== null && gpu?.memoryTotal > 0
    // dgop reports VRAM in KB.
    readonly property real usedGb: hasVram ? gpu.memoryUsed / 1048576 : 0
    readonly property real totalGb: hasVram ? gpu.memoryTotal / 1048576 : 0
    readonly property real usage: hasVram ? usedGb / totalGb * 100 : 0
    readonly property int gbDigits: Math.max(1, Math.round(totalGb).toString().length)
    readonly property string usedText: showInGb ? usedGb.toFixed(1) : usage.toFixed(0)

    pluginId: "CustomGpuVram"
    triggerSource: "gpu_vram"
    holdsGpu: true
    widgetType: "gpuTemp"
    dgopModules: ["gpu"]
    iconName: "memory_alt"
    level: usage
    warnLevel: 80
    dangerLevel: 92
    verticalText: hasVram ? usedText : "--"
    horizontalText: {
        if (showInGb)
            return pad(hasVram ? usedText : "--", gbDigits + 2) + " GB";
        return pad(hasVram ? usedText : "--", 3) + "%";
    }
    reserveText: showInGb ? "8".repeat(gbDigits) + ".8 GB" : "100%"
    sortKey: "cpu"
}
