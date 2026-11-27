import QtQuick
import qs.Common
import qs.Widgets
import qs.Modules.Plugins

PluginSettings {
    id: root
    pluginId: "CustomRamMonitor"

    ToggleSetting {
        settingKey: "showInGb"
        label: "Show in GB"
        description: "Show used memory in GB instead of percent"
        defaultValue: true
    }

    ToggleSetting {
        settingKey: "showSwap"
        label: "Show Swap"
        description: "Show swap usage next to RAM"
        defaultValue: false
    }
}
