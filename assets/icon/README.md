# App icon

The PrintGlance icon is an original design made for this project: a progress ring
with a printer nozzle and a freshly laid layer. It is drawn as plain SVG shapes and
contains no third-party artwork. Versions up to 1.2.7 used a 3D printer icon from
Flaticon instead (see the main README).

## Sources (edit these)

| File | Purpose |
|------|---------|
| `app_icon.svg` | Full icon: amber gradient background (#FFB938 to #F2780C), white nozzle and ring track, dark blue (#1F2A44) progress arc and laid layer. Master for the legacy launcher icons and for a future iOS icon. |
| `app_icon_foreground.svg` | The same drawing without the background, on transparent (the colours are chosen for the amber background). Foreground layer of the Android adaptive icon. |
| `app_icon_monochrome.svg` | One-colour version (white, the track at 40% opacity). Monochrome layer for Android 13+ themed icons. |

## Generated files (committed)

- `app_icon.png`, `app_icon_foreground.png`, `app_icon_monochrome.png`: 1024 x 1024 renders of the sources. `app_icon.png` is opaque (no alpha channel), as the App Store requires.
- `android/app/src/main/res/mipmap-*/ic_launcher.png`: legacy launcher icons, 48 to 192 px.
- `android/app/src/main/res/drawable-*/ic_launcher_foreground.png` and `ic_launcher_monochrome.png`: adaptive layers, 108 dp at mdpi to xxxhdpi (108 to 432 px).
- `android/app/src/main/res/drawable/ic_launcher_background.xml`: the amber gradient background of the adaptive icon (the same two colours as in `app_icon.svg`).
- `android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml`: the adaptive icon (background, foreground, monochrome).

The drawing keeps all important parts inside the central 60% of the canvas, so
Android masks (circle, rounded square, squircle) do not cut it.

The files in `res/` were rendered directly from the SVG sources; no icon generator
package is used (`flutter_launcher_icons` was removed). To change the icon, edit the
SVG files, render them with any SVG renderer at the sizes listed above and replace
the PNG files.

## iOS

There is no `ios/` folder yet. When the iOS port is started, `app_icon.png` (1024 x 1024,
opaque, square corners; iOS rounds them itself) is the source for the App Store and
the app icon set.
