"""The standalone app, offscreen: the real window runs the plugin's Luau UI and is used through its page."""

import json
import os
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "noctalia-calc-app"))

os.environ["QT_QPA_PLATFORM"] = "offscreen"  # no window on the desktop, and a clipboard of its own
os.environ.pop("DISPLAY", None)  # QtWebEngine looks for GLX when it is set

SANDBOX = tempfile.TemporaryDirectory(prefix="noctalia-calc-test-")
os.environ.update(XDG_DATA_HOME=SANDBOX.name + "/data", XDG_CONFIG_HOME=SANDBOX.name + "/config",
                  XDG_STATE_HOME=SANDBOX.name + "/state", XDG_RUNTIME_DIR=SANDBOX.name,
                  LANG="en_US.UTF-8", LC_NUMERIC="de_DE.UTF-8", LC_TIME="de_DE.UTF-8")
os.environ.pop("LC_ALL", None)

import main  # noqa: E402
import app_window  # noqa: E402
import instance  # noqa: E402
import noctalia_theme  # noqa: E402

PRESS = """((key, code, ctrl) => (document.activeElement || document.body).dispatchEvent(
    new KeyboardEvent('keydown', {key, code, ctrlKey: ctrl, bubbles: true, cancelable: true})))"""


class AppTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.app = main.create_app()

    def setUp(self):
        self.state = Path(SANDBOX.name, "data", "noctalia-calc", "state.json")
        self.state.unlink(missing_ok=True)
        self.win = self.open()

    def open(self, mode="calculator"):
        win = app_window.AppWindow(mode)
        win.show()
        main.wait_for_text(win, "Noctalia Calc")
        self.addCleanup(self.close, win)
        return win

    def close(self, win):
        errors = win.view.page().console_errors + win.host.errors
        main.close_window(self.app, win)
        self.assertEqual(errors, [])

    def js(self, script):
        return main.javascript(self.win, script)

    def click(self, *keys):
        for key in keys:
            self.assertTrue(self.js(f"""(e => {{ if (e) e.click(); return !!e }})(document.querySelector('[data-key="{key}"]'))"""), key)

    def press(self, key, code="", ctrl=False):
        self.js(f"{PRESS}({json.dumps(key)}, {json.dumps(code)}, {json.dumps(ctrl)})")

    def type(self, text):
        """Types into whatever has the keyboard, like a user would."""
        self.js(f"document.execCommand('insertText', false, {json.dumps(text)})")

    def shown(self, key):
        main.pause(60)
        return self.js(f"""(e => e && (e.value ?? e.innerText))(document.querySelector('[data-key="{key}"], [data-key^="{key}:"]'))""")

    def test_the_keypad_calculates(self):
        self.click("pad2:1", "pad1:4", "pad4:2", "pad5:4")  # 7 ÷ 2 =
        self.assertEqual(self.shown("result"), "3,5")
        self.click("pad4:4", "pad4:1")  # + 1 goes on with the result
        self.assertEqual(self.shown("expression"), "3,5 + 1")
        self.assertEqual(self.shown("result"), "4,5")
        self.click("pad1:1")
        self.assertEqual(self.shown("result"), "0")

    def test_the_keyboard_works_without_a_click(self):
        self.type("2*(3+4")
        self.assertEqual(self.shown("result"), "14")
        self.press("Enter")
        self.assertEqual(self.shown("expression"), "")
        self.type("1/0")
        self.press("Enter")
        self.assertIn("zero", self.shown("error"))
        self.press("Escape")
        self.press("ArrowUp")
        self.assertEqual(self.shown("expression"), "2*(3+4")
        self.click("pad5:2")  # a click leaves the keyboard in the field
        self.type("1")
        self.assertEqual(self.shown("expression"), "2*(3+401")

    def test_it_starts_simple_and_expands(self):
        self.assertFalse(self.js("!!document.querySelector('[data-key=scientific]')"))
        before = self.win.height()
        self.press("e", "KeyE", ctrl=True)
        main.wait_for_text(self.win, "Deg", "sin")
        main.pause(100)
        self.assertGreater(self.win.height(), before + 50)
        self.click("sci2:1")
        self.type("30)")
        self.assertEqual(self.shown("result"), "0,5")
        self.click("expand")
        main.pause(100)
        self.assertEqual(self.win.height(), before)

    def test_the_button_for_the_plugin_settings_is_only_in_noctalia(self):
        self.assertTrue(self.js("!!document.querySelector('[data-key=options]')"))
        self.assertFalse(self.js("!!document.querySelector('[data-key=settings]')"))

    def test_it_converts_units(self):
        self.press("2", "Digit2", ctrl=True)
        main.wait_for_text(self.win, "Meters", "Feet")
        self.js("document.activeElement.select()")
        self.type("2,5")
        self.assertEqual(self.shown("converted"), "8,20209973753 ft")

    def test_it_calculates_with_dates(self):
        self.press("3", "Digit3", ctrl=True)
        main.wait_for_text(self.win, "Between dates")
        self.js("""(() => { const from = document.querySelector('[data-key^="date-from"]'); from.focus(); from.select() })()""")
        self.type("1.1.2027")
        self.js("""document.querySelector('[data-key^="date-to"]').focus()""")
        self.type("31.12.2027")
        self.assertEqual(self.shown("date-result"), "364 days")

    def test_copy_puts_a_plain_number_on_the_clipboard(self):
        self.type("1234567*2")
        self.assertEqual(self.shown("result").replace("\u202f", " ").replace("\u2009", " ").replace("\u00a0", " "), "2 469 134")
        self.click("copy")
        main.pause(50)
        self.assertEqual(self.app.clipboard().text(), "2469134")

    def test_the_state_survives_a_restart_and_a_broken_file(self):
        self.type("6*7")
        self.press("Enter")
        main.pause(60)
        self.assertEqual(json.loads(self.state.read_text())["history"], [{"text": "6*7", "value": 42.0}])
        self.assertEqual(self.state.stat().st_mode & 0o777, 0o600)
        self.win = self.open()
        self.click("history")
        main.wait_for_text(self.win, "6*7", "42")
        for broken in ("", "{", "[]", '{"history": [1, {"text": 3}], "mode": 5, "chosen": {"length": 1}, "memory": "x"}', "[" * 5000):
            self.state.write_text(broken)
            self.win = self.open()
            self.type("1+1")
            self.assertEqual(self.shown("result"), "2")

    def test_it_opens_in_the_asked_mode(self):
        self.win = self.open("dates")
        main.wait_for_text(self.win, "Between dates")
        self.win.open_mode("scientific")
        main.wait_for_text(self.win, "Deg")

    def test_the_page_is_painted_and_large_windows_are_used(self):
        self.win.resize(1000, 900)
        image = main.painted(self.win)
        self.assertEqual(image.width(), 1000)
        box = json.loads(self.js("JSON.stringify(document.querySelector('[data-key=pad]').getBoundingClientRect())"))
        self.assertLessEqual(box["width"], 520)
        self.assertGreater(box["height"], 400)
        self.assertLessEqual(box["bottom"], 900)

    def test_a_second_launch_reaches_the_running_app(self):
        path = os.path.join(SANDBOX.name, "one.sock")
        server = instance.claim({}, path)
        messages = []
        server.activated.connect(messages.append)
        self.assertIsNone(instance.claim({"mode": "convert"}, path))
        main.pause(100)
        self.assertEqual(messages, [{"mode": "convert"}])
        server.server.close()

    def test_the_ui_cannot_leave_its_data_folder(self):
        self.assertIsNone(self.win.api.readFile("/etc/hostname")[0])
        self.assertFalse(self.win.api.writeFile(str(self.state.parent / ".." / "x"), "")[0])
        self.assertIsNone(self.win.host.lua.eval("os.execute or io or require or dofile"))

    def test_it_follows_the_noctalia_palette(self):
        folder = Path(SANDBOX.name, "config", "noctalia-calc")
        folder.mkdir(parents=True, exist_ok=True)
        self.addCleanup((folder / "noctalia-palette.conf").unlink)
        (folder / "noctalia-palette.conf").write_text("primary=#112233\nsurface=#445566\nbad name=#000000\n")
        self.assertEqual(noctalia_theme.load_roles()[1], "noctalia")
        self.win = self.open()
        self.assertEqual(self.js("getComputedStyle(document.body).backgroundColor"), "rgb(68, 85, 102)")


if __name__ == "__main__":
    unittest.main()
