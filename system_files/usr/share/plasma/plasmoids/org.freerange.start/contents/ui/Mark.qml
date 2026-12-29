import QtQuick
import QtQuick.Shapes

// The logo, drawn wide for the start button
Item {
    id: mark
    implicitWidth: 54
    implicitHeight: 27
    Shape {
        width: 72
        height: 36
        scale: mark.width / 72
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: "transparent"
            fillGradient: LinearGradient {
                x1: 4; y1: 4; x2: 40; y2: 34
                GradientStop { position: 0; color: "#8ff5da" }
                GradientStop { position: 1; color: "#1c9c86" }
            }
            PathSvg { path: "M2.200 28.900L19.700 5.400A3.500 3.500 0 0 1 25.300 5.400L39.300 24.400A3.500 3.500 0 0 1 33.700 28.600L22.500 13.400L7.800 33.100A3.500 3.500 0 0 1 2.200 28.900Z" }
        }
        ShapePath {
            strokeColor: "transparent"
            fillGradient: LinearGradient {
                x1: 34; y1: 2; x2: 68; y2: 34
                GradientStop { position: 0; color: "#ffe08a" }
                GradientStop { position: 1; color: "#f2952f" }
            }
            PathSvg { path: "M32.200 12.300L39.700 3.300A3.500 3.500 0 0 1 45 3.100L69.500 28.600A3.500 3.500 0 0 1 64.500 33.400L42.700 10.700L37.800 16.700A3.500 3.500 0 0 1 32.200 12.300Z" }
        }
    }
}
