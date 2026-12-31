# The app

A window that runs the plugin's Luau interface outside Noctalia. It has no calculator code of its own.

<p>
  <img src="../docs/screenshots/app-calculator.png" alt="The app as a simple calculator" width="260">
  <img src="../docs/screenshots/app-scientific.png" alt="The app with the scientific keys" width="260">
  <img src="../docs/screenshots/app-convert.png" alt="The app converting units" width="260">
</p>

```sh
pip install PySide6 lupa
python3 noctalia-calc-app/main.py                 # as you left it
python3 noctalia-calc-app/main.py scientific      # or: calculator, convert, dates
python3 noctalia-calc-app/main.py --selftest      # checks itself without a window and saves a picture
```

Only one window opens. Starting the app again raises it and switches to the mode you asked for.

## How it works

| File | Job |
| --- | --- |
| `main.py` | Command line, single window, self-test |
| `app_window.py` | The window; its height follows the page |
| `instance.py` | Finds a window that is already open |
| `host/runtime.py` | Runs `panel.luau` with Lua 5.4 (lupa), without access to files or programs |
| `host/api.py` | The few `noctalia.*` functions the interface uses |
| `host/theme.py`, `host/noctalia_theme.py`, `host/kde.py` | Colors, font and corners |
| `host/web/` | Draws the interface as HTML in Qt WebEngine |

The Luau files run on Noctalia's Luau and on Lua 5.4, so they use neither Luau-only syntax (`+=`, `continue`, types) nor
Lua-only libraries. `tests/test_logic.py` checks that.

## Files

| Path | Content |
| --- | --- |
| `~/.local/share/noctalia-calc/state.json` | Mode, options, memory and history. The plugin keeps its own. |

## Colors

The app takes the first of these that exists, and follows changes while it is open:

1. `~/.config/noctalia-calc/noctalia-palette.conf`, written by a Noctalia user template
2. `~/.config/umbriel-settings/noctalia-palette.conf`, the same file of
   [Umbriel-Settings](https://github.com/0rz0rz0rz/Umbriel-Settings)
3. The color scheme chosen in qt6ct, which Noctalia can write
4. The colors of your desktop

For exact colors without Umbriel-Settings, save this as `~/.config/noctalia/templates/noctalia-calc-palette.conf`:

```
<* for name, value in colors *>
{{ name }}={{ value.default.hex }}
<* endfor *>
```

and register it in Noctalia's configuration:

```toml
[theme.templates.user.noctalia_calc]
input_path = "$XDG_CONFIG_HOME/noctalia/templates/noctalia-calc-palette.conf"
output_path = "$XDG_CONFIG_HOME/noctalia-calc/noctalia-palette.conf"
```

The font and the corner radius come from Noctalia's `[shell]` settings.
