"""The maths modules on both runtimes they ship on: Luau (Noctalia) and Lua 5.4 (the app)."""

import re
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PLUGIN = ROOT / "noctalia-plugin" / "noctalia-calc"
MODULES = ("lib/numbers.luau", "lib/engine.luau", "lib/units.luau", "lib/dates.luau")


def bundle(budget_ms):
    """One script: the modules as functions, a `require` for them, a stand-in for Noctalia, then logic.lua."""
    parts = ["local BUDGET_MS = %d" % budget_ms,
             "local environment = { LANG = 'en_US.UTF-8' }",
             "local noctalia = { getenv = function(name) return environment[name] end }",
             "local sources, loaded = {}, {}",
             "local function load_module(name)",
             "  if loaded[name] == nil then",
             "    loaded[name] = sources[name](function(path) return load_module('lib/' .. path:match('[^/]+$')) end)",
             "  end",
             "  return loaded[name]",
             "end"]
    for name in MODULES:
        parts.append("sources[%r] = function(require)\n%s\nend" % (name, (PLUGIN / name).read_text(encoding="utf-8")))
    parts.append("do\n" + (ROOT / "tests" / "logic.lua").read_text(encoding="utf-8") + "\nend")
    return "\n".join(parts)


class LogicTests(unittest.TestCase):
    def run_with(self, program, budget_ms):
        if not shutil.which(program):
            self.skipTest(f"{program} is not installed")
        with tempfile.TemporaryDirectory(prefix="noctalia-calc-") as temp:
            script = Path(temp) / "logic.luau"
            script.write_text(bundle(budget_ms), encoding="utf-8")
            result = subprocess.run([program, str(script)], capture_output=True, text=True, timeout=120)
        output = result.stdout + result.stderr
        print(f"  {program}: {output.splitlines()[0] if output else 'no output'}")
        self.assertIn("ALL OK", output, output[-6000:])

    def test_on_luau(self):
        self.run_with("luau", 15)  # Noctalia allows 25 ms per callback, drawing included

    def test_on_lua(self):
        self.run_with("lua", 100)  # the app has no such limit; it only must not stutter

    def test_syntax_of_every_file(self):
        """Both compilers: Luau-only syntax would break the app, Lua-only syntax the plugin."""
        files = sorted(PLUGIN.rglob("*.luau"))
        self.assertTrue(files)
        for file in files:
            self.assertTrue(file.read_text(encoding="utf-8").startswith("--!nonstrict\n"), file)
            for command in (["luac", "-p"], ["luau-compile", "--null"]):
                if shutil.which(command[0]):
                    result = subprocess.run([*command, str(file)], capture_output=True, text=True)
                    self.assertEqual(result.returncode, 0, result.stderr + result.stdout)

    def test_no_unknown_globals(self):
        """A misspelled local reads as nil and fails only when that line runs."""
        if not shutil.which("luac"):
            self.skipTest("luac is not installed")
        known = {"noctalia", "ui", "panel", "barWidget", "require", "APP", "math", "string", "table", "os", "utf8", "type",
                 "tostring", "tonumber", "pairs", "ipairs", "pcall", "error", "select", "unpack", "next", "setmetatable",
                 "onOpen", "onClose", "onExit", "onKey", "onIpc", "onConfigChanged", "onClick", "onRightClick", "update"}
        for file in sorted(PLUGIN.rglob("*.luau")):
            listing = subprocess.run(["luac", "-l", "-l", "-p", str(file)], capture_output=True, text=True).stdout
            used = set(re.findall(r'_ENV "(\w+)"', listing))
            self.assertLessEqual(used, known, f"{file.name}: {used - known}")


if __name__ == "__main__":
    unittest.main(verbosity=2)
