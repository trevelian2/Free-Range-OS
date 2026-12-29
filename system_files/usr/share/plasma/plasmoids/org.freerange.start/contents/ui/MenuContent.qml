pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Dialogs
import QtQuick.Effects
import org.kde.coreaddons as KCoreAddons
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.plasmoid

Item {
    id: root

    required property var app
    signal done

    // Room around the panel for its shadow and for the picture to stick out
    readonly property int edge: 26
    readonly property bool side: !Plasmoid.configuration.pinsOnTop
    readonly property color ink: "#ffffff"
    readonly property color soft: "#b9c9c6"
    readonly property color gold: "#e9b04a"
    readonly property string face: "Inter"

    property var groups: []
    property int editing: -1            // group being renamed
    property string dragId: ""
    property var popup: null            // { x, y, items }

    width: (side ? 640 : 460) + 2 * edge
    height: 660 + edge + 6

    function load() {
        try {
            groups = JSON.parse(Plasmoid.configuration.groups)
        } catch (e) {
            groups = []
        }
    }
    function save(next) {
        groups = next.filter(g => g.apps.length > 0)
        Plasmoid.configuration.groups = JSON.stringify(groups)
    }
    function pinned(id) { return groups.some(g => g.apps.includes(id)) }
    function without(id) { return groups.map(g => ({ name: g.name, apps: g.apps.filter(a => a !== id) })) }
    function togglePin(id) {
        if (pinned(id)) {
            save(without(id))
        } else {
            const next = without(id)
            next.length ? next[0].apps.push(id) : next.push({ name: "Pinned", apps: [id] })
            save(next)
        }
    }
    function newGroup(id) {
        const next = without(id)
        next.push({ name: "New group", apps: [id] })
        save(next)
    }
    // Put an app into group g, beside `target` when one is given
    function place(id, g, target) {
        if (!id || id === target) {
            return
        }
        const before = groups[g].apps
        const forward = target && before.includes(id) && before.indexOf(id) < before.indexOf(target)
        const next = without(id)
        const list = next[g].apps
        list.splice(target ? list.indexOf(target) + (forward ? 1 : 0) : list.length, 0, id)
        save(next)
    }
    function launch(id) {
        const a = app.byId[id]
        if (a) {
            root.done()
            app.allApps.trigger(a.row, "", null)
        }
    }
    function reset() {
        search.text = ""
        popup = null
        editing = -1
        list.positionViewAtBeginning()
    }
    function focusSearch() { search.forceActiveFocus() }
    function menuAt(item, mouse, items) {
        const p = item.mapToItem(root, mouse.x, mouse.y)
        popup = { x: Math.min(p.x, root.width - 214), y: Math.min(p.y, root.height - items.length * 32 - 24), items: items }
    }
    function appMenu(item, mouse, id) {
        const items = [{ text: pinned(id) ? "Unpin" : "Pin", run: () => togglePin(id) }]
        if (pinned(id)) {
            items.push({ text: "Move to a new group", run: () => newGroup(id) })
        }
        menuAt(item, mouse, items)
    }

    Component.onCompleted: load()
    Keys.onEscapePressed: popup ? popup = null : search.text ? search.text = "" : root.done()

    KCoreAddons.KUser { id: user }

    // ------------------------------------------------------------- the panel
    RectangularShadow {
        anchors.fill: panel
        radius: panel.radius
        blur: 24
        offset.y: 6
        color: Qt.rgba(0, 0, 0, 0.5)
    }
    Rectangle {
        id: panel
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: root.edge; rightMargin: root.edge; bottomMargin: 6 }
        height: 660
        radius: 10
        color: Qt.rgba(20 / 255, 36 / 255, 41 / 255, 0.985)
        border.color: Qt.rgba(1, 1, 1, 0.12)

        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: root.popup = null }

        Rectangle {
            id: searchBox
            x: 16
            y: 16
            width: 264
            height: 36
            radius: 6
            color: Qt.rgba(1, 1, 1, 0.06)
            border.color: search.activeFocus ? Qt.rgba(1, 1, 1, 0.34) : Qt.rgba(1, 1, 1, 0.18)
            Glyph {
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                width: 16
                height: 16
                path: "M10.500 4.500a6 6 0 1 0 0 12a6 6 0 1 0 0-12M15 15L20 20"
            }
            TextInput {
                id: search
                anchors { left: parent.left; right: parent.right; leftMargin: 38; rightMargin: 10; verticalCenter: parent.verticalCenter }
                clip: true
                color: root.ink
                selectionColor: "#2f9d8b"
                font { family: root.face; pixelSize: 14 }
                onTextChanged: root.app.runnerModel.query = text
                Keys.onReturnPressed: list.runFirst()
                Keys.onEnterPressed: list.runFirst()
                Keys.onDownPressed: { list.currentIndex = 0; list.forceActiveFocus() }
                Text { anchors.fill: parent; visible: !search.text; text: "Where to?"; color: "#c3cfcd"; font: search.font }
            }
        }
        Text {
            anchors { right: parent.right; rightMargin: 78; verticalCenter: searchBox.verticalCenter; left: searchBox.right; leftMargin: 16 }
            horizontalAlignment: Text.AlignRight
            elide: Text.ElideRight
            text: (user.fullName || user.loginName).split(" ")[0]
            color: root.ink
            font { family: root.face; pixelSize: 14; weight: Font.DemiBold }
        }

        // --------------------------------------------------- every app, A to Z
        ListView {
            id: list
            readonly property bool searching: search.text.trim() !== ""
            readonly property var results: root.app.runnerModel.count > 0 ? root.app.runnerModel.modelForRow(0) : null

            x: 8
            y: root.side || searching ? 64 : pins.y + pins.height + 1
            width: root.side ? 280 : parent.width - 16
            height: footer.y - y
            clip: true
            model: searching ? results : root.app.allApps
            boundsBehavior: Flickable.StopAtBounds
            reuseItems: false
            currentIndex: -1
            section.property: searching ? "" : "group"
            section.criteria: ViewSection.FirstCharacter
            section.delegate: Text {
                required property string section
                height: 28
                leftPadding: 12
                verticalAlignment: Text.AlignVCenter
                text: section.toUpperCase()
                color: root.soft
                font { family: root.face; pixelSize: 12; weight: Font.DemiBold }
            }
            function runFirst() {
                if (searching && count > 0) {
                    root.done()
                    model.trigger(Math.max(0, currentIndex), "", null)
                }
            }
            Keys.onReturnPressed: { if (currentIndex >= 0) { root.done(); model.trigger(currentIndex, "", null) } }
            Keys.onPressed: event => { if (event.text && event.key !== Qt.Key_Return && event.key !== Qt.Key_Escape) { search.forceActiveFocus(); search.text += event.text; event.accepted = true } }

            delegate: Item {
                id: row
                required property int index
                required property var model
                readonly property string appId: String(model.favoriteId ?? "").replace("applications:", "")
                width: list.width - 12
                height: 40
                HoverBox { anchors.fill: parent; on: rowMouse.containsMouse; lit: list.activeFocus && list.currentIndex === row.index }
                Kirigami.Icon {
                    x: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 26
                    height: 26
                    source: row.model.decoration
                }
                Text {
                    anchors { left: parent.left; leftMargin: 50; right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: row.model.display ?? ""
                    color: root.ink
                    font { family: root.face; pixelSize: 13 }
                }
                DragArea {
                    id: rowMouse
                    appId: root.app.byId[row.appId] ? row.appId : ""
                    icon: row.model.decoration
                    onTapped: { root.done(); list.model.trigger(row.index, "", null) }
                    onMenu: mouse => { if (appId) root.appMenu(rowMouse, mouse, appId) }
                }
            }
            Text {
                visible: list.searching && list.count === 0
                x: 12
                y: 12
                text: "Nothing matches."
                color: root.soft
                font { family: root.face; pixelSize: 13 }
            }
            ScrollHint { flickable: list }
        }
        Rectangle { visible: root.side; x: 288; y: 64; width: 1; height: footer.y - 64; color: Qt.rgba(1, 1, 1, 0.08) }

        // -------------------------------------------------------- pinned apps
        Flickable {
            id: pins
            x: root.side ? 289 : 0
            y: 64
            visible: root.side || !list.searching
            width: panel.width - x
            height: root.side ? footer.y - y : 260
            contentHeight: pinColumn.height + 16
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: root.dragId === ""

            // Empty space: drop here for a new group, right-click to move the pins
            DropArea {
                id: spare
                width: pins.width
                height: Math.max(pins.height, pins.contentHeight)
                onDropped: root.newGroup(root.dragId)
            }
            MouseArea {
                width: pins.width
                height: Math.max(pins.height, pins.contentHeight)
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onPressed: root.popup = null
                onClicked: mouse => {
                    root.editing = -1
                    if (mouse.button === Qt.RightButton) {
                        root.menuAt(this, mouse, [{ text: root.side ? "Move pins to the top" : "Move pins to the side", run: () => Plasmoid.configuration.pinsOnTop = root.side }])
                    }
                }
            }
            Column {
                id: pinColumn
                x: 12
                width: pins.width - 24
                spacing: 14
                Repeater {
                    model: root.groups
                    Column {
                        id: group
                        required property int index
                        required property var modelData
                        width: pinColumn.width
                        Item {
                            width: parent.width
                            height: 32
                            Rectangle {
                                anchors { fill: parent; topMargin: 3; bottomMargin: 3 }
                                visible: root.editing === group.index
                                radius: 4
                                color: Qt.rgba(0, 0, 0, 0.25)
                                border.color: root.gold
                            }
                            TextInput {
                                id: title
                                anchors { left: parent.left; right: parent.right; margins: 8; verticalCenter: parent.verticalCenter }
                                text: group.modelData.name
                                maximumLength: 40
                                readOnly: root.editing !== group.index
                                selectByMouse: !readOnly
                                color: root.ink
                                selectionColor: "#2f9d8b"
                                font { family: root.face; pixelSize: 13; weight: Font.DemiBold }
                                function finish() {
                                    if (root.editing === group.index) {
                                        root.editing = -1
                                        const next = root.without("")
                                        next[group.index].name = text.trim() || "New group"
                                        root.save(next)
                                        root.focusSearch()
                                    }
                                }
                                onAccepted: finish()
                                onActiveFocusChanged: if (!activeFocus) finish()
                                Keys.onEscapePressed: { root.editing = -1; text = group.modelData.name }
                            }
                            MouseArea {
                                anchors.fill: parent
                                enabled: root.editing !== group.index
                                onDoubleClicked: { root.editing = group.index; title.forceActiveFocus(); title.selectAll() }
                            }
                        }
                        Item {
                            width: parent.width
                            height: tiles.height
                            DropArea { anchors.fill: parent; onDropped: root.place(root.dragId, group.index, "") }
                            Grid {
                                id: tiles
                                columns: root.side ? 3 : 5
                                spacing: 4
                                readonly property real cell: Math.floor((group.width - (columns - 1) * spacing) / columns)
                                Repeater {
                                    model: group.modelData.apps.filter(a => root.app.byId[a])
                                    Item {
                                        id: tile
                                        required property string modelData
                                        readonly property var info: root.app.byId[modelData] ?? ({})
                                        width: tiles.cell
                                        height: 88
                                        opacity: root.dragId === modelData ? 0.4 : 1
                                        HoverBox { anchors.fill: parent; on: tileMouse.containsMouse }
                                        Rectangle { anchors.fill: parent; radius: 6; color: "transparent"; border { width: 2; color: root.gold } visible: tileDrop.containsDrag && root.dragId !== tile.modelData }
                                        Kirigami.Icon { anchors.horizontalCenter: parent.horizontalCenter; y: 13; width: 40; height: 40; source: tile.info.icon ?? "" }
                                        Text {
                                            y: 60
                                            width: parent.width - 8
                                            x: 4
                                            horizontalAlignment: Text.AlignHCenter
                                            elide: Text.ElideRight
                                            textFormat: Text.PlainText
                                            text: tile.info.name ?? ""
                                            color: root.ink
                                            font { family: root.face; pixelSize: 12 }
                                        }
                                        DropArea { id: tileDrop; anchors.fill: parent; onDropped: root.place(root.dragId, group.index, tile.modelData) }
                                        DragArea {
                                            id: tileMouse
                                            appId: tile.modelData
                                            icon: tile.info.icon ?? ""
                                            onTapped: root.launch(tile.modelData)
                                            onMenu: mouse => root.appMenu(tileMouse, mouse, tile.modelData)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                Column {
                    visible: root.dragId !== "" && spare.containsDrag
                    width: parent.width
                    spacing: 7
                    Rectangle { width: parent.width; height: 2; color: root.gold }
                    Text { leftPadding: 8; text: "New group"; color: "#dbe6e3"; font { family: root.face; pixelSize: 12 } }
                }
                Text {
                    visible: root.groups.length === 0
                    leftPadding: 8
                    text: "Right-click an app to pin it here."
                    color: root.soft
                    font { family: root.face; pixelSize: 13 }
                }
            }
        }
        Rectangle { visible: !root.side && !list.searching; y: pins.y + pins.height; width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.08) }

        Item {
            id: footer
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: 48
            Rectangle { anchors { fill: parent; margins: 1 } color: Qt.rgba(0, 0, 0, 0.18); bottomLeftRadius: 9; bottomRightRadius: 9 }
            Rectangle { width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.08) }
            Item {
                anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                width: 40
                height: 40
                HoverBox { anchors.fill: parent; on: power.containsMouse }
                Glyph { anchors.centerIn: parent; path: "M12 3.500V12M7 6.500a8 8 0 1 0 10 0" }
                MouseArea {
                    id: power
                    anchors.fill: parent
                    hoverEnabled: true
                    Accessible.name: "Power"
                    Accessible.role: Accessible.Button
                    onClicked: {
                        const items = [
                            { text: "Lock", run: () => root.app.system("lock-screen") },
                            { text: "Sign out", run: () => root.app.system("logout") },
                            { text: "Sleep", run: () => root.app.system("suspend") },
                            { text: "Shut down", run: () => root.app.system("shutdown") },
                            { text: "Restart", run: () => root.app.system("reboot") }
                        ]
                        const p = parent.mapToItem(root, 0, 0)
                        root.popup = { x: p.x - 140, y: p.y - items.length * 32 - 14, items: items }
                    }
                }
            }
        }
    }

    // ------------------------------------------------------ profile picture
    Rectangle {
        id: picture
        anchors { right: panel.right; rightMargin: -18; top: panel.top; topMargin: -20 }
        width: 80
        height: 80
        radius: 40
        color: "#14242a"
        border { width: 1.5; color: Qt.rgba(1, 1, 1, 0.30) }
        Rectangle {
            id: pictureFill
            anchors { fill: parent; margins: 4 }
            radius: 36
            gradient: Gradient {
                GradientStop { position: 0; color: "#e9b04a" }
                GradientStop { position: 0.62; color: "#2f9d8b" }
                GradientStop { position: 1; color: "#124c44" }
            }
            Glyph { anchors.centerIn: parent; width: 40; height: 40; stroke: 1.3; visible: photo.status !== Image.Ready; path: "M12 4a4 4 0 1 0 0 8a4 4 0 1 0 0-8M4.500 20.500a7.500 7.500 0 0 1 15 0" }
            Image {
                id: photo
                anchors.fill: parent
                source: user.faceIconUrl
                fillMode: Image.PreserveAspectCrop
                cache: false
                asynchronous: true
                sourceSize: Qt.size(160, 160)
                layer.enabled: true
                layer.effect: MultiEffect { maskEnabled: true; maskSource: pictureMask }
            }
            Item { id: pictureMask; anchors.fill: parent; visible: false; layer.enabled: true; Rectangle { anchors.fill: parent; radius: 36 } }
            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 72
                radius: 36
                color: Qt.rgba(8 / 255, 20 / 255, 24 / 255, 0.6)
                opacity: pictureMouse.containsMouse ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 120 } }
                Glyph { anchors.centerIn: parent; width: 24; height: 24; path: "M4 8H8L9.500 5.500H14.500L16 8H20V19H4ZM12 10.500a3 3 0 1 0 0 6a3 3 0 1 0 0-6" }
            }
        }
        MouseArea {
            id: pictureMouse
            anchors.fill: parent
            hoverEnabled: true
            Accessible.name: "Choose your picture"
            Accessible.role: Accessible.Button
            onClicked: { chooser.open(); root.done() }
        }
    }
    FileDialog {
        id: chooser
        title: "Choose your picture"
        nameFilters: ["Pictures (*.png *.jpg *.jpeg *.webp *.bmp)"]
        onAccepted: shell.run("/usr/libexec/freerange-set-picture " + shell.quote(String(selectedFile)))
    }
    P5Support.DataSource {
        id: shell
        engine: "executable"
        function quote(s) { return "'" + s.replace(/'/g, "'\\''") + "'" }
        function run(cmd) { connectSource(cmd) }
        onNewData: source => disconnectSource(source)
    }

    // --------------------------------------------------------- what's being dragged
    Kirigami.Icon {
        id: ghost
        visible: root.dragId !== ""
        width: 40
        height: 40
        z: 10
        Drag.active: root.dragId !== ""
        Drag.hotSpot: Qt.point(20, 20)
    }
    component DragArea: MouseArea {
        id: area
        property string appId
        property var icon
        property point from
        property bool moved: false
        signal tapped
        signal menu(var mouse)
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        preventStealing: moved
        onPressed: mouse => { root.popup = null; from = Qt.point(mouse.x, mouse.y); moved = false }
        onPositionChanged: mouse => {
            if (!(mouse.buttons & Qt.LeftButton) || !appId) {
                return
            }
            if (!moved && Math.abs(mouse.x - from.x) + Math.abs(mouse.y - from.y) > 10) {
                moved = true
                ghost.source = icon
                root.dragId = appId
            }
            if (moved) {
                const p = mapToItem(root, mouse.x, mouse.y)
                ghost.x = p.x - 20
                ghost.y = p.y - 20
            }
        }
        onReleased: { if (moved) { ghost.Drag.drop(); root.dragId = "" } }
        onCanceled: { root.dragId = ""; moved = false }
        onClicked: mouse => { if (moved) return; mouse.button === Qt.RightButton ? menu(mouse) : tapped() }
    }

    component ScrollHint: Rectangle {
        required property Flickable flickable
        parent: flickable
        anchors.right: parent.right
        anchors.rightMargin: 2
        width: 4
        radius: 2
        visible: flickable.visibleArea.heightRatio < 1
        color: Qt.rgba(1, 1, 1, 0.28)
        y: flickable.visibleArea.yPosition * flickable.height
        height: Math.max(24, flickable.visibleArea.heightRatio * flickable.height)
    }

    // ------------------------------------------------------------ right-click menu
    Rectangle {
        visible: root.popup !== null
        x: root.popup?.x ?? 0
        y: root.popup?.y ?? 0
        z: 20
        width: 190
        height: popupColumn.height + 8
        radius: 8
        color: "#22383e"
        border.color: Qt.rgba(1, 1, 1, 0.16)
        Column {
            id: popupColumn
            x: 4
            y: 4
            width: parent.width - 8
            Repeater {
                model: root.popup?.items ?? []
                Item {
                    id: entry
                    required property var modelData
                    width: popupColumn.width
                    height: 32
                    HoverBox { anchors.fill: parent; on: entryMouse.containsMouse }
                    Text { x: 12; anchors.verticalCenter: parent.verticalCenter; text: entry.modelData.text; color: root.ink; font { family: root.face; pixelSize: 13 } }
                    MouseArea { id: entryMouse; anchors.fill: parent; hoverEnabled: true; onClicked: { const go = entry.modelData.run; root.popup = null; go() } }
                }
            }
        }
    }
}
