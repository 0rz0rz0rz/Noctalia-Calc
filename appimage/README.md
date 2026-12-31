# The AppImage

<img src="recipe/noctalia-calc.png" alt="Icon of Noctalia Calc" width="96">

```sh
appimage/build-appimage.sh
```

builds `dist/Noctalia-Calc-<version>-<arch>.AppImage`. It needs `python3`, `curl`, `readelf` (binutils) and, the first
time, a network connection.

| File | Job |
| --- | --- |
| `build-appimage.sh` | Builds the AppImage and leaves out the parts of Qt that the app does not use |
| `fetch-pinned.sh` | Downloads Python, Qt and the build tools into `cache/` and checks every file |
| `pins.sh`, `*.lock` | The versions and checksums of those files |
| `licenses/` | The [list of bundled software](licenses/THIRD-PARTY.md) and its license texts, copied into the AppImage |
| `check-licenses.sh` | Stops the build if that list does not match the bundled versions |
| `requirements.txt` | The Python packages inside the AppImage |
| `recipe/` | Desktop entry, start script and icon |
| `icon.svg` | The icon's source: `rsvg-convert -w 256 appimage/icon.svg -o appimage/recipe/noctalia-calc.png` |

The version comes from [`plugin.toml`](../noctalia-plugin/noctalia-calc/plugin.toml).

After changing a version in `requirements.lock` or `pins.sh`, run `python3 tools/collect_licenses.py` and update
`licenses/THIRD-PARTY.md`. The build leaves out parts of Qt and Python that are only available under the GPL, and stops if
one of them is back.

To check a finished build without opening a window:

```sh
dist/Noctalia-Calc-*.AppImage --selftest /tmp/noctalia-calc.png
```

It calculates 7 × 6 with the real keys, looks for errors and saves this picture:

<img src="../docs/screenshots/selftest.png" alt="The picture the self-test saves: 7 × 6 = 42" width="260">
