import QtQuick
import QtQuick.Shapes

// A line icon drawn on a 24 by 24 grid
Item {
    id: glyph
    property string path
    property color color: "#ffffff"
    property real stroke: 1.5
    implicitWidth: 18
    implicitHeight: 18
    Shape {
        width: 24
        height: 24
        scale: glyph.width / 24
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: glyph.color
            strokeWidth: glyph.stroke
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: glyph.path }
        }
    }
}
