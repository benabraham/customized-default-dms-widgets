import qs.Services
import "../.monitor-common"

// Custom: copy of upstream's CpuMonitor.qml, figure-padded and opening the process list.
CustomMonitorPill {
    id: root

    readonly property real usage: DgopService.cpuUsage

    pluginId: "CustomCpuMonitor"
    triggerSource: "cpu"
    widgetType: "cpuUsage"
    dgopModules: ["cpu"]
    iconName: "memory"
    level: usage
    warnLevel: 60
    dangerLevel: 80
    verticalText: usage ? usage.toFixed(0) : "--"
    horizontalText: usage ? pad(usage.toFixed(0), 3) + "%" : pad("--", 3) + "%"
    reserveText: "100%"
    sortKey: "cpu"
}
