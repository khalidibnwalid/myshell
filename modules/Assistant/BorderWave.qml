import "../../config/"
import QtQuick

// Sound-wave bars standing around the outline of a panel, pointing outward: a pill (rounded ends) or a
// tab that hangs from the top edge (open top). Sits on top of the panel with the panel's size; the bars
// are drawn outside of it. The wave is a moving pattern for now; feed `level` from a microphone later.
Item {
    id: root

    property bool active: true
    property bool openTop: false
    // distance between two bars along the outline
    property real spacing: 15
    // 0..1, how loud it is: scales every bar
    property real level: 1
    property real phase: 0
    readonly property var points: build(width, height, openTop, spacing)

    // the outline as {x, y, a} (position and the angle that points away from the panel)
    function build(w, h, tab, gap) {
        const r = tab ? 30 : h / 2;
        const segs = [];
        if (tab) {
            const top = 8, side = h - r - top, bar = w - 2 * r;
            segs.push({
                "len": side,
                "at": t => ({
                        "x": 0,
                        "y": top + side * t,
                        "nx": -1,
                        "ny": 0
                    })
            });
            segs.push({
                "len": Math.PI * r / 2,
                "at": t => ({
                        "x": r - r * Math.cos(Math.PI * t / 2),
                        "y": h - r + r * Math.sin(Math.PI * t / 2),
                        "nx": -Math.cos(Math.PI * t / 2),
                        "ny": Math.sin(Math.PI * t / 2)
                    })
            });
            segs.push({
                "len": bar,
                "at": t => ({
                        "x": r + bar * t,
                        "y": h,
                        "nx": 0,
                        "ny": 1
                    })
            });
            segs.push({
                "len": Math.PI * r / 2,
                "at": t => ({
                        "x": w - r + r * Math.sin(Math.PI * t / 2),
                        "y": h - r + r * Math.cos(Math.PI * t / 2),
                        "nx": Math.sin(Math.PI * t / 2),
                        "ny": Math.cos(Math.PI * t / 2)
                    })
            });
            segs.push({
                "len": side,
                "at": t => ({
                        "x": w,
                        "y": h - r - side * t,
                        "nx": 1,
                        "ny": 0
                    })
            });
        } else {
            const bar = w - 2 * r;
            segs.push({
                "len": bar,
                "at": t => ({
                        "x": r + bar * t,
                        "y": 0,
                        "nx": 0,
                        "ny": -1
                    })
            });
            segs.push({
                "len": Math.PI * r,
                "at": t => ({
                        "x": w - r + r * Math.sin(Math.PI * t),
                        "y": r - r * Math.cos(Math.PI * t),
                        "nx": Math.sin(Math.PI * t),
                        "ny": -Math.cos(Math.PI * t)
                    })
            });
            segs.push({
                "len": bar,
                "at": t => ({
                        "x": w - r - bar * t,
                        "y": h,
                        "nx": 0,
                        "ny": 1
                    })
            });
            segs.push({
                "len": Math.PI * r,
                "at": t => ({
                        "x": r - r * Math.sin(Math.PI * t),
                        "y": r + r * Math.cos(Math.PI * t),
                        "nx": -Math.sin(Math.PI * t),
                        "ny": Math.cos(Math.PI * t)
                    })
            });
        }
        let total = 0;
        for (let i = 0; i < segs.length; i++)
            total += segs[i].len;
        const n = Math.max(1, Math.round(total / gap));
        const out = [];
        for (let i = 0; i < n; i++) {
            let d = (i + 0.5) * total / n;
            for (let j = 0; j < segs.length; j++) {
                if (d <= segs[j].len) {
                    const p = segs[j].at(d / segs[j].len);
                    out.push({
                        "x": p.x,
                        "y": p.y,
                        "a": Math.atan2(p.nx, -p.ny) * 180 / Math.PI
                    });
                    break;
                }
                d -= segs[j].len;
            }
        }
        return out;
    }

    NumberAnimation on phase {
        from: 0
        to: 2 * Math.PI
        duration: 1800
        loops: Animation.Infinite
        running: root.active && root.visible
    }

    Repeater {
        model: root.points

        delegate: Item {
            id: bar

            required property var modelData
            required property int index
            // two slow sines, both repeat every turn of the phase so the loop has no jump
            readonly property real wave: 0.55 * Math.sin(root.phase + index * 0.8) + 0.45 * Math.sin(2 * root.phase + index * 1.7)
            readonly property real size: 4 + 12 * Math.max(0, Math.min(1, 0.5 + 0.5 * wave)) * root.level

            x: modelData.x
            y: modelData.y
            rotation: modelData.a

            Rectangle {
                x: -1.5
                y: -(3 + bar.size)
                width: 3
                height: bar.size
                radius: 1.5
                color: Appearance.accentColor
            }
        }
    }
}
