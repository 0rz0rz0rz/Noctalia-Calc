# Noctalia Calc

A simple calculator for the bar that expands to scientific maths, converts units and calculates with dates.

![The three modes: calculator, unit conversion and dates](thumbnail.webp)

| Simple | Expanded | Convert |
| --- | --- | --- |
| ![The simple calculator](screenshots/calculator.png) | ![The calculator with the scientific keys](screenshots/scientific.png) | ![Converting meters to feet](screenshots/convert.png) |

| Between dates | Calendar | Add or subtract |
| --- | --- | --- |
| ![Days between two dates](screenshots/dates.png) | ![Picking a date in the calendar](screenshots/calendar.png) | ![A date plus 100 days](screenshots/add.png) |

## Plugin

| | |
| --- | --- |
| ID | `0rz0rz0rz/noctalia-calc` |
| Entries | `bar` (bar widget), `main` (panel) |
| Version | 0.1.1 |
| Needs | Noctalia 5.4 or newer (plugin API 43), no other programs |

## Usage

Add the **Noctalia Calc** widget to the bar in **Settings → Bar**. A click opens the calculator, a right click copies the
last result.

Or bind a key in your compositor to:

```sh
noctalia msg panel-toggle 0rz0rz0rz/noctalia-calc:main
```

`panel-open` can also say what to show: `calculator`, `scientific`, `convert` or `dates`.

```sh
noctalia msg panel-open 0rz0rz0rz/noctalia-calc:main convert
```

You can type right away; no click is needed.

| Key | What it does |
| --- | --- |
| `Enter` | Calculate |
| `Up`, `Down` | Earlier calculations |
| `Ctrl+1`, `Ctrl+2`, `Ctrl+3` | Calculate, Convert, Dates |
| `Ctrl+E` | Show or hide the scientific keys |
| `Escape` | Close the panel |

The *fx* button in the header expands the calculator. It stays expanded until you click it again. The last scientific key
lists all functions, such as `integral`, `solve`, `sum`, `gcd` and `median`, with an example each.

## Settings

Of the bar widget, in **Settings → Bar**:

| Setting | Default | What it does |
| --- | --- | --- |
| `show_result` | `false` | Shows the last result next to the icon |

The other options are behind the gear in the panel: decimal sign, number of decimals, digit groups, date format, and
whether the history is kept.

## IPC

| Command | What it does |
| --- | --- |
| `noctalia msg plugin 0rz0rz0rz/noctalia-calc:main all calculate "12*(3+4)"` | Calculates, and adds the result to the history |
| `noctalia msg plugin 0rz0rz0rz/noctalia-calc:main all mode dates` | Switches to `calculator`, `scientific`, `convert` or `dates` |

Both reach the panel once it has been opened for the first time since Noctalia started.

## Notes

- It works offline and starts no other programs. That is why there are no currencies.
- The mode, the options, the memory and the last 50 calculations are kept in `state.json` in the plugin's data folder.
  Switch off **Options → Keep it after a restart** and the history and the last result are not written.
- `1.5` or `1,5` and the order of day and month follow `LC_NUMERIC` and `LC_TIME`. With a decimal comma, functions
  separate their values with `;`, as in `max(1,5; 2,5)`.
- Working days are Monday to Friday; public holidays are not known.
- A year counts 365.2425 days and a month a twelfth of that when you convert units of time. The date calculator uses the
  real calendar.
