import QtQuick

Canvas {
    id: root
    property color accent: "#999999"
    property color surface: "#f6f6f6"
    onAccentChanged: requestPaint()
    onSurfaceChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
        var c = getContext("2d"), w = width, h = height, r = Math.min(28, h / 3)
        var fold = Math.min(54, h * .34)
        c.reset()
        c.beginPath()
        c.moveTo(r, 1); c.lineTo(w-r, 1); c.quadraticCurveTo(w-1, 1, w-1, r)
        c.lineTo(w-1, h-r); c.quadraticCurveTo(w-1, h-1, w-r, h-1)
        c.lineTo(r, h-1); c.quadraticCurveTo(1, h-1, 1, h-r)
        c.lineTo(1, r); c.quadraticCurveTo(1, 1, r, 1)
        c.fillStyle = accent; c.fill()
        c.beginPath()
        c.moveTo(r, 2); c.lineTo(w * .20, 2)
        c.bezierCurveTo(w * .30, 2, w * .27, fold, w * .37, fold)
        c.lineTo(w-r, fold); c.quadraticCurveTo(w-2, fold, w-2, fold+r)
        c.lineTo(w-2, h-r); c.quadraticCurveTo(w-2, h-2, w-r, h-2)
        c.lineTo(r, h-2); c.quadraticCurveTo(2, h-2, 2, h-r)
        c.lineTo(2, r); c.quadraticCurveTo(2, 2, r, 2)
        c.fillStyle = surface; c.fill()
    }
}
