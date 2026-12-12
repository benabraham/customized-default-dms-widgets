import QtQuick
import Quickshell.Services.Mpris
import Quickshell.Widgets
import qs.Common
import qs.Modules.DBar
import qs.Modules.DBar.Widgets as DBarWidgets
import qs.Modules.Plugins
import qs.Services
import qs.DCommon.Widgets
import qs.Widgets

BasePill {
    id: root

    property var surfaceContext: null
    readonly property real contentScale: surfaceContext?.kind === "dock" ? widgetThickness / 40 : 1

    readonly property MprisPlayer activePlayer: MprisController.activePlayer
    readonly property bool playerAvailable: activePlayer !== null
    property bool editingBar: false
    readonly property bool editingPlaceholder: editingBar && !playerAvailable
    readonly property bool shown: playerAvailable || editingPlaceholder
    readonly property bool _hoverPreview: MprisController.isFirefoxYoutubeHoverPreview(activePlayer)
    readonly property bool _isPlaying: !!activePlayer && activePlayer.playbackState === 1 && !_hoverPreview

    readonly property bool __isChromeBrowser: {
        if (!activePlayer?.identity)
            return false;
        const id = activePlayer.identity.toLowerCase();
        return id.includes("chrome") || id.includes("chromium");
    }
    readonly property bool usePlayerVolume: activePlayer && activePlayer.volumeSupported && !__isChromeBrowser
    property bool compactMode: false
    property var widgetData: null

    // Read mediaSize from plugin settings (default to 3 = unlimited)
    readonly property int pluginMediaSize: {
        const saved = PluginService.loadPluginData("CustomMedia", "mediaSize", "3");
        return parseInt(saved) || 3;
    }
    readonly property bool reverseOrder: PluginService.loadPluginData("CustomMedia", "reverseOrder", false)
    readonly property bool hideIcon: PluginService.loadPluginData("CustomMedia", "hideIcon", false)

    // Custom: lyrics / cover art come from plugin settings (bar entries cannot carry widget options).
    // pluginDataChanged carries only the plugin id, so reload every value when it matches.
    property bool showLyrics: PluginService.loadPluginData("CustomMedia", "showLyrics", false)
    property bool showCoverArt: PluginService.loadPluginData("CustomMedia", "showCoverArt", false)

    Connections {
        target: PluginService

        function onPluginDataChanged(pluginId) {
            if (pluginId !== "CustomMedia")
                return;
            root.showLyrics = PluginService.loadPluginData("CustomMedia", "showLyrics", false);
            root.showCoverArt = PluginService.loadPluginData("CustomMedia", "showCoverArt", false);
            root.adaptiveLyricsWidth = PluginService.loadPluginData("CustomMedia", "adaptiveLyricsWidth", false);
        }
    }

    // Custom: upstream's mediaAdaptiveLyricsWidth widget option, as a plugin setting; it applies in unlimited mode only
    property bool adaptiveLyricsWidth: PluginService.loadPluginData("CustomMedia", "adaptiveLyricsWidth", false)
    property real allottedPrimarySize: 0
    property bool layoutShrunk: false
    readonly property real naturalPrimarySize: isVerticalOrientation ? height : !shown ? 0 : Theme.pxCeil((editingPlaceholder ? (contentItem?.implicitWidth ?? 0) : (contentItem?.naturalContentWidth ?? 0)) + horizontalPadding * 2, dpr)
    readonly property real minimumPrimarySize: isVerticalOrientation ? height : !shown ? 0 : Theme.snap((editingPlaceholder ? (contentItem?.implicitWidth ?? 0) : (contentItem?.fixedContentWidth ?? 0)) + horizontalPadding * 2, dpr)
    onAllottedPrimarySizeChanged: layoutShrunk = allottedPrimarySize > 0 && allottedPrimarySize < naturalPrimarySize
    onNaturalPrimarySizeChanged: {
        if (allottedPrimarySize <= 0 || naturalPrimarySize <= allottedPrimarySize)
            layoutShrunk = false;
    }
    readonly property bool lyricsEnabled: showLyrics && LyricsService.allowed
    readonly property bool coverArtEnabled: showCoverArt
    readonly property string coverArtUrl: coverArtEnabled && activePlayer && TrackArtService.artReadyFor(activePlayer) ? TrackArtService.resolvedArtUrl : ""
    readonly property bool hasCoverArt: coverArtUrl !== ""
    readonly property bool visualizerEnabled: CavaService.cavaAvailable && SettingsData.audioVisualizerEnabled
    // With the visualizer the cover slot stays reserved while art loads, so skipping tracks never resizes the pill.
    // Custom: hideIcon leaves no icon slot to swap in for the art, so it reserves the cover slot too.
    readonly property bool showCoverSlot: hasCoverArt || (coverArtEnabled && (visualizerEnabled || hideIcon) && playerAvailable)
    // Custom: hideIcon hides only the icon/visualizer slot; cover art still shows
    readonly property bool showIconSlot: (visualizerEnabled || !hasCoverArt) && !hideIcon
    readonly property real badgeSize: BarMetrics.mediaControlSize * contentScale
    readonly property real badgeExtent: (showCoverSlot ? badgeSize + Theme.spacingXS : 0) + (showIconSlot ? badgeSize + Theme.spacingXS : 0)
    readonly property string trackSummary: [MprisController.stableTitle, MprisController.stableArtist, MprisController.stableAlbum].filter(part => part).join(" • ")
    readonly property bool lyricActive: {
        if (!lyricsEnabled)
            return false;
        const controller = LyricsService.controller;
        if (!controller.enabled || !controller.synced)
            return false;
        const parts = controller.lines[controller.activeIndex]?.parts ?? [];
        return parts.some(part => lyricHasWords(part.x));
    }
    readonly property bool lyricFitted: lyricActive && adaptiveLyricsWidth && textWidth < 0
    // Custom: inlines upstream's LyricLayout.hasWords(), whose JS file is imported by a relative
    // path that does not resolve from the plugins directory
    function lyricHasWords(text) {
        return String(text ?? "").replace(/\s|[♩♪♫♬.…·*~()\[\]\-–—]|🎵|🎶|🎼|\uD834[\uDD00-\uDDFF]/g, "") !== "";
    }

    readonly property int textWidth: {
        // Use widgetData if available (per-widget), otherwise plugin setting (global)
        const size = widgetData?.mediaSize !== undefined ? widgetData.mediaSize : pluginMediaSize;
        switch (size) {
        case 0:
            return 0;
        case 2:
            return 180;
        case 3:
            return -1;  // unlimited width
        default:
            return 120;
        }
    }
    readonly property int currentContentWidth: {
        if (isVerticalOrientation) {
            return contentThickness;
        }
        return 0;
    }
    readonly property int currentContentHeight: {
        if (!isVerticalOrientation) {
            return contentThickness;
        }
        const playButtonHeight = 24 * root.contentScale;
        return badgeExtent + playButtonHeight;
    }

    property real scrollAccumulatorY: 0
    property real touchpadThreshold: 100

    LyricsSubscription {
        active: root.lyricsEnabled && root.playerAvailable
    }

    DBarWidgets.PillTooltip {
        id: tooltip
        pill: root
        blocked: root.barConfig?.hoverPopouts ?? false
        text: root.lyricActive ? root.trackSummary : ""
    }

    // Custom: inline copies of upstream's WheelInput.isTouchpad() and BarScroll.stepAccumulator(),
    // whose JS files are imported by paths relative to the shell's tree.
    function isTouchpadWheel(wheel) {
        if (wheel.phase === Qt.NoScrollPhase)
            return false
        return wheel.pixelDelta.x !== 0 || wheel.pixelDelta.y !== 0
    }

    function stepAccumulator(accumulated, delta, threshold) {
        const base = (accumulated * delta) < 0 ? 0 : accumulated
        const next = base + delta
        const units = Math.trunc(Math.abs(next) / threshold)
        if (units <= 0)
            return {
                remainder: next,
                units: 0,
                sign: 0
            }
        const sign = next > 0 ? 1 : -1
        return {
            remainder: next - sign * units * threshold,
            units: units,
            sign: sign
        }
    }

    onWheel: function (wheelEvent) {
        // Custom: inlines upstream's WheelInput.isHorizontal() (see isTouchpadWheel above)
        const scrollMode = SettingsData.widgetOption("music", widgetData, "audioScrollMode")
        if (scrollMode === "nothing" || (wheelEvent.modifiers & Qt.ShiftModifier) || Math.abs(wheelEvent.angleDelta.x) > Math.abs(wheelEvent.angleDelta.y))
            return
        const deltaY = wheelEvent.angleDelta.y
        if (deltaY === 0) {
            if (wheelEvent.phase === Qt.ScrollEnd)
                scrollAccumulatorY = 0
            return
        }

        const isTouchpad = root.isTouchpadWheel(wheelEvent)
        if (isTouchpad && wheelEvent.phase === Qt.ScrollBegin)
            scrollAccumulatorY = 0
        const threshold = isTouchpad ? touchpadThreshold : 120

        if (scrollMode === "song") {
            if (!activePlayer)
                return

            wheelEvent.accepted = true
            const res = root.stepAccumulator(scrollAccumulatorY, deltaY, threshold)
            if (res.units <= 0) {
                scrollAccumulatorY = res.remainder
                return
            }

            // Custom: skip only when the player supports it
            if (res.sign > 0 && activePlayer.canGoPrevious) {
                MprisController.previousOrRewind()
            } else if (res.sign < 0 && activePlayer.canGoNext) {
                MprisController.next()
            }
            scrollAccumulatorY = 0
        } else {
            // Volume mode (default): adjust player volume
            if (!usePlayerVolume)
                return

            wheelEvent.accepted = true
            const res = root.stepAccumulator(scrollAccumulatorY, deltaY, threshold)
            scrollAccumulatorY = res.remainder
            if (res.units <= 0)
                return

            const currentVolume = activePlayer.volume * 100
            const step = (isTouchpad ? 1 : SettingsData.audioWheelScrollAmount) * res.units
            const newVolume = res.sign > 0 ? Math.min(100, currentVolume + step) : Math.max(0, currentVolume - step)
            activePlayer.volume = newVolume / 100
        }
    }

    component CoverArt: ClippingRectangle {
        width: root.badgeSize
        height: root.badgeSize
        radius: Theme.cornerRadiusXS
        color: root.hasCoverArt ? "transparent" : Theme.chipSurfaceNested
        visible: root.showCoverSlot

        Image {
            anchors.fill: parent
            visible: root.hasCoverArt
            source: root.coverArtUrl
            sourceSize: Qt.size(Math.round(width * root.dpr), Math.round(height * root.dpr))
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
    }

    component MediaIcon: Item {
        width: root.badgeSize
        height: root.badgeSize
        visible: root.showIconSlot

        AudioVisualization {
            enabled: root.surfaceLive
            anchors.fill: parent
            visible: root.visualizerEnabled
        }

        DIcon {
            anchors.fill: parent
            name: "music_note"
            size: parent.width
            color: Theme.primary
            visible: !root.visualizerEnabled
        }
    }

    component PlayButton: Item {
        width: Theme.iconSize * root.contentScale
        height: width
        visible: root.playerAvailable

        MediaTransportButton {
            anchors.centerIn: parent
            width: parent.width
            height: parent.height
            buttonSize: parent.width
            iconSize: 14 * root.contentScale
            mediaAction: "play"
            // A browser hover preview autoplays without the user asking, so the pill keeps showing play.
            playing: root._isPlaying
            radius: {
                if (!Theme.shapeMorph)
                    return Theme.cornerRadiusS;
                if (pressed)
                    return Theme.cornerRadiusXS;
                return checked ? Theme.cornerRadiusFull : Theme.cornerRadiusS;
            }
            variant: "filled"
            round: false
        }
    }

    component NavButton: MediaTransportButton {
        width: BarMetrics.mediaControlSize * root.contentScale
        height: width
        buttonSize: width
        iconSize: 12 * root.contentScale
        visible: root.playerAvailable
        iconColor: root.contentColor
    }

    component PlaceholderBadge: Item {
        width: root.badgeSize
        height: root.badgeSize

        DIcon {
            anchors.fill: parent
            name: "music_note"
            size: parent.width
            color: Theme.primary
        }
    }

    component PlaceholderPlayButton: Rectangle {
        width: Theme.iconSize * root.contentScale
        height: width
        radius: Theme.cornerRadiusS
        color: Theme.primary

        DIcon {
            anchors.centerIn: parent
            name: "play_arrow"
            size: 14 * root.contentScale
            color: Theme.onPrimary
        }
    }

    component PlaceholderNavIcon: Item {
        required property string iconName
        width: BarMetrics.mediaControlSize * root.contentScale
        height: width

        DIcon {
            anchors.centerIn: parent
            name: parent.iconName
            size: 12 * root.contentScale
            color: Theme.widgetIconColor
        }
    }

    content: Component {
        Item {
            id: contentRoot

            // Natural width of the text slot. Fixed sizes use their pixel width; unlimited mode uses the
            // title's width. While a lyric line shows, the slot keeps that width (a lyric line has no
            // natural width; mediaText stays alive with the title) so the pill does not jump per line.
            // Custom: adaptiveLyricsWidth sizes the unlimited slot to the lyric line instead, unless the bar shrank the pill.
            // Reads layoutShrunk directly: through another binding it can be stale here and loop with textBudget.
            readonly property real measuredNaturalTextWidth: {
                if (!root.playerAvailable || root.textWidth === 0)
                    return 0;
                if (root.textWidth > 0)
                    return root.textWidth;
                if (root.lyricActive && root.adaptiveLyricsWidth && !root.layoutShrunk) {
                    const lineWidth = lyricLine.lineWidth;
                    return isFinite(lineWidth) && lineWidth > 0 ? Math.ceil(lineWidth) : 0;
                }
                return mediaText.implicitTextWidth;
            }
            // Metadata is briefly empty between tracks; keep the last width so the pill does not collapse and regrow.
            property real heldTextWidth: 0
            onMeasuredNaturalTextWidthChanged: {
                if (measuredNaturalTextWidth > 0)
                    heldTextWidth = measuredNaturalTextWidth;
            }
            readonly property real naturalTextWidth: {
                if (!root.playerAvailable || root.textWidth === 0)
                    return 0;
                return measuredNaturalTextWidth > 0 ? measuredNaturalTextWidth : heldTextWidth;
            }
            readonly property real fixedContentWidth: root.badgeExtent + 64 * root.contentScale + Theme.spacingXS * 2
            readonly property real textBudget: root.layoutShrunk ? Math.max(0, root.allottedPrimarySize - root.horizontalPadding * 2 - fixedContentWidth - Theme.spacingXS) : Infinity
            readonly property real measuredTextWidth: Math.min(naturalTextWidth, textBudget)
            readonly property real naturalContentWidth: fixedContentWidth + (naturalTextWidth > 0 ? naturalTextWidth + Theme.spacingXS : 0)
            readonly property int horizontalContentWidth: fixedContentWidth + (measuredTextWidth > 0 ? measuredTextWidth + Theme.spacingXS : 0)

            property real animatedWidth: root.editingPlaceholder ? (root.isVerticalOrientation ? verticalPlaceholder.implicitWidth : horizontalPlaceholder.implicitWidth) : (root.playerAvailable ? (root.isVerticalOrientation ? root.currentContentWidth : horizontalContentWidth) : 0)
            // A fractional width flips the centred content a pixel back and forth while the pill resizes.
            implicitWidth: Theme.snap(animatedWidth, root.dpr)
            implicitHeight: root.editingPlaceholder ? (root.isVerticalOrientation ? verticalPlaceholder.implicitHeight : horizontalPlaceholder.implicitHeight) : (root.playerAvailable ? root.currentContentHeight : 0)
            opacity: root.shown ? 1 : 0

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.expressiveDurations.expressiveFastEffects
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Theme.expressiveCurves.expressiveFastEffects
                }
            }

            Behavior on animatedWidth {
                NumberAnimation {
                    // A spatial curve overshoots, which reads as a bounce when every lyric line resizes the pill.
                    duration: root.lyricFitted ? Theme.expressiveDurations.expressiveSlowEffects : Theme.expressiveDurations.expressiveDefaultSpatial
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: root.lyricFitted ? Theme.expressiveCurves.expressiveSlowEffects : Theme.expressiveCurves.expressiveDefaultSpatial
                }
            }

            Behavior on implicitHeight {
                NumberAnimation {
                    duration: Theme.expressiveDurations.expressiveDefaultSpatial
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Theme.expressiveCurves.expressiveDefaultSpatial
                }
            }

            Column {
                id: verticalPlaceholder
                anchors.centerIn: parent
                visible: root.editingPlaceholder && root.isVerticalOrientation
                spacing: Theme.spacingXS

                PlaceholderBadge {
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                PlaceholderPlayButton {
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }

            Row {
                id: horizontalPlaceholder
                anchors.centerIn: parent
                visible: root.editingPlaceholder && !root.isVerticalOrientation
                spacing: Theme.spacingXS
                layoutDirection: root.reverseOrder ? Qt.RightToLeft : Qt.LeftToRight

                Row {
                    spacing: Theme.spacingXS
                    anchors.verticalCenter: parent.verticalCenter
                    layoutDirection: root.reverseOrder ? Qt.RightToLeft : Qt.LeftToRight

                    PlaceholderBadge {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !root.hideIcon
                    }

                    Item {
                        anchors.verticalCenter: parent.verticalCenter
                        // Custom: textWidth -1 is our unlimited mode, 0 hides the text
                        width: root.textWidth > 0 ? Math.min(placeholderText.implicitWidth, root.textWidth) : placeholderText.implicitWidth
                        height: root.widgetThickness
                        visible: root.textWidth !== 0
                        clip: true

                        StyledText {
                            id: placeholderText
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            text: I18n.tr("Media player", "Placeholder label for the media player bar widget while editing the bar")
                            color: root.contentColor
                            font.pixelSize: Theme.barTextSize(root.barThickness, root.barConfig?.fontScale, root.barConfig?.maximizeWidgetText)
                            elide: Text.ElideRight
                            maximumLineCount: 1
                        }
                    }
                }

                Row {
                    spacing: Theme.spacingXS
                    anchors.verticalCenter: parent.verticalCenter

                    PlaceholderNavIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        iconName: "skip_previous"
                    }

                    PlaceholderPlayButton {
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    PlaceholderNavIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        iconName: "skip_next"
                    }
                }
            }

            Column {
                id: verticalLayout
                visible: root.isVerticalOrientation && !root.editingPlaceholder
                anchors.centerIn: parent
                spacing: Theme.spacingXS

                Item {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: root.badgeSize
                    height: badges.height
                    visible: root.badgeExtent > 0

                    Column {
                        id: badges
                        spacing: Theme.spacingXS

                        CoverArt {}

                        MediaIcon {}
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onPressed: mouse => {
                            root.triggerRipple(this, mouse.x, mouse.y)
                        }
                        onClicked: {
                            if (root.popoutTarget && root.popoutTarget.setTriggerPosition) {
                                const globalPos = parent.mapToItem(null, 0, 0);
                                const currentScreen = root.parentScreen || Screen;
                                const barPosition = root.axis?.edge === "left" ? 2 : (root.axis?.edge === "right" ? 3 : (root.axis?.edge === "top" ? 0 : 1));
                                const pos = SettingsData.getPopupTriggerPosition(globalPos, currentScreen, root.barThickness, parent.width, root.barSpacing, barPosition, root.barConfig);
                                root.popoutTarget.setTriggerPosition(pos.x, pos.y, pos.width, root.section, currentScreen, barPosition, root.barThickness, root.barSpacing, root.barConfig);
                            }
                            root.clicked();
                        }
                    }
                }

                PlayButton {
                    anchors.horizontalCenter: parent.horizontalCenter

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.MiddleButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: mouse => {
                            if (mouse.button === Qt.MiddleButton) {
                                MprisController.previousOrRewind();
                                return;
                            }
                            MprisController.next();
                        }
                    }
                }
            }

            Row {
                id: mediaRow
                visible: !root.isVerticalOrientation && !root.editingPlaceholder
                anchors.centerIn: parent
                spacing: Theme.spacingXS
                layoutDirection: root.reverseOrder ? Qt.RightToLeft : Qt.LeftToRight

                Row {
                    id: mediaInfo
                    spacing: Theme.spacingXS
                    anchors.verticalCenter: parent.verticalCenter
                    layoutDirection: root.reverseOrder ? Qt.RightToLeft : Qt.LeftToRight

                    CoverArt {
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    MediaIcon {
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Rectangle {
                        id: textContainer
                        readonly property string cachedIdentity: activePlayer ? (activePlayer.identity || "") : ""
                        readonly property string lowerIdentity: cachedIdentity.toLowerCase()
                        readonly property bool isWebMedia: lowerIdentity.includes("firefox") || lowerIdentity.includes("chrome") || lowerIdentity.includes("chromium") || lowerIdentity.includes("edge") || lowerIdentity.includes("safari")

                        property string displayText: {
                            if (!activePlayer || !MprisController.stableTitle)
                                return "";
                            const title = MprisController.stableTitle;
                            const subtitle = isWebMedia ? (MprisController.stableArtist || cachedIdentity) : MprisController.stableArtist;
                            return subtitle.length > 0 ? title + " • " + subtitle : title;
                        }

                        anchors.verticalCenter: parent.verticalCenter
                        // Follows the one animated pill width; a second animation here drifts out of step with it.
                        width: Math.max(0, contentRoot.width - contentRoot.fixedContentWidth - Theme.spacingXS)
                        height: root.widgetThickness
                        visible: {
                            const size = widgetData?.mediaSize !== undefined ? widgetData.mediaSize : root.pluginMediaSize;
                            return size > 0;
                        }
                        clip: textWidth > 0 || contentRoot.measuredTextWidth < contentRoot.naturalTextWidth || width < contentRoot.measuredTextWidth
                        color: "transparent"

                        ScrollingText {
                            id: mediaText
                            width: contentRoot.measuredTextWidth
                            height: parent.height
                            visible: !root.lyricActive
                            text: textContainer.displayText
                            color: root.contentColor
                            font.pixelSize: Theme.barTextSize(root.barThickness, root.barConfig?.fontScale, root.barConfig?.maximizeWidgetText)
                            active: root.surfaceLive && root._isPlaying
                            animateTextChange: true
                        }

                        DBarWidgets.MediaLyricLine {
                            id: lyricLine
                            width: parent.width
                            maxWidth: root.textWidth > 0 ? Math.min(root.textWidth, contentRoot.textBudget) : contentRoot.textBudget
                            height: parent.height
                            visible: root.lyricActive
                            controller: LyricsService.controller
                            color: root.contentColor
                            font.pixelSize: mediaText.font.pixelSize
                            live: root.surfaceLive
                            playing: root.surfaceLive && root._isPlaying
                            scroll: SettingsData.widgetOption("music", root.widgetData, "mediaScrollLyrics")
                            sweep: SettingsData.widgetOption("music", root.widgetData, "mediaSmoothLyrics")
                        }

                        MouseArea {
                            anchors.fill: parent
                            enabled: root.playerAvailable
                            cursorShape: Qt.PointingHandCursor
                            onPressed: mouse => {
                                root.triggerRipple(this, mouse.x, mouse.y)
                                if (root.popoutTarget && root.popoutTarget.setTriggerPosition) {
                                    const globalPos = mapToItem(null, 0, 0);
                                    const currentScreen = root.parentScreen || Screen;
                                    const barPosition = root.axis?.edge === "left" ? 2 : (root.axis?.edge === "right" ? 3 : (root.axis?.edge === "top" ? 0 : 1));
                                    const pos = SettingsData.getPopupTriggerPosition(globalPos, currentScreen, root.barThickness, root.width, root.barSpacing, barPosition, root.barConfig);
                                    root.popoutTarget.setTriggerPosition(pos.x, pos.y, pos.width, root.section, currentScreen, barPosition, root.barThickness, root.barSpacing, root.barConfig);
                                }
                                root.clicked();
                            }
                        }
                    }
                }

                Row {
                    spacing: Theme.spacingXS
                    anchors.verticalCenter: parent.verticalCenter

                    NavButton {
                        mediaAction: "previous"
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    PlayButton {
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    NavButton {
                        mediaAction: "next"
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }
        }
    }
}
