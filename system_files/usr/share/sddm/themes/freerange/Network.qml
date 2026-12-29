import QtQuick
import org.kde.plasma.networkmanagement as PlasmaNM

Item {
    readonly property bool online: status.connectivity === undefined || status.activeConnections !== ""
    readonly property string words: status.networkStatus || status.activeConnections || "Not connected"
    PlasmaNM.NetworkStatus { id: status }
}
