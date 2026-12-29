pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects

Rectangle {
    id: root
    width: 1440
    height: 900
    color: "#0a1f24"

    readonly property string face: "Inter"
    property int chosen: 0              // which user; people.count means "Other user"
    readonly property bool other: chosen >= people.count
    property bool busy: false
    property string problem: ""
    property bool powerOpen: false
    property int session: 0

    function signIn() {
        const name = other ? otherName.text.trim() : people.itemAt(chosen).login
        if (!name || busy) {
            return
        }
        busy = true
        problem = ""
        sddm.login(name, password.text, session)
    }
    function pick(i) {
        chosen = i
        problem = ""
        password.text = ""
        powerOpen = false
        other ? otherName.grab() : password.grab()
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            root.busy = false
            root.problem = root.other ? "That name or password isn't right. Try again." : "That password isn't right. Try again."
            password.text = ""
            password.grab()
            shake.restart()
        }
        function onLoginSucceeded() { root.problem = "" }
    }

    // Use the normal desktop, whatever else is installed
    Repeater {
        model: sessionModel
        Item {
            required property int index
            required property string name
            Component.onCompleted: if (/plasma/i.test(name) && !/x11|big ?screen|mobile/i.test(name)) root.session = index
        }
    }
    // The people on this PC, as items we can ask
    Repeater {
        id: people
        model: userModel
        Item {
            required property string name
            required property string realName
            required property string icon
            readonly property string login: name
            readonly property string shown: (realName || name)
            readonly property string photo: /\.face\.icon$/.test(icon) && !/^file:\/\/\/(home|var\/home)/.test(icon) ? "" : icon
        }
        onCountChanged: root.chosen = Math.max(0, Math.min(userModel.lastIndex, count))
    }

    Image {
        anchors.fill: parent
        source: "file://" + config.background
        fillMode: Image.PreserveAspectCrop
        opacity: status === Image.Ready ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 260 } }
    }
    MouseArea { anchors.fill: parent; onClicked: root.powerOpen = false }

    Column {
        id: middle
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(root.height * 0.238)

        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 176
            height: 176
            Face { anchors.fill: parent; photo: root.other ? "" : (people.itemAt(root.chosen)?.photo ?? "") }
        }
        Item { width: 1; height: 22 }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.other ? "Other user" : (people.itemAt(root.chosen)?.shown ?? "")
            textFormat: Text.PlainText
            color: "#ffffff"
            font { family: root.face; pixelSize: 30; weight: Font.DemiBold; letterSpacing: -0.3 }
        }
        Item { width: 1; height: 20 }
        Field {
            id: otherName
            visible: root.other
            hint: "User name"
            onAccepted: password.grab()
        }
        Item { visible: root.other; width: 1; height: 10 }
        Field {
            id: password
            hint: "Password"
            secret: true
            enabled: !root.busy
            onAccepted: root.signIn()
            focus: true
            transform: Translate { id: nudge }
            Item {
                anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
                width: 40
                Rectangle { anchors { fill: parent; margins: 1 } radius: 4; color: Qt.rgba(1, 1, 1, go.containsMouse ? 0.16 : 0) }
                Glyph { anchors.centerIn: parent; width: 17; height: 17; visible: !root.busy; path: "M5 12H19M13 6L19 12L13 18" }
                Spinner { anchors.centerIn: parent; visible: root.busy }
                MouseArea { id: go; anchors.fill: parent; hoverEnabled: true; onClicked: root.signIn(); Accessible.name: "Sign in"; Accessible.role: Accessible.Button }
            }
        }
        Item { width: 1; height: 14 }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            height: 20
            text: root.problem || (keyboard.capsLock ? "Caps Lock is on" : "")
            color: "#ffffff"
            font { family: root.face; pixelSize: 13 }
        }
    }
    SequentialAnimation {
        id: shake
        NumberAnimation { target: nudge; property: "x"; to: 9; duration: 45 }
        NumberAnimation { target: nudge; property: "x"; to: -9; duration: 90 }
        NumberAnimation { target: nudge; property: "x"; to: 5; duration: 80 }
        NumberAnimation { target: nudge; property: "x"; to: 0; duration: 60 }
    }

    // Everyone who can sign in
    Column {
        anchors { left: parent.left; bottom: parent.bottom; margins: 28 }
        spacing: 4
        Repeater {
            model: Math.min(people.count, 6) + 1
            Rectangle {
                id: person
                required property int index
                readonly property int who: index < Math.min(people.count, 6) ? index : people.count
                readonly property bool isOther: who === people.count
                width: 210
                height: 48
                radius: 6
                color: Qt.rgba(1, 1, 1, root.chosen === who ? 0.13 : personMouse.containsMouse ? 0.09 : 0)
                Face { x: 10; anchors.verticalCenter: parent.verticalCenter; width: 32; height: 32; photo: person.isOther ? "" : (people.itemAt(person.who)?.photo ?? "") }
                Text { x: 54; width: 148; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; textFormat: Text.PlainText; text: person.isOther ? "Other user" : (people.itemAt(person.who)?.shown ?? ""); color: "#ffffff"; font { family: root.face; pixelSize: 14 } }
                MouseArea { id: personMouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.pick(person.who) }
            }
        }
    }

    // Power
    Rectangle {
        id: powerButton
        anchors { right: parent.right; bottom: parent.bottom; margins: 28 }
        width: 44
        height: 44
        radius: 6
        color: Qt.rgba(1, 1, 1, root.powerOpen ? 0.18 : powerMouse.containsMouse ? 0.12 : 0)
        Glyph { anchors.centerIn: parent; width: 20; height: 20; path: "M12 3.500V12M7 6.500a8 8 0 1 0 10 0" }
        MouseArea { id: powerMouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.powerOpen = !root.powerOpen; Accessible.name: "Power"; Accessible.role: Accessible.Button }
    }
    Rectangle {
        visible: root.powerOpen
        anchors { right: powerButton.right; bottom: powerButton.top; bottomMargin: 8 }
        width: 168
        height: powerItems.height + 10
        radius: 8
        color: Qt.rgba(18 / 255, 38 / 255, 42 / 255, 0.97)
        border.color: Qt.rgba(1, 1, 1, 0.12)
        Column {
            id: powerItems
            x: 5
            y: 5
            PowerItem { visible: sddm.canSuspend; label: "Sleep"; path: "M19.500 14.500A8 8 0 1 1 9.500 4.500a6.500 6.500 0 0 0 10 10Z"; onGo: sddm.suspend() }
            PowerItem { label: "Shut down"; path: "M12 3.500V12M7 6.500a8 8 0 1 0 10 0"; onGo: sddm.powerOff() }
            PowerItem { label: "Restart"; path: "M5 12a7 7 0 1 0 2.300-5.200M5 4V8H9"; onGo: sddm.reboot() }
        }
    }

    Component.onCompleted: { chosen = Math.max(0, Math.min(userModel.lastIndex, people.count)); password.grab() }

    component PowerItem: Rectangle {
        id: pi
        property string label
        property string path
        signal go
        width: 158
        height: 44
        radius: 5
        color: Qt.rgba(1, 1, 1, piMouse.containsMouse ? 0.12 : 0)
        Glyph { x: 14; anchors.verticalCenter: parent.verticalCenter; path: pi.path }
        Text { x: 44; anchors.verticalCenter: parent.verticalCenter; text: pi.label; color: "#ffffff"; font { family: root.face; pixelSize: 14 } }
        MouseArea { id: piMouse; anchors.fill: parent; hoverEnabled: true; onClicked: { root.powerOpen = false; pi.go() } }
    }
    component Face: Item {
        id: faceItem
        property string photo
        Rectangle { anchors.fill: parent; radius: width / 2; color: Qt.rgba(1, 1, 1, 0.16) }
        Glyph { anchors.centerIn: parent; width: parent.width / 2; height: width; stroke: parent.width > 100 ? 1.1 : 1.5; visible: picture.status !== Image.Ready; path: "M12 4a4 4 0 1 0 0 8a4 4 0 1 0 0-8M4.500 20.500a7.500 7.500 0 0 1 15 0" }
        Image {
            id: picture
            anchors.fill: parent
            source: faceItem.photo
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(352, 352)
            layer.enabled: true
            layer.effect: MultiEffect { maskEnabled: true; maskSource: round }
        }
        Item { id: round; anchors.fill: parent; visible: false; layer.enabled: true; Rectangle { anchors.fill: parent; radius: width / 2 } }
    }
    component Field: Rectangle {
        id: field
        property alias text: input.text
        property string hint
        property bool secret: false
        signal accepted
        anchors.horizontalCenter: parent.horizontalCenter
        width: 300
        height: 38
        radius: 5
        color: Qt.rgba(6 / 255, 22 / 255, 26 / 255, 0.62)
        border.color: Qt.rgba(1, 1, 1, input.activeFocus ? 0.5 : 0.28)
        function grab() { input.forceActiveFocus() }
        TextInput {
            id: input
            anchors { fill: parent; leftMargin: 12; rightMargin: field.secret ? 46 : 12 }
            verticalAlignment: TextInput.AlignVCenter
            clip: true
            focus: true
            echoMode: field.secret ? TextInput.Password : TextInput.Normal
            passwordCharacter: "\u2022"
            color: "#ffffff"
            selectionColor: "#2f9d8b"
            font { family: root.face; pixelSize: 14 }
            onAccepted: field.accepted()
            Text { anchors.verticalCenter: parent.verticalCenter; visible: !input.text; text: field.hint; color: "#c3cfcd"; font: input.font }
        }
    }
    component Spinner: Item {
        width: 18
        height: 18
        Repeater {
            model: 8
            Rectangle {
                required property int index
                x: 8 + 7 * Math.cos(index * Math.PI / 4)
                y: 8 + 7 * Math.sin(index * Math.PI / 4)
                width: 2.500
                height: 2.500
                radius: 1.250
                opacity: 0.25 + index / 10
            }
        }
        RotationAnimation on rotation { running: root.busy; from: 0; to: 360; duration: 900; loops: Animation.Infinite }
    }
}
