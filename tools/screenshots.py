#!/usr/bin/env python3
"""Take the pictures of the standalone app for the README: tools/screenshots.py [folder]   (default: docs/screenshots)

Runs offscreen with an empty data folder and Noctalia's default colors, so nothing personal gets into them.
"""

import os
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PALETTE = {
    "primary": "#f5e6a3", "on_primary": "#2c2a14", "secondary": "#a9aefe", "on_secondary": "#11112d", "tertiary": "#9bdfc4",
    "on_tertiary": "#11112d", "error": "#fd4663", "on_error": "#11112d", "surface": "#16162c", "on_surface": "#f3edf7",
    "on_surface_variant": "#9a9cc0", "surface_container": "#20213d", "surface_container_high": "#2a2b4d",
    "surface_container_highest": "#3a3c63", "secondary_container": "#444567", "on_secondary_container": "#b8bbf5",
    "outline_variant": "#3f4168",
}

os.environ["QT_QPA_PLATFORM"] = "offscreen"
os.environ.pop("DISPLAY", None)
sys.path.insert(0, str(ROOT / "noctalia-calc-app"))


def take(folder):
    import main
    import app_window
    app = main.create_app()
    win = app_window.AppWindow("calculator")
    win.show()
    main.wait_for_text(win, "Calculate")

    def click(*keys):
        for key in keys:
            main.javascript(win, f"document.querySelector('[data-key=\"{key}\"]').click()")

    def write(text):
        main.javascript(win, f"document.activeElement.select(); document.execCommand('insertText', false, {text!r})")

    def save(name):
        if not main.painted(win).save(str(folder / f"app-{name}.png")):
            raise SystemExit(f"cannot write {folder}/app-{name}.png")

    write("1249.90 * 0.81 + 35")
    save("calculator")
    click("pad5:4", "expand")
    write("2 * sin(30) + sqrt(16)")
    save("scientific")
    click("mode:convert")
    write("42.195")
    save("convert")
    main.close_window(app, win)


if __name__ == "__main__":
    target = Path(sys.argv[1] if len(sys.argv) > 1 else ROOT / "docs" / "screenshots").resolve()
    target.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="noctalia-calc-shots-") as home:
        os.environ.update(XDG_DATA_HOME=home, XDG_CONFIG_HOME=home, XDG_STATE_HOME=home, LC_ALL="en_US.UTF-8")
        config = Path(home, "noctalia-calc")
        config.mkdir()
        (config / "noctalia-palette.conf").write_text("".join(f"{role}={color}\n" for role, color in PALETTE.items()))
        take(target)
