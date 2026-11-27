import QtQuick
import qs.Common
import qs.Widgets
import qs.Modules.Plugins

PluginSettings {
    id: root
    pluginId: "CustomGpuVram"

    ToggleSetting {
        settingKey: "showInGb"
        label: "Show in GB"
        description: "Show used memory in GB instead of percent"
        defaultValue: true
    }
}
