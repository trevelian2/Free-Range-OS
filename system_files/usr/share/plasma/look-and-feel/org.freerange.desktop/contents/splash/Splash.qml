import QtQuick

// Between signing in and the desktop: the same picture as the sign-in screen, so
// nothing jumps, with a small ring while things load.
Rectangle {
    id: root
    property int stage
    color: "#0b1f24"

    Image {
        anchors.fill: parent
        source: "file:///usr/share/wallpapers/FreeRange/login.jpg"
        fillMode: Image.PreserveAspectCrop
        asynchronous: false
    }
    Item {
        anchors.centerIn: parent
        width: 44
        height: 44
        Repeater {
            model: 8
            Rectangle {
                required property int index
                width: 5
                height: 5
                radius: 2.5
                color: "#ffffff"
                opacity: 1 - index / 8
                x: 19.5 + 16 * Math.sin(-index * Math.PI / 5.4)
                y: 19.5 - 16 * Math.cos(-index * Math.PI / 5.4)
            }
        }
        RotationAnimator on rotation { from: 0; to: 360; duration: 1100; loops: Animation.Infinite; running: true }
    }
}
