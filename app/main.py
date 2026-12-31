#!/usr/bin/env python3
"""Entry point of the standalone app: the plugin's Luau UI (panel.luau) in a QtWebEngine view.

    main.py [calculator|scientific|convert|dates]   open the window (in that mode); a running one is raised instead
    main.py --selftest [picture.png]                render offscreen, check the page, save a picture and exit
"""

import argparse
import os
import sys
import tempfile
import time
import traceback

APP_DIR = os.path.dirname(os.path.abspath(__file__))
if APP_DIR not in sys.path:
    sys.path.insert(0, APP_DIR)

import app_window  # noqa: E402  (QtWebEngine must load before QApplication exists)
import instance  # noqa: E402

from PySide6.QtCore import QCoreApplication, QEvent, QEventLoop, QTimer  # noqa: E402
from PySide6.QtGui import QIcon  # noqa: E402
from PySide6.QtWidgets import QApplication  # noqa: E402

MODES = ("calculator", "scientific", "convert", "dates")
ICON = "noctalia-calc.png"


def create_app():
    app = QApplication(sys.argv[:1])
    app.setApplicationName(app_window.TITLE)
    app.setApplicationDisplayName(app_window.TITLE)
    app.setDesktopFileName("noctalia-calc")  # the Wayland app id
    for folder in (APP_DIR, os.path.join(APP_DIR, "..", "appimage", "recipe")):  # in the AppImage, in a checkout
        icon = QIcon(os.path.join(folder, ICON))
        if not icon.isNull():
            app.setWindowIcon(icon)
            break
    return app


# -- driving a window without a user: --selftest, tests/ and tools/screenshots.py ----------------------------------

def javascript(win, script, timeout=5.0):
    result, loop = [], QEventLoop()
    win.view.page().runJavaScript(script, 0, lambda value: (result.append(value), loop.quit()))
    QTimer.singleShot(int(timeout * 1000), loop.quit)
    loop.exec()
    if not result:
        raise RuntimeError(f"no JavaScript result for {script[:60]}")
    return result[0]


def pause(ms=50):
    loop = QEventLoop()
    QTimer.singleShot(ms, loop.quit)
    loop.exec()


def page_text(win):
    return javascript(win, "document.getElementById('root') ? document.getElementById('root').innerText : ''") or ""


def wait_for_text(win, *texts, timeout=30.0):
    deadline = time.monotonic() + timeout
    while True:
        shown = page_text(win)
        if all(text in shown for text in texts):
            return shown
        if time.monotonic() > deadline:
            raise RuntimeError(f"page never showed {texts}; it shows: {shown[:500]!r}")
        pause()


def painted(win, timeout=15.0):
    """The window's picture, once painting has caught up with the page: the same twice, and not blank."""
    deadline = time.monotonic() + timeout
    last = None
    while True:
        javascript(win, "window.frames_done = 0; requestAnimationFrame(() => requestAnimationFrame(() => { frames_done = 1 })); 1")
        while not javascript(win, "window.frames_done") and time.monotonic() < deadline:
            pause(20)
        pause(120)
        image = win.view.grab().toImage()
        colors = {image.pixel(x, y) for x in range(0, image.width(), 17) for y in range(0, image.height(), 13)}
        if len(colors) > 3 and image == last:
            return image
        last = image
        if time.monotonic() > deadline:
            raise RuntimeError(f"the page looks blank or never settles ({len(colors)} sampled colors)")


def close_window(app, win):
    win.close()
    win.deleteLater()
    # Delete the page before Python tears down QApplication, or QtWebEngine crashes at exit.
    QCoreApplication.sendPostedEvents(None, QEvent.Type.DeferredDelete)
    app.processEvents()


def selftest(picture):
    os.environ["QT_QPA_PLATFORM"] = "offscreen"
    os.environ.pop("DISPLAY", None)  # QtWebEngine looks for GLX when it is set
    with tempfile.TemporaryDirectory(prefix="noctalia-calc-") as data:
        os.environ["XDG_DATA_HOME"] = data  # the user's history stays untouched
        app = create_app()
        win = app_window.AppWindow("calculator")
        win.show()
        try:
            wait_for_text(win, "Calculate", "Convert", "Dates")
            for key in ("pad2:1", "pad2:4", "pad3:3", "pad5:4"):  # 7 × 6 =
                javascript(win, f"document.querySelector('[data-key=\"{key}\"]').click()")
            wait_for_text(win, "42")
            errors = win.view.page().console_errors + win.host.errors
            if errors:
                raise RuntimeError(f"errors: {errors}")
            if not painted(win).save(picture):
                raise RuntimeError(f"cannot write {picture}")
            print(f"selftest passed (7 × 6 = 42), picture: {picture}")
            return 0
        except Exception as error:
            traceback.print_exc()
            print(f"selftest FAILED: {error}", file=sys.stderr)
            return 1
        finally:
            close_window(app, win)


def run(mode):
    app = create_app()
    # A launcher's activation token lets the running window take the focus on Wayland.
    server = instance.claim({"mode": mode, "token": os.environ.get("XDG_ACTIVATION_TOKEN", "")})
    if server is None:
        return 0  # the running window was raised instead
    win = app_window.AppWindow(mode)
    app_window.quit_on_signals(app, win)

    def activated(message):
        wanted = message.get("mode")
        win.open_mode(wanted if wanted in MODES else "")
        if isinstance(message.get("token"), str) and message["token"]:
            os.environ["XDG_ACTIVATION_TOKEN"] = message["token"]
        win.raise_()
        win.activateWindow()
    server.activated.connect(activated)
    win.show()
    status = app.exec()
    server.server.close()
    close_window(app, win)
    return status


def main():
    parser = argparse.ArgumentParser(prog="noctalia-calc", description="Calculator, unit converter and date calculator.")
    parser.add_argument("mode", nargs="?", choices=MODES, default=None, help="what to open")
    parser.add_argument("--selftest", nargs="?", metavar="PICTURE", default=None,
                        const=os.path.join(tempfile.gettempdir(), "noctalia-calc-selftest.png"),
                        help="render offscreen, save a picture and exit")
    args = parser.parse_args()
    return selftest(args.selftest) if args.selftest else run(args.mode or "")


if __name__ == "__main__":
    sys.exit(main())
