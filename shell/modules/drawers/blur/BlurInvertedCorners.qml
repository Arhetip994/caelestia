pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Caelestia.Config

BlurStrips {
    id: root
    required property string vAnchor
    required property string hAnchor
    required property int blurQuality
    required property real bX
    required property real bY
    required property real bW
    required property real bH
    required property real ir

    steps: Math.max(1, blurQuality)

    readonly property bool masked: GlobalConfig.appearance.blurMask && ir >= 1
    readonly property bool hasTopLeft: masked && (vAnchor === "top" || vAnchor === "both") && hAnchor !== "left" && hAnchor !== "both"
    readonly property bool hasTopRight: masked && (vAnchor === "top" || vAnchor === "both") && hAnchor !== "right" && hAnchor !== "both"
    readonly property bool hasBottomLeft: masked && (vAnchor === "bottom" || vAnchor === "both") && hAnchor !== "left" && hAnchor !== "both"
    readonly property bool hasBottomRight: masked && (vAnchor === "bottom" || vAnchor === "both") && hAnchor !== "right" && hAnchor !== "both"
    readonly property bool hasLeftTop: masked && (hAnchor === "left" || hAnchor === "both") && vAnchor !== "top" && vAnchor !== "both"
    readonly property bool hasLeftBottom: masked && (hAnchor === "left" || hAnchor === "both") && vAnchor !== "bottom" && vAnchor !== "both"
    readonly property bool hasRightTop: masked && (hAnchor === "right" || hAnchor === "both") && vAnchor !== "top" && vAnchor !== "both"
    readonly property bool hasRightBottom: masked && (hAnchor === "right" || hAnchor === "both") && vAnchor !== "bottom" && vAnchor !== "both"

    // Concave fillet geometry computed once per step count; uses the outer edge (prev / steps)
    // so strips cover the full SDF arc up to the tip without leaving an unblurred gap.
    readonly property var strips: {
        const yo = [], wVal = [];
        for (let i = 1; i <= 100; ++i) {
            const m = Math.ceil(i * steps / 100);
            const prev = Math.ceil((i - 1) * steps / 100);
            if (m === prev)
                continue;
            yo.push(m / steps);
            wVal.push(1 - Math.sqrt(1 - Math.pow(1 - prev / steps, 2)));
        }
        return { yo, wVal };
    }

    corners: [
        Component {
            Region {
                required property int strip
                x: root.hasTopLeft ? Math.floor(root.bX - root.ir * root.strips.wVal[strip]) : 0
                y: root.hasTopLeft ? root.bY : 0
                width: root.hasTopLeft ? root.bX - Math.floor(root.bX - root.ir * root.strips.wVal[strip]) : 0
                height: root.hasTopLeft ? Math.ceil(root.ir * root.strips.yo[strip]) : 0
            }
        },
        Component {
            Region {
                required property int strip
                x: root.hasTopRight ? root.bX + root.bW : 0
                y: root.hasTopRight ? root.bY : 0
                width: root.hasTopRight ? Math.ceil(root.ir * root.strips.wVal[strip]) : 0
                height: root.hasTopRight ? Math.ceil(root.ir * root.strips.yo[strip]) : 0
            }
        },
        Component {
            Region {
                required property int strip
                x: root.hasBottomLeft ? Math.floor(root.bX - root.ir * root.strips.wVal[strip]) : 0
                y: root.hasBottomLeft ? Math.floor(root.bY + root.bH - root.ir * root.strips.yo[strip]) : 0
                width: root.hasBottomLeft ? root.bX - Math.floor(root.bX - root.ir * root.strips.wVal[strip]) : 0
                height: root.hasBottomLeft ? root.bY + root.bH - Math.floor(root.bY + root.bH - root.ir * root.strips.yo[strip]) : 0
            }
        },
        Component {
            Region {
                required property int strip
                x: root.hasBottomRight ? root.bX + root.bW : 0
                y: root.hasBottomRight ? Math.floor(root.bY + root.bH - root.ir * root.strips.yo[strip]) : 0
                width: root.hasBottomRight ? Math.ceil(root.ir * root.strips.wVal[strip]) : 0
                height: root.hasBottomRight ? root.bY + root.bH - Math.floor(root.bY + root.bH - root.ir * root.strips.yo[strip]) : 0
            }
        },
        Component {
            Region {
                required property int strip
                x: root.hasLeftTop ? root.bX : 0
                y: root.hasLeftTop ? Math.floor(root.bY - root.ir * root.strips.wVal[strip]) : 0
                width: root.hasLeftTop ? Math.ceil(root.ir * root.strips.yo[strip]) : 0
                height: root.hasLeftTop ? root.bY - Math.floor(root.bY - root.ir * root.strips.wVal[strip]) : 0
            }
        },
        Component {
            Region {
                required property int strip
                x: root.hasLeftBottom ? root.bX : 0
                y: root.hasLeftBottom ? root.bY + root.bH : 0
                width: root.hasLeftBottom ? Math.ceil(root.ir * root.strips.yo[strip]) : 0
                height: root.hasLeftBottom ? Math.ceil(root.ir * root.strips.wVal[strip]) : 0
            }
        },
        Component {
            Region {
                required property int strip
                x: root.hasRightTop ? Math.floor(root.bX + root.bW - root.ir * root.strips.yo[strip]) : 0
                y: root.hasRightTop ? Math.floor(root.bY - root.ir * root.strips.wVal[strip]) : 0
                width: root.hasRightTop ? root.bX + root.bW - Math.floor(root.bX + root.bW - root.ir * root.strips.yo[strip]) : 0
                height: root.hasRightTop ? root.bY - Math.floor(root.bY - root.ir * root.strips.wVal[strip]) : 0
            }
        },
        Component {
            Region {
                required property int strip
                x: root.hasRightBottom ? Math.floor(root.bX + root.bW - root.ir * root.strips.yo[strip]) : 0
                y: root.hasRightBottom ? root.bY + root.bH : 0
                width: root.hasRightBottom ? root.bX + root.bW - Math.floor(root.bX + root.bW - root.ir * root.strips.yo[strip]) : 0
                height: root.hasRightBottom ? Math.ceil(root.ir * root.strips.wVal[strip]) : 0
            }
        }
    ]
}
