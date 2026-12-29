import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.private.kicker as Kicker

PlasmoidItem {
    id: start

    // The button is the whole widget. The popup is our own window below, so Plasma
    // must not add one of its own: it would open too and take the keyboard.
    preferredRepresentation: fullRepresentation
    toolTipMainText: menu.visible ? "" : "Start"
    toolTipSubText: ""

    property var allApps: null          // every app, A to Z
    property var byId: ({})             // app id -> { name, icon, row }

    readonly property int nameRole: 0
    readonly property int iconRole: 1
    readonly property int idRole: 256 + 3

    readonly property Kicker.RootModel rootModel: Kicker.RootModel {
        autoPopulate: false
        appletInterface: start
        appNameFormat: 0
        flat: true
        sorted: true
        showSeparators: false
        showTopLevelItems: true
        showAllApps: true
        showAllAppsCategorized: false
        showRecentApps: false
        showRecentDocs: false
        showPowerSession: false
        onRefreshed: Qt.callLater(start.readApps)
    }
    readonly property Kicker.RunnerModel runnerModel: Kicker.RunnerModel {
        appletInterface: start
        mergeResults: true
        // Apps, files and sums. Not every keyboard shortcut in the system.
        runners: ["krunner_services", "baloosearch", "calculator", "unitconverter"]
        favoritesModel: start.rootModel.favoritesModel
    }
    readonly property Kicker.SystemModel systemModel: Kicker.SystemModel {}

    function readApps() {
        let found = null
        for (let i = 0; i < rootModel.count; ++i) {
            const m = rootModel.modelForRow(i)
            if (m && m.description === "KICKER_ALL_MODEL") {
                found = m
                break
            }
        }
        const map = {}
        if (found) {
            for (let r = 0; r < found.count; ++r) {
                const at = found.index(r, 0)
                const id = String(found.data(at, idRole) ?? "").replace("applications:", "")
                if (id) {
                    map[id] = { name: found.data(at, nameRole), icon: found.data(at, iconRole), row: r }
                }
            }
        }
        allApps = found
        byId = map
    }

    function system(action) {
        for (let r = 0; r < systemModel.count; ++r) {
            if (systemModel.data(systemModel.index(r, 0), idRole) === action) {
                menu.close()
                systemModel.trigger(r, "", null)
                return
            }
        }
    }

    function toggle() {
        menu.visible ? menu.close() : menu.open()
    }

    Component.onCompleted: {
        rootModel.refresh()
        readApps()
    }

    Connections {
        target: Plasmoid
        function onActivated() { start.toggle() }
    }

    fullRepresentation: MouseArea {
        id: button
        Layout.minimumWidth: 80
        Layout.maximumWidth: 80
        implicitWidth: Layout.minimumWidth
        implicitHeight: 44
        hoverEnabled: true
        Accessible.name: "Start"
        Accessible.role: Accessible.Button

        // Clicking away closes the menu before this click lands, so remember it was open
        property bool wasOpen: false
        onPressed: wasOpen = menu.visible || menu.justClosed
        onClicked: wasOpen ? menu.close() : menu.open()
        Component.onCompleted: menu.visualParent = button

        Rectangle {
            anchors.fill: parent
            anchors.topMargin: 2
            anchors.bottomMargin: 2
            radius: 6
            color: Qt.rgba(1, 1, 1, menu.visible ? 0.18 : button.containsMouse ? 0.13 : 0.06)
            Behavior on color { ColorAnimation { duration: 90 } }
        }
        Mark {
            anchors.centerIn: parent
            width: Math.min(54, (parent.height - 12) * 2)
            height: width / 2
        }
    }

    PlasmaCore.Dialog {
        id: menu
        property bool justClosed: false
        flags: Qt.WindowStaysOnTopHint
        type: PlasmaCore.Dialog.AppletPopup   // the kind that may take the keyboard
        location: Plasmoid.location
        hideOnWindowDeactivate: true
        backgroundHints: PlasmaCore.Dialog.NoBackground

        function open() {
            content.reset()
            visible = true
            requestActivate()
            content.focusSearch()
        }
        function close() { visible = false }
        onVisibleChanged: {
            if (!visible) {
                justClosed = true
                justClosedTimer.restart()
            }
        }

        mainItem: MenuContent {
            id: content
            app: start
            onDone: menu.close()
        }
    }
    Timer { id: justClosedTimer; interval: 200; onTriggered: menu.justClosed = false }
}
