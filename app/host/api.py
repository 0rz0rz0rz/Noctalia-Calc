"""The `noctalia` and `panel` globals for the shared UI, implemented for the standalone app.

Only the functions the shared Luau code calls are provided; there is no way to run a program from the UI.
"""

import contextlib
import json
import os
import tempfile


def atomic_write(path, data, mode=0o600):
    """Replace `path` with `data` (str) so readers never see a partial file."""
    directory = os.path.dirname(path) or "."
    os.makedirs(directory, mode=0o700, exist_ok=True)
    handle, tmp = tempfile.mkstemp(dir=directory, prefix=f".{os.path.basename(path)}.", suffix=".tmp")
    try:
        with os.fdopen(handle, "wb") as out:
            out.write(data.encode("utf-8"))
            out.flush()
            os.fsync(out.fileno())
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        with contextlib.suppress(OSError):
            os.unlink(tmp)
        raise


class NoctaliaApi:
    """`copy(text)` puts text on the clipboard; `data_dir` is the only folder the UI may use."""

    def __init__(self, host, data_dir, copy):
        self.host, self.data_dir, self.copy = host, os.path.abspath(data_dir), copy
        self.shared = {}

    def globals(self):
        lua = self.host
        noctalia = lua.to_lua({})
        for name in ("getenv", "pluginDataDir", "fileExists", "readFile", "writeFile", "copyToClipboard"):
            noctalia[name] = getattr(self, name)
        noctalia["json"] = lua.to_lua({})
        noctalia["json"]["encode"] = self.json_encode
        noctalia["json"]["decode"] = self.json_decode
        noctalia["state"] = lua.to_lua({})
        noctalia["state"]["get"] = self.shared.get
        noctalia["state"]["set"] = self.shared.__setitem__
        panel = lua.to_lua({})
        panel["render"] = lua.render
        return {"noctalia": noctalia, "panel": panel}

    def _inside(self, path):
        path = os.path.abspath(path)
        if os.path.dirname(path) != self.data_dir:
            raise PermissionError(f"outside the data folder: {path}")
        return path

    def getenv(self, name):
        return os.environ.get(name)

    def pluginDataDir(self):
        return self.data_dir

    def fileExists(self, path):
        return os.path.isfile(path)

    def readFile(self, path):
        try:
            with open(self._inside(path), encoding="utf-8") as handle:
                return handle.read()
        except (OSError, UnicodeError) as error:
            return None, str(error)

    def writeFile(self, path, content):
        try:
            atomic_write(self._inside(path), content)
            return True
        except OSError as error:
            return False, str(error)

    def copyToClipboard(self, text, mime=None):
        self.copy(str(text))
        return True

    def json_encode(self, value):
        try:
            return json.dumps(self.host.to_py(value), ensure_ascii=False)
        except (TypeError, ValueError) as error:
            return None, str(error)

    def json_decode(self, text):
        try:
            return self.host.to_lua(json.loads(text))
        except (TypeError, ValueError, RecursionError) as error:
            return None, str(error)
