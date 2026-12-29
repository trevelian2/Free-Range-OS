import QtQuick
import QtQuick.Layouts
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid

PlasmoidItem {
    id: clock

    preferredRepresentation: compactRepresentation
    // Never shown: the popup below is our own window. Plasma needs one to exist
    // before it gives the taskbar button its size.
    fullRepresentation: Item { implicitWidth: 1; implicitHeight: 1 }
    activationTogglesExpanded: false
    onExpandedChanged: if (expanded) Qt.callLater(() => expanded = false)
    toolTipMainText: calendar.visible ? "" : Qt.formatDate(now, "dddd, MMMM d, yyyy")
    toolTipSubText: ""

    property date now: new Date()
    readonly property string time: now.toLocaleTimeString(Qt.locale(), Locale.ShortFormat)

    // Wake up right as the minute changes, not every second
    Timer {
        id: tick
        running: true
        repeat: true
        interval: 60000 - (Date.now() % 60000) + 20
        onTriggered: { clock.now = new Date(); interval = 60000 - (Date.now() % 60000) + 20 }
    }

    Connections {
        target: Plasmoid
        function onActivated() { calendar.visible ? calendar.close() : calendar.open() }
    }

    compactRepresentation: MouseArea {
        id: button
        Layout.minimumWidth: Math.ceil(Math.max(timeText.implicitWidth, dateText.implicitWidth)) + 18
        Layout.maximumWidth: Layout.minimumWidth
        implicitWidth: Layout.minimumWidth
        implicitHeight: 44
        hoverEnabled: true
        Accessible.name: "Clock and calendar, " + clock.time
        Accessible.role: Accessible.Button
        property bool wasOpen: false
        onPressed: wasOpen = calendar.visible || calendar.justClosed
        onClicked: wasOpen ? calendar.close() : calendar.open()
        Component.onCompleted: calendar.visualParent = button
        HoverBox { anchors { fill: parent; topMargin: 2; bottomMargin: 2 } on: button.containsMouse; lit: calendar.visible }
        Column {
            anchors { right: parent.right; rightMargin: 9; verticalCenter: parent.verticalCenter }
            Text { id: timeText; anchors.right: parent.right; text: clock.time; color: "#ffffff"; font { family: "Inter"; pixelSize: 12 } }
            Text { id: dateText; anchors.right: parent.right; text: clock.now.toLocaleDateString(Qt.locale(), Qt.locale().dateFormat(Locale.ShortFormat).replace(/y+/, "yyyy")); color: "#ffffff"; font { family: "Inter"; pixelSize: 12 } }
        }
    }

    PlasmaCore.Dialog {
        id: calendar
        property bool justClosed: false
        flags: Qt.WindowStaysOnTopHint
        type: PlasmaCore.Dialog.AppletPopup   // the kind that may take the keyboard
        location: Plasmoid.location
        hideOnWindowDeactivate: true
        backgroundHints: PlasmaCore.Dialog.NoBackground
        function open() { clock.now = new Date(); content.reset(); visible = true; requestActivate() }
        function close() { visible = false }
        onVisibleChanged: if (!visible) { justClosed = true; closedTimer.restart() }
        mainItem: CalendarContent {
            id: content
            now: clock.now
            time: clock.time
            onDone: calendar.close()
        }
    }
    Timer { id: closedTimer; interval: 200; onTriggered: calendar.justClosed = false }
}
