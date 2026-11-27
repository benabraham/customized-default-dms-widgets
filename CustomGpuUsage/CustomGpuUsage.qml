import qs.Services
import "../.monitor-common"

// Custom: GPU load pill, built like upstream's GpuTemperature.qml. Follows the first GPU.
CustomMonitorPill {
    id: root

    readonly property bool hasUsage: gpu?.usage !== undefined && gpu?.usage !== null
    readonly property real usage: hasUsage ? gpu.usage : 0

    pluginId: "CustomGpuUsage"
    triggerSource: "gpu_usage"
    holdsGpu: true
    widgetType: "gpuTemp"
    dgopModules: ["gpu"]
    iconName: "monitoring"
    level: usage
    warnLevel: 70
    dangerLevel: 90
    verticalText: hasUsage ? Math.round(usage).toString() : "--"
    horizontalText: hasUsage ? pad(Math.round(usage), 3) + "%" : pad("--", 3) + "%"
    reserveText: "100%"
    sortKey: "cpu"
}
