import qs.Services
import "../.monitor-common"

// Custom: copy of upstream's CpuTemperature.qml, figure-padded and opening the process list.
CustomMonitorPill {
    id: root

    readonly property real temperature: DgopService.cpuTemperature
    readonly property bool hasReading: temperature >= 0

    pluginId: "CustomCpuTemperature"
    triggerSource: "cpu_temp"
    widgetType: "cpuTemp"
    dgopModules: ["cpu"]
    iconName: "device_thermostat"
    level: temperature
    warnLevel: 69
    dangerLevel: 85
    verticalText: hasReading ? Math.round(temperature).toString() : "--"
    horizontalText: hasReading ? pad(Math.round(temperature), 2) + "°" : pad("--", 2) + "°"
    reserveText: "88°"
    sortKey: "cpu"
}
