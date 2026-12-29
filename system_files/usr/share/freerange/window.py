"""One window for our own apps: a local page in front, Python doing the work behind it."""
import json
import os
import sys
import threading

from PyQt6.QtCore import QFile, QIODevice, QObject, QUrl, Qt, pyqtSignal, pyqtSlot
from PyQt6.QtGui import QColor, QIcon
from PyQt6.QtNetwork import QLocalServer, QLocalSocket
from PyQt6.QtWebChannel import QWebChannel
from PyQt6.QtWebEngineCore import QWebEnginePage, QWebEngineProfile, QWebEngineScript, QWebEngineSettings
from PyQt6.QtWebEngineWidgets import QWebEngineView
from PyQt6.QtWidgets import QApplication


class Bridge(QObject):
    """The only door between the page and the system.

    The worker behind it has call(name, args), and may have arrive(text) for
    links and settled() for slow work to do once the page is up.
    """
    tell = pyqtSignal(str)
    leave = pyqtSignal()            # close the window

    def __init__(self, make_worker, waiting=""):
        super().__init__()
        self.ready, self.waiting = False, waiting
        self.worker = make_worker(self.send)

    def send(self, event, data):
        self.tell.emit(json.dumps({"event": event, "data": data}))

    @pyqtSlot(str)
    def ask(self, text):
        threading.Thread(target=self._answer, args=(json.loads(text),), daemon=True).start()

    def _answer(self, m):
        reply = {"id": m["id"]}
        try:
            if m["name"] == "ready":
                self.ready = True
                if self.waiting:
                    self.worker.arrive(self.waiting)
                if hasattr(self.worker, "settled"):
                    self.worker.settled()
                reply["result"] = None
            else:
                reply["result"] = self.worker.call(m["name"], m["args"])
                if getattr(self.worker, "finished", False):
                    self.leave.emit()
                    return
        except ValueError as e:
            reply["error"] = str(e)
        except Exception as e:
            print(f"{m.get('name')}: {e!r}", file=sys.stderr)
            reply["error"] = "Something went wrong. Try again in a minute."
        self.tell.emit(json.dumps(reply))

    def arrive(self, text):
        if self.ready:
            self.worker.arrive(text)
        else:
            self.waiting = text


class Page(QWebEnginePage):
    """Shows our own page and nothing else."""
    def __init__(self, home, *args):
        super().__init__(*args)
        self.home = home

    def acceptNavigationRequest(self, url, kind, main_frame):
        return url == self.home

    def createWindow(self, kind):
        return None


def run(name, title, page_file, make_worker, message="", size=(1280, 820), smallest=(760, 520), web_pictures=False, desktop="", full_screen=False):
    # Mesa's "which graphics card" helper crashes on machines without one
    os.environ.setdefault("NODEVICE_SELECT", "1")
    qt = QApplication(sys.argv[:1])
    qt.setApplicationName(name)
    qt.setApplicationDisplayName(title)
    qt.setDesktopFileName(desktop or name)
    qt.setWindowIcon(QIcon.fromTheme(desktop or name))

    # Already open? Pass the message on and let that window come forward.
    other = QLocalSocket()
    other.connectToServer(name)
    if other.waitForConnected(300):
        other.write((message + "\n").encode())
        other.waitForBytesWritten(500)
        return 0

    home = QUrl.fromLocalFile(str(page_file))
    bridge = Bridge(make_worker, message)
    view = QWebEngineView()
    profile = QWebEngineProfile(view)       # remembers nothing between runs
    page = Page(home, profile, view)
    s, on = page.settings(), QWebEngineSettings.WebAttribute
    s.setAttribute(on.LocalContentCanAccessRemoteUrls, web_pictures)
    for off in (on.PluginsEnabled, on.JavascriptCanOpenWindows, on.LocalStorageEnabled):
        s.setAttribute(off, False)

    lib = QFile(":/qtwebchannel/qwebchannel.js")
    lib.open(QIODevice.OpenModeFlag.ReadOnly)
    script = QWebEngineScript()
    script.setInjectionPoint(QWebEngineScript.InjectionPoint.DocumentReady)
    script.setWorldId(QWebEngineScript.ScriptWorldId.MainWorld)
    script.setSourceCode(bytes(lib.readAll()).decode() + """
        new QWebChannel(qt.webChannelTransport, function (c) {
            c.objects.bridge.tell.connect(told);
            begin(c.objects.bridge);
        });""")
    page.scripts().insert(script)
    channel = QWebChannel(page)
    channel.registerObject("bridge", bridge)
    page.setWebChannel(channel)
    bridge.leave.connect(qt.quit)

    dark = qt.styleHints().colorScheme() == Qt.ColorScheme.Dark
    page.setBackgroundColor(QColor("#122227" if dark else "#f6f8f8"))
    view.setPage(page)
    view.setWindowTitle(title)
    view.resize(*size)
    view.setMinimumSize(*smallest)
    page.load(home)
    view.showFullScreen() if full_screen else view.show()

    QLocalServer.removeServer(name)
    server = QLocalServer()
    server.setSocketOptions(QLocalServer.SocketOption.UserAccessOption)

    def visitor():
        sock = server.nextPendingConnection()

        def read():
            text = bytes(sock.readAll()).decode("utf-8", "replace").strip()
            if text:
                bridge.arrive(text)
            view.showNormal() if view.isMinimized() else view.show()
            view.raise_()
            view.activateWindow()
            sock.disconnectFromServer()
        sock.readyRead.connect(read)
    server.newConnection.connect(visitor)
    server.listen(name)
    return qt.exec()
