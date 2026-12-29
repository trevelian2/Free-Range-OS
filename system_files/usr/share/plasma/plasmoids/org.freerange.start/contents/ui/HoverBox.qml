import QtQuick

Rectangle {
    property bool on: false
    property bool lit: false
    radius: 6
    color: lit ? Qt.rgba(1, 1, 1, 0.16) : on ? Qt.rgba(1, 1, 1, 0.10) : "transparent"
}
