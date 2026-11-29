// 60 sample line graph drawn on a Canvas. No external library. `values` is an array of numbers; the scale is
// the largest value seen (or `maxValue` when set, e.g. 100 for a percentage).
import QtQuick

Canvas {
    id: root
    property var values: []
    property color lineColor: Theme.accent
    property real maxValue: 0
    onValuesChanged: requestPaint()
    onLineColorChanged: requestPaint()
    onPaint: {
        var ctx = getContext("2d")
        ctx.clearRect(0, 0, width, height)
        var v = values
        if (!v || v.length < 2) return
        var mx = maxValue > 0 ? maxValue : 1
        if (maxValue <= 0) for (var i = 0; i < v.length; i++) mx = Math.max(mx, v[i])
        ctx.strokeStyle = lineColor
        ctx.lineWidth = 1.5
        ctx.lineJoin = "round"
        ctx.beginPath()
        var step = width / 59
        var x0 = width - (v.length - 1) * step
        for (var j = 0; j < v.length; j++) {
            var y = height - 2 - (height - 4) * Math.min(1, v[j] / mx)
            if (j === 0) ctx.moveTo(x0, y)
            else ctx.lineTo(x0 + j * step, y)
        }
        ctx.stroke()
    }
}
