import QtQuick
import Quickshell

Region {
    id: root

    required property int steps
    required property list<Component> corners
    readonly property int count: Math.min(100, steps)
    property bool ready: false

    // Keep the strips alive across frames. Only a quality change needs a new set.
    function rebuild(): void {
        const old = Array.from(regions);
        regions.length = 0;
        for (const region of old)
            region.destroy();

        for (const corner of corners) {
            for (let i = 0; i < count; ++i)
                regions.push(corner.createObject(root, { strip: i }));
        }
    }

    Component.onCompleted: {
        ready = true;
        rebuild();
    }
    onCountChanged: if (ready) rebuild()
}
