pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import org.kde.plasma.plasmoid

Item {
    id: root

    required property date now
    required property string time
    signal done

    readonly property int edge: 22
    readonly property color soft: "#a9bdb9"
    readonly property color gold: "#e9b04a"

    property int monthOffset: 0
    property date chosen: now
    property var events: []

    readonly property date shown: new Date(now.getFullYear(), now.getMonth() + monthOffset, 1)
    readonly property int firstDay: Qt.locale().firstDayOfWeek % 7

    width: 360 + 2 * edge
    height: 680 + edge + 6

    function key(d) { return Qt.formatDate(d, "yyyy-MM-dd") }
    function on(d) { const k = key(d); return events.filter(e => e.day === k).sort((a, b) => a.min - b.min) }
    function clock(min) { return min < 0 ? "All day" : new Date(2000, 0, 1, Math.floor(min / 60), min % 60).toLocaleTimeString(Qt.locale(), Locale.ShortFormat) }
    function save(next) { events = next; Plasmoid.configuration.events = JSON.stringify(next) }
    function reset() { monthOffset = 0; chosen = now; draft.text = "" }
    function add(text) {
        const m = text.match(/\b(1[0-2]|0?[1-9])(?::([0-5]\d))?\s*(am|pm)\b/i)
        const min = m ? (Number(m[1]) % 12 + (m[3].toLowerCase() === "pm" ? 12 : 0)) * 60 + Number(m[2] || 0) : -1
        const title = (m ? text.replace(m[0], "") : text).replace(/\s+/g, " ").trim() || "New event"
        save([...events, { day: key(chosen), min: min, title: title }])
    }
    Component.onCompleted: {
        try { events = JSON.parse(Plasmoid.configuration.events) } catch (e) { events = [] }
    }
    Keys.onEscapePressed: root.done()

    RectangularShadow { anchors.fill: panel; radius: 10; blur: 24; offset.y: 6; color: Qt.rgba(0, 0, 0, 0.5) }
    Rectangle {
        id: panel
        x: root.edge
        y: root.edge
        width: 360
        height: 680
        radius: 10
        color: Qt.rgba(20 / 255, 36 / 255, 41 / 255, 0.985)

        // The mountains, fading into the panel
        Item {
            width: parent.width
            height: 128
            layer.enabled: true
            layer.effect: MultiEffect { maskEnabled: true; maskSource: headMask }
            Image {
                anchors.fill: parent
                source: "file:///usr/share/freerange-store/hero.jpg"
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                sourceSize.width: 760
            }
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.rgba(10 / 255, 26 / 255, 30 / 255, 0.30) }
                    GradientStop { position: 0.7; color: Qt.rgba(20 / 255, 36 / 255, 41 / 255, 0.60) }
                    GradientStop { position: 1; color: Qt.rgba(20 / 255, 36 / 255, 41 / 255, 1) }
                }
            }
        }
        Item { id: headMask; width: 360; height: 128; visible: false; layer.enabled: true; Rectangle { anchors.fill: parent; topLeftRadius: 10; topRightRadius: 10 } }

        Text { x: 20; y: 46; text: root.time; color: "#ffffff"; font { family: "Inter"; pixelSize: 38; weight: Font.Medium; letterSpacing: -1 } }
        Text { x: 21; y: 92; text: Qt.formatDate(root.now, "dddd, MMMM d"); color: "#ffffff"; font { family: "Inter"; pixelSize: 14 } }

        Text { x: 20; y: 145; text: Qt.formatDate(root.shown, "MMMM yyyy"); color: "#ffffff"; font { family: "Inter"; pixelSize: 14; weight: Font.DemiBold } }
        Row {
            anchors { right: parent.right; rightMargin: 14 }
            y: 138
            Tap { visible: root.monthOffset !== 0; width: 60; label: "Today"; onGo: { root.monthOffset = 0; root.chosen = root.now } }
            Tap { path: "M14.500 6L8.500 12L14.500 18"; name: "Previous month"; onGo: root.monthOffset-- }
            Tap { path: "M9.500 6L15.500 12L9.500 18"; name: "Next month"; onGo: root.monthOffset++ }
        }
        Row {
            x: 16
            y: 174
            Repeater {
                model: 7
                Text {
                    required property int index
                    width: 328 / 7
                    height: 26
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: Qt.locale().dayName((index + root.firstDay) % 7, Locale.ShortFormat).slice(0, 2)
                    color: root.soft
                    font { family: "Inter"; pixelSize: 11 }
                }
            }
        }
        Grid {
            x: 16
            y: 200
            columns: 7
            Repeater {
                model: 42
                Item {
                    id: cell
                    required property int index
                    readonly property date day: new Date(root.shown.getFullYear(), root.shown.getMonth(), 1 - (root.shown.getDay() - root.firstDay + 7) % 7 + index)
                    readonly property bool today: root.key(day) === root.key(root.now)
                    readonly property bool picked: root.key(day) === root.key(root.chosen)
                    readonly property int plans: Math.min(3, root.on(day).length)
                    width: 328 / 7
                    height: 40
                    Rectangle {
                        anchors.centerIn: parent
                        width: 38
                        height: 38
                        radius: 19
                        color: cell.today ? root.gold : Qt.rgba(1, 1, 1, cell.picked ? 0.14 : dayMouse.containsMouse ? 0.08 : 0)
                        Text { anchors.centerIn: parent; anchors.verticalCenterOffset: cell.plans ? -2 : 0; text: cell.day.getDate(); color: cell.today ? "#14242a" : cell.day.getMonth() === root.shown.getMonth() ? "#ffffff" : "#8fa5a1"; font { family: "Inter"; pixelSize: 13; weight: cell.today ? Font.DemiBold : Font.Normal } }
                        Row { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 4 } spacing: 2; Repeater { model: cell.plans; Rectangle { width: 4; height: 4; radius: 2; color: cell.today ? "#14242a" : root.gold } } }
                    }
                    MouseArea {
                        id: dayMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            const d = cell.day
                            root.chosen = d
                            root.monthOffset = (d.getFullYear() - root.now.getFullYear()) * 12 + d.getMonth() - root.now.getMonth()
                        }
                    }
                }
            }
        }
        Rectangle { x: 20; y: 450; width: 320; height: 1; color: Qt.rgba(1, 1, 1, 0.09) }
        Text {
            x: 20
            y: 465
            text: root.key(root.chosen) === root.key(root.now) ? "Today" : Qt.formatDate(root.chosen, "dddd, MMMM d")
            color: "#ffffff"
            font { family: "Inter"; pixelSize: 13; weight: Font.DemiBold }
        }
        ListView {
            id: agenda
            x: 12
            y: 490
            width: 336
            height: 130
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.on(root.chosen)
            delegate: Item {
                id: plan
                required property var modelData
                width: agenda.width
                height: 46
                HoverHandler { id: planHover }
                HoverBox { anchors.fill: parent; on: planHover.hovered }
                Rectangle { x: 8; anchors.verticalCenter: parent.verticalCenter; width: 3; height: 32; radius: 2; color: root.gold }
                Text { x: 23; y: 6; width: 270; elide: Text.ElideRight; textFormat: Text.PlainText; text: plan.modelData.title; color: "#ffffff"; font { family: "Inter"; pixelSize: 13 } }
                Text { x: 23; y: 24; text: root.clock(plan.modelData.min); color: root.soft; font { family: "Inter"; pixelSize: 12 } }
                Tap { visible: planHover.hovered; anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter } path: "M7 7L17 17M17 7L7 17"; name: "Remove"; onGo: root.save(root.events.filter(e => e !== plan.modelData)) }
            }
            Text { visible: agenda.count === 0; x: 8; y: 4; text: "Nothing planned"; color: root.soft; font { family: "Inter"; pixelSize: 13 } }
        }
        Rectangle {
            x: 16
            y: 628
            width: 328
            height: 36
            radius: 6
            color: Qt.rgba(1, 1, 1, draft.activeFocus ? 0.11 : 0.07)
            TextInput {
                id: draft
                anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                verticalAlignment: TextInput.AlignVCenter
                clip: true
                maximumLength: 120
                color: "#ffffff"
                selectionColor: "#2f9d8b"
                font { family: "Inter"; pixelSize: 13 }
                onAccepted: if (text.trim()) { root.add(text); text = "" }
                Text { anchors { verticalCenter: parent.verticalCenter } visible: !draft.text; text: "Add an event, like 7pm Dinner"; color: root.soft; font: draft.font }
            }
        }
        Rectangle { anchors.fill: parent; radius: 10; color: "transparent"; border.color: Qt.rgba(1, 1, 1, 0.12) }
    }

    component Tap: Item {
        id: tap
        property string path
        property string label
        property string name: label
        signal go
        width: 32
        height: 32
        Accessible.name: name
        Accessible.role: Accessible.Button
        HoverBox { anchors.fill: parent; on: tapMouse.containsMouse }
        Glyph { anchors.centerIn: parent; width: 16; height: 16; stroke: 1.7; visible: tap.path; path: tap.path }
        Text { anchors.centerIn: parent; text: tap.label; color: "#f3c56f"; font { family: "Inter"; pixelSize: 13 } }
        MouseArea { id: tapMouse; anchors.fill: parent; hoverEnabled: true; onClicked: tap.go() }
    }
}
