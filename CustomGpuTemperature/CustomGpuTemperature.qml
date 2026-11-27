import qs.Services
import "../.monitor-common"

// Custom: copy of upstream's GpuTemperature.qml, figure-padded and opening the process list.
// Follows the first GPU: plugin bar entries carry no selectedGpuIndex/pciId.
CustomMonitorPill {
    id: root

    readonly property real displayTemp: gpu?.temperature || 0

    pluginId: "CustomGpuTemperature"
    triggerSource: "gpu_temp"
    holdsGpu: true
    widgetType: "gpuTemp"
    dgopModules: ["gpu"]
    iconName: "auto_awesome_mosaic"
    level: displayTemp
    warnLevel: 65
    dangerLevel: 80
    verticalText: displayTemp ? Math.round(displayTemp).toString() : "--"
    horizontalText: displayTemp ? pad(Math.round(displayTemp), 2) + "°" : pad("--", 2) + "°"
    reserveText: "88°"
    sortKey: "cpu"
}
