pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Caelestia.Config

BlurStrips {
    id: root
    required property string vAnchor
    required property string hAnchor
    required property int blurQuality
    required property real inLeft
    required property real inRight
    required property real inTop
    required property real inBottom
    required property real rTop
    required property real rBottom
    required property real rLeft
    required property real rRight

    steps: Math.max(1, blurQuality)

    // The strip geometry depends only on steps, so it is computed once here
    // instead of in every region binding on every animation frame.
    readonly property bool masked: GlobalConfig.appearance.blurMask
    readonly property var strips: {
        const yo = [], xVal = [];
        for (let i = 1; i <= 100; ++i) {
            const m = Math.ceil(i * steps / 100);
            const prev = Math.ceil((i - 1) * steps / 100);
            if (m === prev)
                continue;
            yo.push(m / steps);
            // Width at the strip's outer edge, so the steps cover the arc instead
            // of leaving notches inside it; the region snaps to whole pixels anyway.
            xVal.push(Math.sqrt(1 - Math.pow(prev / steps, 2)));
        }
        return { yo, xVal };
    }

    property real rTL: Math.min(rTop, rLeft)
    property real rTR: Math.min(rTop, rRight)
    property real rBL: Math.min(rBottom, rLeft)
    property real rBR: Math.min(rBottom, rRight)
    readonly property bool hasTL: masked && rTL >= 1
    readonly property bool hasTR: masked && rTR >= 1
    readonly property bool hasBL: masked && rBL >= 1
    readonly property bool hasBR: masked && rBR >= 1

    property real tlX: 0
    property real tlY: 0
    property real tlW: 1
    property real tlH: 1

    property real trX: -1
    property real trY: 0
    property real trW: 1
    property real trH: 1

    property real blX: 0
    property real blY: -1
    property real blW: 1
    property real blH: 1

    property real brX: -2
    property real brY: -2
    property real brW: 2
    property real brH: 2

    corners: [
        Component {
            Region {
                required property int strip
                x: root.hasTL ? root.inLeft - root.rTL * root.strips.xVal[strip] + root.tlX : 0
                y: root.hasTL ? root.inTop - root.rTL * root.strips.yo[strip] + root.tlY : 0
                width: root.hasTL ? root.rTL * root.strips.xVal[strip] + root.tlW : 0
                height: root.hasTL ? root.rTL * root.strips.yo[strip] + root.tlH : 0
            }
        },
        Component {
            Region {
                required property int strip
                x: root.hasTR ? root.inRight + root.trX : 0
                y: root.hasTR ? root.inTop - root.rTR * root.strips.yo[strip] + root.trY : 0
                width: root.hasTR ? root.rTR * root.strips.xVal[strip] + root.trW : 0
                height: root.hasTR ? root.rTR * root.strips.yo[strip] + root.trH : 0
            }
        },
        Component {
            Region {
                required property int strip
                x: root.hasBL ? root.inLeft - root.rBL * root.strips.xVal[strip] + 1 + root.blX : 0
                y: root.hasBL ? root.inBottom + root.blY : 0
                width: root.hasBL ? root.rBL * root.strips.xVal[strip] + root.blW : 0
                height: root.hasBL ? root.rBL * root.strips.yo[strip] + root.blH : 0
            }
        },
        Component {
            Region {
                required property int strip
                x: root.hasBR ? root.inRight + root.brX : 0
                y: root.hasBR ? root.inBottom + root.brY : 0
                width: root.hasBR ? root.rBR * root.strips.xVal[strip] + root.brW : 0
                height: root.hasBR ? root.rBR * root.strips.yo[strip] + root.brH : 0
            }
        }
    ]
}
