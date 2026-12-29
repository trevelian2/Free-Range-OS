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
    property string open: ""         // which corner menu is showing
    property bool large: false
    property bool plain: false          // stronger contrast
    readonly property real grow: large ? 1.3 : 1
    property int session: 0
    property int normal: 0             // the everyday desktop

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
        open = ""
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
            Component.onCompleted: if (/plasma/i.test(name) && !/x11|big ?screen|mobile/i.test(name)) { root.session = index; root.normal = index }
        }
    }
    property var sessions: []
    Repeater {
        model: sessionModel
        Item {
            required property int index
            required property string name
            Component.onCompleted: root.sessions = [...root.sessions, { index: index, name: name }]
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
    Rectangle { anchors.fill: parent; color: "#000000"; opacity: root.plain ? 0.62 : 0 }
    MouseArea { anchors.fill: parent; onClicked: root.open = "" }

    Column {
        id: middle
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(root.height * 0.238)
        scale: root.grow
        transformOrigin: Item.Top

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
            visible: text !== ""
            text: root.problem || (keyboard.capsLock ? "Caps Lock is on" : "")
            color: "#ffffff"
            font { family: root.face; pixelSize: 13 }
        }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: ways.implicitWidth + 28
            height: 34
            radius: 5
            color: Qt.rgba(1, 1, 1, waysMouse.containsMouse || root.open === "ways" ? 0.12 : 0)
            Text { id: ways; anchors.centerIn: parent; text: "Other ways to sign in"; color: "#ffffff"; font { family: root.face; pixelSize: 13 } }
            MouseArea { id: waysMouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.open = root.open === "ways" ? "" : "ways" }
        }
        CornerMenu {
            visible: root.open === "ways"
            anchors.horizontalCenter: parent.horizontalCenter
            width: 260
            Repeater {
                model: root.sessions
                MenuItem {
                    required property var modelData
                    width: 250
                    label: modelData.index === root.normal ? "Desktop" : modelData.name
                    path: root.session === modelData.index ? "M5 12.500L10 17.500L19 7.500" : ""
                    onGo: { root.session = modelData.index; password.grab() }
                }
            }
            MenuItem { width: 250; label: "Use a different account"; onGo: root.pick(people.count) }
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

    // Network, accessibility and power
    Row {
        id: corner
        anchors { right: parent.right; bottom: parent.bottom; margins: 28 }
        spacing: 6
        CornerButton { which: "network"; label: "Network"; path: network.online ? "M2.500 9a14 14 0 0 1 19 0M5.800 12.500a9 9 0 0 1 12.400 0M9 16a4.500 4.500 0 0 1 6 0M12 19.300h.01" : "M2.500 9a14 14 0 0 1 19 0M5.800 12.500a9 9 0 0 1 12.400 0M9 16a4.500 4.500 0 0 1 6 0M12 19.300h.01M4 4L20 20" }
        CornerButton { which: "access"; label: "Accessibility"; path: "M12 3.200a1.600 1.600 0 1 0 0 3.200a1.600 1.600 0 1 0 0-3.200M4.500 8.500L10 10V14L8 20.500M19.500 8.500L14 10V14L16 20.500M10 10H14M10 14H14" }
        CornerButton { which: "power"; label: "Power"; path: "M12 3.500V12M7 6.500a8 8 0 1 0 10 0" }
    }
    CornerMenu {
        visible: root.open === "network"
        anchors { right: corner.right; bottom: corner.top; bottomMargin: 8 }
        width: 230
        Text { width: 220; height: 40; leftPadding: 14; verticalAlignment: Text.AlignVCenter; text: network.words; color: "#ffffff"; font { family: root.face; pixelSize: 14 } }
    }
    CornerMenu {
        visible: root.open === "access"
        anchors { right: corner.right; bottom: corner.top; bottomMargin: 8 }
        width: 210
        MenuItem { width: 200; label: "Larger text"; path: root.large ? "M5 12.500L10 17.500L19 7.500" : ""; stays: true; onGo: root.large = !root.large }
        MenuItem { width: 200; label: "Darker background"; path: root.plain ? "M5 12.500L10 17.500L19 7.500" : ""; stays: true; onGo: root.plain = !root.plain }
    }
    CornerMenu {
        visible: root.open === "power"
        anchors { right: corner.right; bottom: corner.top; bottomMargin: 8 }
        width: 168
        MenuItem { visible: sddm.canSuspend; label: "Sleep"; path: "M19.500 14.500A8 8 0 1 1 9.500 4.500a6.500 6.500 0 0 0 10 10Z"; onGo: sddm.suspend() }
        MenuItem { label: "Shut down"; path: "M12 3.500V12M7 6.500a8 8 0 1 0 10 0"; onGo: sddm.powerOff() }
        MenuItem { label: "Restart"; path: "M5 12a7 7 0 1 0 2.300-5.200M5 4V8H9"; onGo: sddm.reboot() }
    }
    // Kept separate so the screen still works if this part ever can't load
    Loader {
        id: network
        source: "Network.qml"
        readonly property bool online: item?.online ?? true
        readonly property string words: item?.words ?? "Network"
    }

    Component.onCompleted: { chosen = Math.max(0, Math.min(userModel.lastIndex, people.count)); password.grab() }

    component CornerButton: Rectangle {
        id: cb
        property string which
        property string label
        property string path
        width: 44
        height: 44
        radius: 6
        color: Qt.rgba(1, 1, 1, root.open === which ? 0.18 : cbMouse.containsMouse ? 0.12 : 0)
        Glyph { anchors.centerIn: parent; width: 20; height: 20; path: cb.path }
        MouseArea { id: cbMouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.open = root.open === cb.which ? "" : cb.which; Accessible.name: cb.label; Accessible.role: Accessible.Button }
    }
    component CornerMenu: Rectangle {
        default property alias rows: menuRows.data
        height: menuRows.height + 10
        radius: 8
        color: Qt.rgba(18 / 255, 38 / 255, 42 / 255, 0.97)
        border.color: Qt.rgba(1, 1, 1, 0.12)
        Column { id: menuRows; x: 5; y: 5 }
    }
    component MenuItem: Rectangle {
        id: pi
        property string label
        property string path
        property bool stays: false
        signal go
        width: 158
        height: 40
        radius: 5
        color: Qt.rgba(1, 1, 1, piMouse.containsMouse ? 0.12 : 0)
        Glyph { x: 14; anchors.verticalCenter: parent.verticalCenter; visible: pi.path; path: pi.path }
        Text { x: 44; width: parent.width - 50; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; textFormat: Text.PlainText; text: pi.label; color: "#ffffff"; font { family: root.face; pixelSize: 14 } }
        MouseArea { id: piMouse; anchors.fill: parent; hoverEnabled: true; onClicked: { if (!pi.stays) root.open = ""; pi.go() } }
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
