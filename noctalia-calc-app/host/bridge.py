# Vendored from Umbriel-Settings (MIT), adapted for Noctalia Calc.
"""QWebChannel object between the web renderer and the Lua host."""

import json

from PySide6.QtCore import QObject, Signal, Slot


class Bridge(QObject):
    """Exposed to the page as `host`: Python → JS via signals, JS → Python via slots."""

    renderTree = Signal(str)
    themeCss = Signal(str)
    glyphMap = Signal(str)

    def __init__(self, glyph_json, on_ready, on_invoke, on_key, on_height, parent=None):
        super().__init__(parent)
        self.glyph_json = glyph_json
        self.on_ready, self.on_invoke, self.on_key, self.on_height = on_ready, on_invoke, on_key, on_height
        self.is_ready = False
        self.last_tree = None

    def send_tree(self, tree):
        self.last_tree = json.dumps(tree, ensure_ascii=False)
        if self.is_ready:
            self.renderTree.emit(self.last_tree)

    @Slot()
    def ready(self):
        self.is_ready = True
        self.glyphMap.emit(self.glyph_json)
        before = self.last_tree
        self.on_ready()
        # a reloaded page gets the last tree again, unless on_ready rendered (and sent) a new one
        if self.last_tree is not None and self.last_tree is before:
            self.renderTree.emit(self.last_tree)

    @Slot(str, str)
    def invoke(self, callback_json, args_json):
        try:
            callback, args = json.loads(callback_json), json.loads(args_json)
        except ValueError:
            return
        if isinstance(args, list):
            self.on_invoke(callback, args)

    @Slot(str)
    def key(self, chord):
        self.on_key(chord)

    @Slot(int)
    def contentHeight(self, height):
        """The height the page would like to have, after each render."""
        self.on_height(height)
