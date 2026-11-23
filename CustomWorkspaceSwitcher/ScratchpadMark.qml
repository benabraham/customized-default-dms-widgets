import QtQuick

// Custom: marks a window that belongs to a DMS scratchpad: a white dot with a black rim,
// meant to sit on the icon's bottom-right corner.
Rectangle {
    property real iconSize: 24
    readonly property real dotSize: Math.max(5, Math.round(iconSize * 0.3))

    width: dotSize
    height: dotSize
    radius: dotSize / 2
    color: "#ffffff"
    border.width: Math.max(1, Math.round(dotSize / 8))
    border.color: "#000000"
}
