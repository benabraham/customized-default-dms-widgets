import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.Common
import qs.Modules.Plugins
import qs.Modules.DBar.Widgets
import qs.Services
import qs.DCommon.Widgets
import qs.Widgets

BasePill {
    id: root

    property var widgetData: null
    readonly property real textSize: Theme.barTextSize(root.barThickness, root.barConfig?.fontScale, root.barConfig?.maximizeWidgetText)
    // Custom: upstream's compact mode (now its app-name toggle) is gone; the app name never shows here
    readonly property int maxNormalWidth: 99999
    readonly property int maxWidth: maxNormalWidth
    // Custom: the width cap is unlimited, so the bar's flex resolver is what keeps the pill out of
    // the side sections — it shrinks the pill toward minimumPrimarySize before overflowing anything.
    property real allottedPrimarySize: 0
    property real availableWidth: allottedPrimarySize > 0 ? allottedPrimarySize : maxWidth
    readonly property real naturalPrimarySize: isVerticalOrientation ? height : !shown ? 0 : Theme.pxCeil(Math.min(contentItem?.naturalWidth ?? 0, maxWidth - horizontalPadding * 2) + horizontalPadding * 2, dpr)
    readonly property real minimumPrimarySize: isVerticalOrientation ? height : Math.min(naturalPrimarySize, Theme.snap((contentItem?.minimumWidth ?? 0) + horizontalPadding * 2, dpr))
    readonly property real effectiveHorizontalWidth: Math.max(0, Math.min(maxWidth, availableWidth))
    readonly property real effectiveHorizontalInnerWidth: Math.max(0, effectiveHorizontalWidth - horizontalPadding * 2)
    property Toplevel activeWindow: null
    property var activeDesktopEntry: null
    readonly property string coreIcon: AppSearchService.windowIcon(activeWindow?.appId, activeWindow)
    property bool isHovered: isMouseHovered
    property bool stripAppName: PluginService.loadPluginData("CustomFocusedApp", "stripAppName", true)
    property real appIconSize: PluginService.loadPluginData("CustomFocusedApp", "appIconSize", 28)
    property string iconTitleSpacingPreset: PluginService.loadPluginData("CustomFocusedApp", "iconTitleSpacing", "S")

    function spacerValue(preset) {
        switch (preset) {
            case "0": return 0
            case "XS": return Theme.spacingXS
            case "S": return Theme.spacingS
            case "M": return Theme.spacingM
            case "L": return Theme.spacingL
            case "XL": return Theme.spacingXL
            default: return Theme.spacingS
        }
    }

    readonly property real iconTitleSpacing: spacerValue(iconTitleSpacingPreset)

    readonly property string screenName: parentScreen?.name ?? ""
    readonly property bool popoutVisible: focusedWindowPopoutLoader.item?.shouldBeVisible ?? false

    function updateActiveWindow() {
        activeWindow = CompositorService.activeWindowForScreen(parentScreen ? parentScreen.name : null, activeWindow, popoutVisible);
    }

    Component.onCompleted: {
        updateActiveWindow();
        updateDesktopEntry();
    }

    readonly property Toplevel managerActiveToplevel: ToplevelManager.activeToplevel

    onManagerActiveToplevelChanged: updateActiveWindow()

    Connections {
        target: CompositorService
        function onToplevelsChanged() {
            root.updateActiveWindow();
        }
        function onWorkspaceStateChanged() {
            root.updateActiveWindow();
        }
    }

    Connections {
        target: DesktopEntries
        function onApplicationsChanged() {
            root.updateDesktopEntry();
        }
    }

    Connections {
        target: SettingsData
        function onAppIdSubstitutionsChanged() {
            root.updateDesktopEntry();
        }
    }

    Connections {
        target: PluginService
        // pluginDataChanged carries only the plugin id, so reload every value.
        function onPluginDataChanged(pluginId) {
            if (pluginId !== "CustomFocusedApp")
                return;
            root.stripAppName = PluginService.loadPluginData("CustomFocusedApp", "stripAppName", true);
            root.appIconSize = PluginService.loadPluginData("CustomFocusedApp", "appIconSize", 28);
            root.iconTitleSpacingPreset = PluginService.loadPluginData("CustomFocusedApp", "iconTitleSpacing", "S");
        }
    }

    function syncPopoutState() {
        const popout = focusedWindowPopoutLoader.item;
        if (!popout || !activeWindow || !root.parentScreen)
            return;
        popout.currentWindow = activeWindow;
        popout.processId = CompositorService.windowPid(activeWindow);
        root.positionPopout(popout);
    }

    Connections {
        target: root
        function onActiveWindowChanged() {
            root.updateDesktopEntry();
            if (focusedWindowPopoutLoader.item?.shouldBeVisible) {
                if (root.activeWindow) {
                    root.syncPopoutState();
                    Qt.callLater(() => root.syncPopoutState());
                } else {
                    focusedWindowPopoutLoader.item.close();
                }
            }
        }
    }

    function updateDesktopEntry() {
        if (activeWindow && activeWindow.appId) {
            const moddedId = Paths.moddedAppId(activeWindow.appId);
            activeDesktopEntry = DesktopEntries.heuristicLookup(moddedId);
        } else {
            activeDesktopEntry = null;
        }
    }

    // Smart app name stripping: handles versions, instances, and partial names
    function stripAppNameFromTitle(title, appName) {
        if (!title || !appName)
            return title;

        const escapedName = appName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

        // Version/instance suffix: [N] and/or X.X.X
        const suffixPattern = '(?:\\s*\\[\\d+\\])?(?:\\s+v?\\d+(?:\\.\\d+)*(?:-\\w+)?)?';
        // Separator: hyphen, en-dash, em-dash
        const sepPattern = '\\s+[-–—]\\s+';
        // Brand words before app name (e.g., "Google" before "Chrome")
        const brandPattern = '(?:[A-Z][a-zA-Z]*\\s+)*';

        // Pattern 1: separator + optional brand + appName + suffixes
        const fullRegex = new RegExp(sepPattern + brandPattern + escapedName + suffixPattern + '\\s*$', 'i');
        if (fullRegex.test(title)) {
            return title.replace(fullRegex, '').trim();
        }

        // Pattern 2: no separator, just trailing app name
        const noSepRegex = new RegExp('\\s+' + brandPattern + escapedName + suffixPattern + '\\s*$', 'i');
        if (noSepRegex.test(title)) {
            return title.replace(noSepRegex, '').replace(/\s*[-–—]\s*$/, '').trim();
        }

        return title;
    }
    readonly property bool hasWindowsOnCurrentWorkspace: {
        CompositorService.windowStateRevision;
        if (!activeWindow || !(activeWindow.title || activeWindow.appId))
            return false;
        return CompositorService.windowOnActiveWorkspace(screenName, activeWindow, popoutVisible);
    }
    property bool editingBar: false
    readonly property bool editingPlaceholder: editingBar
    readonly property bool shown: hasWindowsOnCurrentWorkspace || editingPlaceholder

    width: shown ? (isVerticalOrientation ? barThickness : (effectiveHorizontalInnerWidth > 0 ? visualWidth : 0)) : 0
    height: shown ? (isVerticalOrientation ? visualHeight : barThickness) : 0
    visible: shown && (isVerticalOrientation || effectiveHorizontalInnerWidth > 0)

    content: Component {
        Item {
            id: contentRoot
            readonly property bool iconShown: horizontalAppIcon.visible || horizontalFallbackIcon.visible || horizontalPlaceholderIcon.visible
            readonly property real iconExtent: iconShown ? root.appIconSize + contentRow.spacing : 0
            // Custom: icon + title only — the app name and separator stay hidden
            readonly property real naturalWidth: iconExtent + (titleText.visible ? titleText.naturalWidth : 0)
            readonly property real minimumWidth: iconExtent + Math.min(root.textSize * 4, titleText.visible ? titleText.naturalWidth : 0)
            implicitWidth: {
                if (!root.shown)
                    return 0;
                if (root.isVerticalOrientation)
                    return root.widgetThickness - root.horizontalPadding * 2;
                return Math.min(contentRow.implicitWidth, root.effectiveHorizontalInnerWidth);
            }
            width: root.isVerticalOrientation ? root.widgetThickness - root.horizontalPadding * 2 : Math.min(implicitWidth, root.effectiveHorizontalInnerWidth)
            implicitHeight: root.widgetThickness - root.horizontalPadding * 2
            clip: false

            IconImage {
                id: appIcon
                // Custom: white dot on windows that belong to a DMS scratchpad
                ScratchpadMark {
                    visible: CompositorService.windowScratchpadName(root.activeWindow) !== ""
                    iconSize: parent.width
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                }

                anchors.centerIn: parent
                width: root.appIconSize
                height: root.appIconSize
                visible: root.isVerticalOrientation && !root.editingPlaceholder && activeWindow && status === Image.Ready
                source: {
                    if (!activeWindow || !activeWindow.appId)
                        return "";
                    return IconThemeService.bareIcon(root.coreIcon || Paths.getAppIcon(activeWindow.appId, activeDesktopEntry));
                }
                smooth: true
                mipmap: true
                asynchronous: true
                layer.enabled: activeWindow && !root.coreIcon && Paths.isDmsAppId(activeWindow.appId)
                layer.smooth: true
                layer.mipmap: true
                layer.effect: MultiEffect {
                    saturation: 0
                    colorization: 1
                    colorizationColor: Theme.primary
                }
            }

            DIcon {
                anchors.centerIn: parent
                size: root.appIconSize
                name: root.editingPlaceholder ? "window" : "sports_esports"
                color: Theme.widgetIconColor
                visible: {
                    if (!root.isVerticalOrientation)
                        return false;
                    if (root.editingPlaceholder)
                        return true;
                    if (!activeWindow || !activeWindow.appId)
                        return false;
                    const moddedId = Paths.moddedAppId(activeWindow.appId);
                    return moddedId.toLowerCase().includes("steam_app");
                }
            }

            // Fallback icon if no icon found
            Rectangle {
                anchors.centerIn: parent
                width: root.appIconSize
                height: root.appIconSize
                radius: 4
                color: Theme.secondary
                visible: {
                    if (!root.isVerticalOrientation || root.editingPlaceholder || !activeWindow || !activeWindow.appId)
                        return false;
                    if (appIcon.status === Image.Ready)
                        return false;
                    const moddedId = Paths.moddedAppId(activeWindow.appId);
                    return !moddedId.toLowerCase().includes("steam_app");
                }

                Text {
                    anchors.centerIn: parent
                    text: {
                        if (!activeWindow || !activeWindow.appId)
                            return "?";
                        const appName = Paths.getAppName(activeWindow.appId, activeDesktopEntry);
                        return appName.charAt(0).toUpperCase();
                    }
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    color: root.contentColor
                }
            }

            Row {
                id: contentRow
                anchors.centerIn: parent
                spacing: root.iconTitleSpacing
                visible: !root.isVerticalOrientation

                IconImage {
                    id: horizontalAppIcon
                    // Custom: white dot on windows that belong to a DMS scratchpad
                    ScratchpadMark {
                        visible: CompositorService.windowScratchpadName(root.activeWindow) !== ""
                        iconSize: parent.width
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                    }

                    width: root.appIconSize
                    height: root.appIconSize
                    visible: !root.editingPlaceholder && activeWindow && status === Image.Ready
                    source: activeWindow && activeWindow.appId ? IconThemeService.bareIcon(root.coreIcon || Paths.getAppIcon(activeWindow.appId, activeDesktopEntry)) : ""
                    smooth: true
                    mipmap: true
                    asynchronous: true
                    anchors.verticalCenter: parent.verticalCenter
                }

                // Fallback icon for horizontal mode
                Rectangle {
                    id: horizontalFallbackIcon
                    width: root.appIconSize
                    height: root.appIconSize
                    radius: 4
                    color: Theme.secondary
                    anchors.verticalCenter: parent.verticalCenter
                    visible: {
                        if (root.editingPlaceholder || !activeWindow || !activeWindow.appId)
                            return false;
                        if (horizontalAppIcon.status === Image.Ready)
                            return false;
                        const moddedId = Paths.moddedAppId(activeWindow.appId);
                        return !moddedId.toLowerCase().includes("steam_app");
                    }

                    Text {
                        anchors.centerIn: parent
                        text: {
                            if (!activeWindow || !activeWindow.appId)
                                return "?";
                            const appName = Paths.getAppName(activeWindow.appId, activeDesktopEntry);
                            return appName.charAt(0).toUpperCase();
                        }
                        font.pixelSize: 14
                        font.weight: Font.Bold
                        color: root.contentColor
                    }
                }

                DIcon {
                    id: horizontalPlaceholderIcon
                    width: root.appIconSize
                    size: root.appIconSize
                    anchors.verticalCenter: parent.verticalCenter
                    name: "window"
                    color: root.contentColor
                    visible: root.editingPlaceholder
                }

                StyledText {
                    id: appText
                    text: {
                        if (!activeWindow || !activeWindow.appId)
                            return "";
                        return Paths.getAppName(activeWindow.appId, activeDesktopEntry);
                    }
                    font.pixelSize: root.textSize
                    color: root.contentColor
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    width: Math.min(implicitWidth, 99999)
                    visible: false  // Patched: use icon instead
                }

                StyledText {
                    text: "•"
                    font.pixelSize: root.textSize
                    color: Theme.outlineButton
                    anchors.verticalCenter: parent.verticalCenter
                    visible: false  // Patched: no dot with icon
                }

                StyledText {
                    id: titleText
                    text: {
                        // Custom: the title slot carries upstream's placeholder label, the app name stays hidden
                        if (root.editingPlaceholder)
                            return I18n.tr("Focused window", "Placeholder label for the focused window bar widget while editing the bar");
                        const title = activeWindow && activeWindow.title ? activeWindow.title : "";
                        const appName = appText.text;
                        if (!root.stripAppName)
                            return title;
                        return root.stripAppNameFromTitle(title, appName);
                    }
                    font.pixelSize: root.textSize
                    color: root.contentColor
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    // Custom: natural width from a hidden, unconstrained copy, not implicitWidth. An
                    // elided Text with a bound width lays out its implicit size lazily, so reading
                    // implicitWidth inside its own width binding re-entered it on every title change
                    // (a binding loop). Not a TextMetrics either: its unhinted measure can come out
                    // narrower than NativeRendering draws, which still elided titles. Rounded up to a
                    // device pixel: the bar snaps the pill to whole pixels, rounding a fraction under
                    // .5 down, which left the title a fraction short and elided it.
                    readonly property real naturalWidth: Math.ceil(titleMeasure.implicitWidth * root.dpr) / root.dpr
                    // Custom: keep the title inside the allotted pill; the content Item does not clip
                    width: Math.min(naturalWidth, Math.max(0, root.effectiveHorizontalInnerWidth - contentRoot.iconExtent))
                    visible: text.length > 0

                    StyledText {
                        id: titleMeasure
                        visible: false
                        font: titleText.font
                        text: titleText.text
                    }
                }
            }
        }
    }

    MouseArea {
        id: mouseArea
        x: -root.leftMargin
        y: -root.topMargin
        width: root.width + root.leftMargin + root.rightMargin
        height: root.height + root.topMargin + root.bottomMargin
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton
        onClicked: {
            if (!activeWindow || !root.parentScreen)
                return;
            tooltip.suppress();

            // No context menu from inside the overflow popup; behave like a task switcher.
            const owner = BarWidgetService.registrationForItem(root)?.context?.owner;
            if (owner?.overflowAnchor) {
                CompositorService.activateToplevel(activeWindow);
                owner.overflowSurface?.close();
                return;
            }

            focusedWindowPopoutLoader.active = true;
            if (!focusedWindowPopoutLoader.item)
                return;

            root.syncPopoutState();
            focusedWindowPopoutLoader.item.toggle();
        }
    }

    PillTooltip {
        id: tooltip
        pill: root
        anchorItem: mouseArea
        text: {
            if (!root.isVerticalOrientation || !root.activeWindow?.appId)
                return "";
            const appName = Paths.getAppName(root.activeWindow.appId, root.activeDesktopEntry);
            const title = root.activeWindow.title || "";
            return appName + (title ? " • " + title : "");
        }
    }

    Loader {
        id: focusedWindowPopoutLoader
        active: false
        // Custom: upstream's relative "FocusedWindowContextMenu.qml" would resolve to this plugin's dir
        source: Quickshell.shellPath("Modules/DBar/Widgets/FocusedWindowContextMenu.qml")
    }

    Connections {
        target: focusedWindowPopoutLoader.item
        function onPopoutClosed() {
            root.updateActiveWindow();
        }
    }

    onPopoutVisibleChanged: {
        if (!popoutVisible)
            updateActiveWindow();
    }
}
