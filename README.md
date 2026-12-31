# Noctalia Calc

A calculator that looks like a part of the [Noctalia](https://noctalia.dev) shell. It opens as a plain **+ − × ÷**
calculator, expands to scientific maths when you need it, converts units and calculates with dates.

It runs as a **Noctalia plugin**, as an **AppImage** on any Linux desktop or from **source**. All use the same interface and
the same maths, written in Luau.

<p align="center">
  <img src="docs/screenshots/overview.png" alt="The three modes side by side: calculator, unit conversion and dates" width="820">
</p>

<table>
  <tr>
    <td valign="top"><img src="docs/screenshots/noctalia.png" alt="The calculator opened from Noctalia's bar" width="330"></td>
    <td valign="top"><img src="docs/screenshots/app-scientific.png" alt="The app window with the scientific keys" width="215"></td>
    <td valign="top"><img src="noctalia-calc/screenshots/calendar.png" alt="Picking a date in the calendar" width="215"></td>
  </tr>
  <tr>
    <td align="center">In Noctalia's bar</td>
    <td align="center">Expanded, as an app</td>
    <td align="center">Picking a date</td>
  </tr>
</table>

- **Calculate**: click the keys or just type, for example `1249.90 * 0.81 + 35`. The result appears while you type.
- **Expand** with the *fx* button: trigonometry, logarithms, powers, roots, factorials, memory, and functions such as
  `integral(x², x, 0, 3)`, `solve(x² = 2, x)`, `sum(k², k, 1, 10)` and `deriv(x³, x, 2)`.
- **Convert** between units of 16 kinds: length, area, volume, weight, temperature, speed, time, data, data rate, energy,
  power, pressure, force, angle, fuel economy and frequency. The amount can be a calculation, too.
- **Dates**: the days, weeks and working days between two dates, or a date plus or minus years, months, weeks and days.
- **History** of the last 50 calculations.
- **Follows your theme and your language settings**: Noctalia's colors, font and corners; `1.5` or `1,5`;
  `12/31/2026`, `31.12.2026` or `2026-12-31`.
- **Private and offline**: it never goes online. That is also why it does not convert currencies.

## Setup

| Choose | If you |
| --- | --- |
| [**A: Noctalia plugin**](#a-noctalia-plugin) | use the Noctalia shell |
| [**B: AppImage**](#b-appimage) | want one file to download and open, on any desktop. **Not sure? Take this one.** |
| [**C: Source code**](#c-source-code) | want to run or change the code |

### A: Noctalia plugin

You need Noctalia 5.4 or newer and `git`.

1. Paste these lines into a terminal:

   ```sh
   noctalia msg plugins source add noctalia-calc git https://github.com/0rz0rz0rz/Noctalia-Calc
   noctalia msg plugins enable 0rz0rz0rz/noctalia-calc
   ```
2. Open Noctalia's settings, click your bar (for example **Bar: default**) and add the **Noctalia Calc** widget in the
   tab **Widget List**. A calculator icon appears in the bar.
3. Click it.

To open it with a key instead, bind this command in your compositor:

```sh
noctalia msg panel-toggle 0rz0rz0rz/noctalia-calc:main
```

**To update**, run `noctalia msg plugins update noctalia-calc`. Noctalia also looks for new versions by itself, unless you
switched that off.

**To remove it**, take the widget off your bar and run:

```sh
noctalia msg plugins disable 0rz0rz0rz/noctalia-calc
noctalia msg plugins source remove noctalia-calc
```

**Installed with `git clone` before?** That keeps working, and you update it as before. To change to the link, run
`noctalia msg plugins source remove noctalia-calc` and then step 1. Your widget and your history stay.

More about the plugin is in its [README](noctalia-calc/README.md).

### B: AppImage

1. Open the [latest release](https://github.com/0rz0rz0rz/Noctalia-Calc/releases/latest) and download the file that ends in
   `.AppImage`, under **Assets**.
2. Allow the file to run: right click it, open **Properties** and switch on **Executable** (some file managers call it
   "Allow running as a program").
3. Double click the file.

Or in a terminal, in the folder with the download:

```sh
chmod +x Noctalia-Calc-0.1.1-x86_64.AppImage
./Noctalia-Calc-0.1.1-x86_64.AppImage
```

Add `calculator`, `scientific`, `convert` or `dates` to say what to open. The window follows the height of its content. In a
tiling window manager it looks best floating; its app id is `noctalia-calc`. More about the app is in its
[README](noctalia-calc-app/README.md).

To add it to the menu, [install it](#install).

**To update**, download the new file and use it instead of the old one.

### C: Source code

You need `git` and Python 3.11 or newer.

```sh
git clone https://github.com/0rz0rz0rz/Noctalia-Calc.git ~/Noctalia-Calc
cd ~/Noctalia-Calc
python3 -m venv .venv
.venv/bin/pip install PySide6 lupa
.venv/bin/python noctalia-calc-app/main.py
```

To add it to the menu, [install it](#install).

**To update**, run `git -C ~/Noctalia-Calc pull`.

### Install

`tools/install.sh` from the source code adds the app to the menu, for your user only. It needs `git`, but no admin
password. It works for both B and C.

Get the source code, unless you have it already:

```sh
git clone https://github.com/0rz0rz0rz/Noctalia-Calc.git ~/Noctalia-Calc
```

Then run this line for the source code:

```sh
~/Noctalia-Calc/tools/install.sh
```

Or this one for the AppImage, with the place where you keep it:

```sh
~/Noctalia-Calc/tools/install.sh ~/Downloads/Noctalia-Calc-0.1.1-x86_64.AppImage
```

Keep the folder or the AppImage where it is: the app runs from there. **After an update**, run the same line again; an
AppImage has a new name each time.

### Uninstall

```sh
~/Noctalia-Calc/tools/install.sh --remove
```

This takes the app out of the menu again. Then delete the folder `~/Noctalia-Calc` and the AppImage. Your history and
options stay in `~/.local/share/noctalia-calc/`; delete that folder too if you don't want to keep them.

The plugin is separate: [remove it in Noctalia](#a-noctalia-plugin).

## Keys

| Key | What it does |
| --- | --- |
| `Enter` | Calculate |
| `Up`, `Down` | Earlier calculations |
| `Ctrl+1`, `Ctrl+2`, `Ctrl+3` | Calculate, Convert, Dates |
| `Ctrl+E` | Show or hide the scientific keys |
| `Escape` | Plugin: close the panel. App: clear, or go back |
| `Ctrl+Q` | App: close the window |

## What you can type

| Type | Result | |
| --- | --- | --- |
| `200 + 10%` | 220 | Percent of what stands before it |
| `2(3 + 4)` | 14 | The multiplication sign may be left out |
| `sqrt(2)`, `√2`, `2^10`, `5!` | | Roots, powers, factorials |
| `sin(30)` | 0.5 | In degrees; the **Deg** key switches to radians |
| `Ans * 2` | | Goes on with the last result |
| `max(4, 2)` | 4 | With a decimal comma, separate values with `;` |

The key next to **M−** lists every function with an example; a click inserts it.

Results are precise to about 12 digits. They are ordinary floating point numbers, so don't use them for exact arithmetic
with very large whole numbers.

## Problems

| Problem | Solution |
| --- | --- |
| The plugin does not show up in Noctalia | Run `noctalia msg plugins list`. The folder in step B1 must be the one that contains `noctalia-calc/`, without spaces in its path. |
| The decimal sign or the date format is wrong | Open **Options** (the sliders in the plugin, the gear in the app) and choose one. *System* follows `LC_NUMERIC` and `LC_TIME`. |
| The app does not use Noctalia's colors | See [Colors](noctalia-calc-app/README.md#colors). |
| The AppImage does not open | Start it in a terminal to see the reason. If it mentions `fuse`, install your distribution's `fuse3` package, or add `--appimage-extract-and-run` after the file name. |

## Development

| Path | Content |
| --- | --- |
| [`noctalia-calc/`](noctalia-calc/README.md) | The plugin: the whole interface and all the maths, in Luau |
| [`noctalia-calc-app/`](noctalia-calc-app/README.md) | The window that runs the same Luau files outside Noctalia |
| [`appimage/`](appimage/README.md) | The AppImage build |
| [`tests/`](tests/README.md) | Tests of the maths and of the app |
| `catalog.toml` | What Noctalia reads to install the plugin by its link |
| `noctalia-plugin/` | A link to the plugin, for installs from before it moved |
| `tools/` | `install.sh`, `screenshots.py` (takes the pictures of the app), `catalog.py` (writes `catalog.toml`) |

```sh
python3 tests/run.py                                   # all tests
noctalia plugins lint noctalia-calc    # the manifest and the scripts
appimage/build-appimage.sh                             # dist/Noctalia-Calc-<version>-x86_64.AppImage
```

The version is written once, in `noctalia-calc/plugin.toml`; the AppImage takes it from there. Run `tools/catalog.py` after
changing that file.

## License

The code is under the [MIT License](LICENSE). The app window is based on
[Umbriel-Settings](https://github.com/0rz0rz0rz/Umbriel-Settings) (MIT). The icons are
[Tabler Icons](https://tabler.io/icons) (MIT).

The AppImage also contains software by others under their own licenses, above all **Qt, Qt WebEngine and PySide6 under the LGPL 3**.
[THIRD-PARTY.md](appimage/licenses/THIRD-PARTY.md) lists every part with its license and source code.
