# Legacy13HUD

An iOS 13-style vertical volume HUD for iOS 6.1, built for the iPhone 3GS
(armv7, 320x480). It replaces the stock SpringBoard volume HUD, follows the
hardware volume buttons, lets you drag or tap the HUD to change the current
system volume, and adds a matching pill for the ring/silent switch.

built with meow by sqmrak, https://github.com/sqmrak/meow

## What it does

- Intercepts `SBHUDController -presentHUDView:` and
  `-presentHUDView:autoDismissWithDelay:`.
- Suppresses the stock volume HUD (`SBVolumeHUDView`) and, when the pill is
  enabled, the stock ringer HUD (`SBRingerHUDView` /
  `SBRingerHUDController +activate:`).
- Tracks live volume changes through `SBVolumeHUDView -setProgress:`, which is
  what SpringBoard calls when the volume buttons are held or pressed again.
- Draws a compact vertical pill in its own touch-transparent overlay window,
  above apps and the lock screen.
- Slides in from the chosen side, collapses to a narrow bar, then fades away.
- Drag up/down or tap inside the volume HUD to set the volume. The system
  volume is changed through `AVSystemController` (current audio category) with
  `VolumeControl -setMediaVolume:` as a fallback.
- Shows a bell pill (`Silent` / `Ring`) when the ring/silent switch changes.
  Tapping that pill calls `VolumeControl -toggleMute`.
- Uses only UIKit/CoreGraphics/QuartzCore APIs available on iOS 6. There is no
  `UIVisualEffectView`, no `CCUI*`, no Swift and no bitmap assets.

The visible controls are drawn with `UIBezierPath`/`CALayer`, so the dylib
stays small and the 3GS GPU does not have to composite backdrop snapshots.

## Settings

The pane lives in **Settings → Legacy13HUD** (PreferenceLoader). Every row is
wired to runtime code, and changes take effect through the Darwin notification
`com.blxckfvde.legacy13hud.settings.changed` without a respring.

| Setting | Key | Default | Effect |
| --- | --- | --- | --- |
| Enabled | `Enabled` | on | Master switch; off restores both stock HUDs |
| Theme | `Theme` | Light | Light/dark pill material and ink |
| Position | `Position` | Left | Left/right screen edge |
| Show Volume Percentage | `ShowPercentage` | on | `NN%` label inside the volume pill |
| Show on Lock Screen | `ShowOnLockScreen` | on | Off suppresses the HUD while locked |
| Silent Mode Pill | `ShowSilentPill` | on | Off leaves the stock ringer HUD alone |
| Respring | – | – | Red centred button at the end of the pane |

The preferences domain is `com.blxckfvde.legacy13hud`. The red Respring row is
a `PSButtonCell` handled by a small helper injected into Preferences.app; it
posts `com.blxckfvde.legacy13hud.respring`, and the SpringBoard tweak restarts
SpringBoard. That notification is observed even when the master switch is off,
so the button cannot lock the user out of the pane.

## Layout

| Path | Purpose |
| --- | --- |
| `meow.toml` | Meow project, two products, armv7 slice, package metadata and release checks |
| `src/MRYVolumeHUD.h` | Public HUD controller/view interfaces |
| `src/MRYVolumeHUD.m` | HUD view, glyphs, gestures, timers, overlay window |
| `src/L13Settings.h` | Preference domain, notification names and defaults model |
| `src/L13Settings.m` | File + `CFPreferences` preference reader |
| `src/Tweak.xm` | SpringBoard hooks, volume bridge, lock gating, silent pill, observers |
| `src/Prefs.xm` | Preferences.app helper: red Respring cell and action |
| `layout/Library/PreferenceLoader/Preferences/Legacy13HUD.plist` | Plist-only settings pane |
| `packaging/postinst`, `packaging/postrm` | Refresh SpringBoard after install/remove |
| `resources/speaker.svg` | Vector speaker mark used as the design source |

## Build

The checked-in `[slice.armv7]` is a Termux/Android cross-build slice. It uses:

- Termux clang (LLVM 21) for armv7 Mach-O objects,
- the theos `ld64` through `glibc-runner` (Termux `ld64.lld` rejects armv7),
- a native Android `ldid`,
- the iPhoneOS 6.1 SDK.

Point the two variables at your Meow toolchain and the iPhoneOS 6.1 SDK, then
build:

```sh
export MEOW_TC="$PWD/toolchain"
export MEOW_SDK_ARMV7="$PWD/sdk-repo/iPhoneOS6.1.sdk"
meow build
```

The package is written to
`build/com.blxckfvde.13hud.ios6_1.2.1_iphoneos-arm.deb`. It contains:

- `Legacy13HUD.dylib` — SpringBoard tweak (`com.apple.springboard`),
- `Legacy13HUDPrefs.dylib` — Preferences helper (`com.apple.Preferences`),
- `Legacy13HUD.plist` — the PreferenceLoader pane.

A regular theos toolchain on Linux/macOS can also be used: delete the
`[slice.armv7]` section and let Meow generate the default slice.

## Install

Copy the `.deb` to the device and install it with `dpkg`, or use any package
manager that accepts a local Debian file:

```sh
dpkg -i com.blxckfvde.13hud.ios6_1.2.1_iphoneos-arm.deb
```

`postinst` resprings SpringBoard. If you install manually, run
`killall -9 SpringBoard` afterwards. To uninstall:

```sh
dpkg -r com.blxckfvde.13hud.ios6
```

The package keeps the original `com.blxckfvde.13hud.ios6` identifier so it
upgrades 1.0.x/1.1.x in place; `postinst` also removes the old `13HUD.*`
filenames from earlier builds.

## Verification

The release checks in `meow.toml` verify:

- one armv7 slice,
- deployment target 6.0,
- a valid code signature,
- no iOS 7+ symbols from a small deny list,
- the `MRYVolumeHUDController` class is present,
- no unexpected dylib dependencies.

Run them with:

```sh
meow build release
```

The 1.1.0 volume HUD was cross-compiled in Termux, installed on an iPhone 3GS
running iOS 6.1.6, and verified there: the stock HUD is replaced, the hardware
buttons update it live, and drag/tap changes the system volume. Version 1.2.1
adds the settings pane and silent-mode pill. It also fixes the Theme/Position
rows (`PSLinkListCell` with `PSListItemsController`, `validTitles` /
`validValues`) and the red Respring row (`buttonAction`) after the first pane
build returned a PreferenceLoader error. The volume HUD and silent pill paths
were checked on the device; the final pane taps still need a manual look. No
claim is made here that every row was exercised automatically.

## Credits

- Original [13HUD](https://github.com/Muirey03/13HUD) by Muirey03: the visual
  direction and the compact/expanded HUD behaviour.
- [LegacyUI](https://github.com/thepoplive/LegacyUI) by thepoplive: the
  verified iOS 6.1 `SBHUDController`/`SBVolumeHUDView` hook pattern, the
  `VolumeControl` volume bridge, and the PreferenceLoader pane format used as
  references.
- iOS 6 port, settings and packaging: blxckfvde.

## License

The original [13HUD](https://github.com/Muirey03/13HUD) does not declare a
license, so no license is granted for the parts derived from it. This iOS 6
port is published for personal use; ask the original author before
redistributing it commercially.