import QtQuick
import QtQuick.Shapes
import "OctoData.js" as OctoData
import "octo.js" as Engine

// The Octo mascot (Pictures/Mascots/engine, ported): a skinned white octopus that sleeps, looks
// around while it scans, jumps and waves when it knows you, and sweats when it does not.
// mood: "idle" | "scan" | "success" | "fail" | "unlock". Springs make every change interruptible.
Item {
    id: root

    property string mood: "idle"
    property int attempt: 1
    property bool running: visible
    property color inkColor: "#0d0d0d"
    property color fillColor: "#ffffff"
    property color borderColor: "#c4c4c8"
    property color heartColor: "#e63946"
    // after a miss or a match Octo settles into the calm awake pose by itself
    property bool settleAfter: true
    // an item whose top middle is where the camera is (the screen, a window): the eyes look at it while scanning
    property Item cameraRef: null
    // a face the camera sees, as a gaze offset (see services/FaceTrack): while it scans the eyes follow it
    property bool faceSeen: false
    property real faceX: 0
    property real faceY: 0

    // the screen can move or be resized while it scans
    Timer {
        interval: 1000
        running: root.visible && root.cameraRef !== null
        repeat: true
        onTriggered: root.aim()
    }

    // the engine's events: success-done, fail-done, locked-out, unlocked
    signal finished(string event)

    // the mascot's own space (viewBox -120 -280 1760 2296), shown scaled into this item
    readonly property real unit: width / 1760
    implicitWidth: 150
    implicitHeight: Math.round(implicitWidth * 2296 / 1760)

    // the eyes turn heart-coloured while it is in love
    readonly property color eyeColor: f && f.he > 0.01 ? Qt.tint(inkColor, Qt.alpha(heartColor, Math.min(1, f.he))) : inkColor

    property var f: null
    property var engine: null
    readonly property var dat: OctoData.DATA

    // the direction from Octo's eyes to the camera, as a gaze offset
    function aim() {
        if (!engine)
            return;
        if (!cameraRef) {
            engine.setLook(null, 0);
            return;
        }
        const t = root.mapFromItem(cameraRef, cameraRef.width / 2, 0);
        const dx = t.x - width / 2, dy = t.y - height * 0.42;
        const len = Math.max(1, Math.hypot(dx, dy));
        engine.setLook(dx / len * 90, dy / len * 64);
    }

    function sync() {
        if (engine)
            engine.setState(mood, {
                attempt: attempt
            });
    }

    onMoodChanged: {
        aim();
        sync();
    }
    onCameraRefChanged: aim()
    onFaceSeenChanged: pushFace()
    onFaceXChanged: pushFace()
    onFaceYChanged: pushFace()

    function pushFace() {
        if (!engine)
            return;
        if (faceSeen)
            engine.setTrack(faceX, faceY);
        else
            engine.setTrack(null, 0);
    }
    Component.onCompleted: {
        engine = Engine.create(OctoData.DATA, Math.floor(Math.random() * 1e6), false);
        engine.onEvent = ev => {
            if (root.settleAfter && (ev === "fail-done" || ev === "success-done"))
                engine.setState("awake");
            root.finished(ev);
        };
        sync();
        f = engine.frame();
        Qt.callLater(aim);
    }

    // one step and one new drawing per screen frame, as in the HTML reference
    FrameAnimation {
        running: root.running && root.engine !== null
        onTriggered: {
            root.engine.step(Math.min(frameTime, 0.05));
            root.f = root.engine.frame();
        }
    }

    // draws in the engine's units and scales the whole picture down
    Item {
        id: world

        width: 1760
        height: 2296
        scale: root.unit
        transformOrigin: Item.TopLeft
        visible: root.f !== null

        Item {
            id: scene

            // the viewBox starts at -120 -280
            readonly property real gs: root.f ? root.f.scene.s : 1

            x: 120 + (root.f ? root.f.scene.x : 0) + root.dat.pivot[0] * (1 - gs)
            y: 280 + (root.f ? root.f.scene.y : 0) + root.dat.pivot[1] * (1 - gs)
            scale: gs
            transformOrigin: Item.TopLeft
            opacity: root.f ? root.f.scene.op : 1

            // the thick outline is drawn by the geometry renderer: the curve renderer leaves
            // thin black streaks across the body where the outline folds
            Shape {
                preferredRendererType: Shape.GeometryRenderer
                layer.enabled: true
                layer.samples: 2

                ShapePath {
                    fillColor: root.fillColor
                    strokeColor: root.borderColor
                    strokeWidth: root.dat.lineW
                    joinStyle: ShapePath.RoundJoin
                    capStyle: ShapePath.RoundCap

                    PathSvg {
                        path: root.f ? root.f.body : ""
                    }
                }
            }

            // hearts, rays, sweat and the like ride on the head
            Item {
                transform: Matrix4x4 {
                    matrix: root.f ? Qt.matrix4x4(root.f.head[0], root.f.head[2], 0, root.f.head[4], root.f.head[1], root.f.head[3], 0, root.f.head[5], 0, 0, 1, 0, 0, 0, 0, 1) : Qt.matrix4x4()
                }

                Item {
                    transform: [
                        Scale {
                            xScale: root.dat.decoMap.s
                            yScale: root.dat.decoMap.s
                        },
                        Translate {
                            x: root.dat.decoMap.tx
                            y: root.dat.decoMap.ty
                        }
                    ]

                    Repeater {
                        model: Object.keys(root.dat.expressions).filter(n => root.dat.expressions[n].deco && n !== "sleepy" && n !== "happy" && n !== "heartEyes")

                        OctoPaths {
                            required property string modelData

                            tf: root.dat.expressions[modelData].deco.tf
                            paths: root.dat.expressions[modelData].deco.p
                            fillColor: root.inkColor
                            opacity: root.f && root.f.deco[modelData] ? root.f.deco[modelData][0] : 0
                            visible: opacity > 0.01
                        }
                    }

                    OctoPaths {
                        tf: root.dat.question.tf
                        paths: root.dat.question.p
                        fillColor: root.inkColor
                        opacity: root.f ? root.f.q[0] : 0
                        visible: opacity > 0.01
                    }

                    // the sleep Zs rise, grow and fade
                    Repeater {
                        model: 3

                        Item {
                            id: zed

                            required property int index
                            readonly property var zi: root.f && root.f.z.length > index ? root.f.z[index] : null

                            opacity: zi ? zi.op : 0
                            visible: opacity > 0.01
                            transform: [
                                Translate {
                                    x: zed.zi ? -zed.zi.cx : 0
                                    y: zed.zi ? -zed.zi.cy : 0
                                },
                                Scale {
                                    xScale: zed.zi ? zed.zi.sc : 1
                                    yScale: zed.zi ? zed.zi.sc : 1
                                },
                                Rotation {
                                    angle: zed.zi ? zed.zi.rot : 0
                                },
                                Translate {
                                    x: zed.zi ? zed.zi.x : 0
                                    y: zed.zi ? zed.zi.y : 0
                                }
                            ]

                            OctoPaths {
                                tf: root.dat.zs[root.dat.zs.length - 1].tf
                                paths: root.dat.zs[root.dat.zs.length - 1].p
                                fillColor: root.inkColor
                            }
                        }
                    }
                }
            }

            // the eyes and the mouth
            Shape {
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    fillColor: root.eyeColor
                    strokeColor: root.f && root.f.eyeStroke > 0.5 ? root.eyeColor : "transparent"
                    strokeWidth: root.f && root.f.eyeStroke > 0.5 ? root.f.eyeStroke : -1
                    joinStyle: ShapePath.RoundJoin

                    PathSvg {
                        path: root.f ? root.f.eyeL : ""
                    }
                }

                ShapePath {
                    fillColor: root.eyeColor
                    strokeColor: root.f && root.f.eyeStroke > 0.5 ? root.eyeColor : "transparent"
                    strokeWidth: root.f && root.f.eyeStroke > 0.5 ? root.f.eyeStroke : -1
                    joinStyle: ShapePath.RoundJoin

                    PathSvg {
                        path: root.f ? root.f.eyeR : ""
                    }
                }

                ShapePath {
                    fillColor: root.inkColor
                    strokeColor: "transparent"
                    strokeWidth: -1

                    PathSvg {
                        path: root.f ? root.f.mouth : ""
                    }
                }
            }

            // hearts float up from the head and fade
            Repeater {
                model: 14

                Item {
                    id: heart

                    required property int index
                    readonly property var h: root.f && root.f.hearts.length > index ? root.f.hearts[index] : null

                    opacity: h ? h.op : 0
                    visible: opacity > 0.01
                    transform: [
                        Translate {
                            x: heart.h ? -root.dat.hearts[heart.h.gi].cx : 0
                            y: heart.h ? -root.dat.hearts[heart.h.gi].cy : 0
                        },
                        Scale {
                            xScale: heart.h ? heart.h.k : 1
                            yScale: heart.h ? heart.h.k : 1
                        },
                        Rotation {
                            angle: heart.h ? heart.h.rot : 0
                        },
                        Translate {
                            x: heart.h ? heart.h.x : 0
                            y: heart.h ? heart.h.y : 0
                        }
                    ]

                    Item {
                        transform: [
                            Scale {
                                xScale: root.dat.decoMap.s
                                yScale: root.dat.decoMap.s
                            },
                            Translate {
                                x: root.dat.decoMap.tx
                                y: root.dat.decoMap.ty
                            }
                        ]

                        OctoPaths {
                            tf: root.dat.expressions.heartEyes.deco.tf
                            paths: heart.h ? [root.dat.hearts[heart.h.gi].d] : []
                            fillColor: root.heartColor
                        }
                    }
                }
            }

            // motion lines under the body while it rises
            Item {
                x: root.f ? root.f.lines.x : 0
                y: root.f ? root.f.lines.y : 0
                opacity: root.f ? root.f.lines.op : 0
                visible: opacity > 0.01
                transform: Scale {
                    yScale: root.f ? root.f.lines.sy : 1
                }

                Item {
                    x: -root.dat.lines.bcx
                    y: -root.dat.lines.top

                    OctoPaths {
                        tf: root.dat.lines.tf
                        paths: root.dat.lines.p
                        fillColor: root.inkColor
                    }
                }
            }
        }
    }
}
