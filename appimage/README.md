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
| `requirements.txt` | The Python packages inside the AppImage |
| `recipe/` | Desktop entry, start script and icon |
| `icon.svg` | The icon's source: `rsvg-convert -w 256 appimage/icon.svg -o appimage/recipe/noctalia-calc.png` |

The version comes from [`plugin.toml`](../noctalia-plugin/noctalia-calc/plugin.toml).

To check a finished build without opening a window:

```sh
dist/Noctalia-Calc-*.AppImage --selftest /tmp/noctalia-calc.png
```

It calculates 7 × 6 with the real keys, looks for errors and saves this picture:

<img src="../docs/screenshots/selftest.png" alt="The picture the self-test saves: 7 × 6 = 42" width="260">
