# Tests

```sh
python3 tests/run.py          # everything
python3 tests/test_logic.py   # the maths only
python3 tests/test_app.py     # the app only
```

| File | What it checks |
| --- | --- |
| `logic.lua`, `test_logic.py` | More than 600 calculations, conversions and dates, on Luau **and** on Lua 5.4; the syntax of every script; that the slowest calculation stays below Noctalia's 25 ms limit |
| `test_app.py` | The real window: keys, typing, modes, clipboard, saved state, theme and single instance |
| `test_install.py` | `tools/install.sh` in a temporary home |

They need `luau`, `lua` 5.4, PySide6 and lupa. The app tests run without a display and in a temporary folder: no window
opens, and your own history and clipboard stay as they are. This is the kind of page they work with:

<img src="../docs/screenshots/app-calculator.png" alt="The app window the tests use" width="260">
