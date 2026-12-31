# Adapted from Umbriel-Settings (MIT).
"""Standalone window: the plugin's Luau UI (panel.luau) rendered as HTML in a QWebEngineView."""

import os
import signal
import socket
import sys

from PySide6.QtCore import QSocketNotifier, QUrl
from PySide6.QtWebChannel import QWebChannel
from PySide6.QtWebEngineCore import QWebEnginePage, QWebEngineSettings
from PySide6.QtWebEngineWidgets import QWebEngineView
from PySide6.QtWidgets import QApplication, QMainWindow

HOST_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "host")
if HOST_DIR not in sys.path:
    sys.path.insert(0, HOST_DIR)

from api import NoctaliaApi  # noqa: E402
from bridge import Bridge  # noqa: E402
from paths import app_data_dir, shared_ui_dir  # noqa: E402
from runtime import LuaHost  # noqa: E402
from theme import Theme  # noqa: E402

WEB_DIR = os.path.join(HOST_DIR, "web")
TITLE = "Noctalia Calc"
WIDTH = 400
START_HEIGHT = 526
MAX_HEIGHT = 780  # taller pages scroll, like the panel in Noctalia


class Page(QWebEnginePage):
    """Keeps JavaScript errors for the tests. The page may only ever show index.html: links, scripts, drops and new
    windows can't navigate it away."""

    HOME = QUrl.fromLocalFile(os.path.join(WEB_DIR, "index.html"))

    def __init__(self, parent=None):
        super().__init__(parent)
        self.console_errors = []

    def acceptNavigationRequest(self, url, nav_type, is_main_frame):
        return url.isLocalFile() and url.path() == self.HOME.path()

    def createWindow(self, window_type):
        return None

    def javaScriptConsoleMessage(self, level, message, line, source):
        if level == QWebEnginePage.JavaScriptConsoleMessageLevel.ErrorMessageLevel:
            text = f"{os.path.basename(source)}:{line}: {message}"
            self.console_errors.append(text)
            print(f"{TITLE} page error: {text}", file=sys.stderr)


def quit_on_signals(app, window):
    """Ctrl+C and SIGTERM (logout, kill) close the window like the close button.

    Python only runs signal handlers between bytecodes and Qt's event loop is native code, so a wakeup
    socket hands the event loop something to do when a signal arrives.
    """
    reader, writer = socket.socketpair()
    writer.setblocking(False)
    signal.set_wakeup_fd(writer.fileno())
    notifier = QSocketNotifier(reader.fileno(), QSocketNotifier.Type.Read, app)
    notifier.activated.connect(lambda *_: reader.recv(64))
    app._signal_wakeup = (reader, writer, notifier)

    def close(*_):
        window.close()
        app.quit()
    for number in (signal.SIGINT, signal.SIGTERM):
        signal.signal(number, close)


class AppWindow(QMainWindow):
    def __init__(self, mode=""):
        super().__init__()
        self.setWindowTitle(TITLE)
        self.resize(WIDTH, START_HEIGHT)
        self.setMinimumSize(320, 320)
        self.mode = mode
        self.opened = False
        self.own_heights = {START_HEIGHT}  # the heights this window gave itself
        self.follows_page = True

        self.view = QWebEngineView(self)
        self.view.setPage(Page(self.view))
        # a crashed or killed web renderer would leave the window blank: load the page again (on ready, the
        # bridge sends the theme, glyphs and the last tree)
        self.view.page().renderProcessTerminated.connect(lambda status, code: self.view.reload())
        settings = self.view.settings()
        settings.setAttribute(QWebEngineSettings.WebAttribute.LocalContentCanAccessFileUrls, True)
        settings.setAttribute(QWebEngineSettings.WebAttribute.LocalContentCanAccessRemoteUrls, False)
        self.setCentralWidget(self.view)

        with open(os.path.join(WEB_DIR, "fonts", "tabler-map.json"), encoding="utf-8") as handle:
            glyphs = handle.read()
        self.bridge = Bridge(glyphs, self.on_ready, self.on_invoke, self.on_key, self.fit_height, self)
        self.channel = QWebChannel(self)
        self.channel.registerObject("host", self.bridge)
        self.view.page().setWebChannel(self.channel)

        self.theme = Theme(QApplication.palette, self)
        self.theme.changed.connect(self.show_theme)

        self.host = LuaHost(shared_ui_dir(), on_render=self.bridge.send_tree)
        self.api = NoctaliaApi(self.host, app_data_dir(), copy=lambda text: QApplication.clipboard().setText(text))
        self.host.start("panel.luau", {"isApp": True}, self.api.globals())
        self.view.load(Page.HOME)

    def show_theme(self, css):
        self.view.page().setBackgroundColor(self.theme.color("surface"))  # no white flash while it loads or resizes
        self.bridge.themeCss.emit(css)

    def open_mode(self, mode):
        """What a second launch asks for: calculator, scientific, convert or dates; "" leaves it as it is."""
        if mode and self.opened:
            self.host.call("onIpc", "mode", mode)

    def fit_height(self, height):
        """The window follows the height of the page like the panel in Noctalia."""
        height = max(self.minimumHeight(), min(height, MAX_HEIGHT, self.screen().availableGeometry().height() - 40))
        if self.follows_page and height != self.height():
            self.own_heights.add(height)
            self.resize(self.width(), height)

    def resizeEvent(self, event):
        super().resizeEvent(event)
        # Any other height comes from the user or the window manager (a tile, maximized): theirs to decide from now on.
        if event.size().height() not in self.own_heights:
            self.follows_page = False

    # ------------------------------------------------------------------ bridge callbacks
    def on_ready(self):
        self.show_theme(self.theme.css)
        if not self.opened:
            self.opened = True
            self.host.call("onOpen", self.mode)

    def on_invoke(self, callback, args):
        self.host.invoke(callback, *args)

    def on_key(self, chord):
        if chord == "ctrl+q":
            self.close()
        else:
            self.host.call("onKey", chord, True)

    def closeEvent(self, event):
        self.host.call("onClose")
        event.accept()
