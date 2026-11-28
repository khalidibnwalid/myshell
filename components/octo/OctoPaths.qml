import QtQuick
import QtQuick.Shapes

// A drawing of the Octo mascot's extras (hearts, the "?", zzz, motion lines): SVG paths in the
// engine's own units, with the translate/scale the engine's data gives them.
Item {
    id: root

    property var tf: [0, 0, 1, 1]
    property var paths: []
    property color fillColor: "#0d0d0d"

    transform: [
        Scale {
            xScale: root.tf[2]
            yScale: root.tf[3]
        },
        Translate {
            x: root.tf[0]
            y: root.tf[1]
        }
    ]

    Repeater {
        model: root.paths

        Shape {
            required property string modelData

            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: root.fillColor
                strokeColor: "transparent"
                strokeWidth: -1

                PathSvg {
                    path: modelData
                }
            }
        }
    }
}
