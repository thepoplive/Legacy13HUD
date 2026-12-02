# Legacy13HUD

An iOS 13-style vertical volume HUD for iOS 6.1, built for the iPhone 3GS
(armv7, 320x480). It replaces the stock SpringBoard volume HUD, follows the
hardware volume buttons, and lets you drag or tap the HUD to change the
current system volume.

built with meow by sqmrak, https://github.com/sqmrak/meow

## What it does

- Intercepts `SBHUDController -presentHUDView:` and
  `-presentHUDView:autoDismissWithDelay:`.
- Suppresses only `SBVolumeHUDView`. The ringer/mute-switch HUD
  (`SBRingerHUDView`) is left untouched.
- Tracks live volume changes through `SBVolumeHUDView -setProgress:`, which is
  what SpringBoard calls when the volume buttons are held or pressed again.
- Draws a compact vertical pill in its own touch-transparent overlay window,
  above apps and the lock screen.
- Slides in from the left, collapses to a narrow bar, then fades away.
- Drag up/down or tap inside the HUD to set the volume. The system volume is
  changed through `AVSystemController` (current audio category) with
  `VolumeControl -setMediaVolume:` as a fallback.
- Uses only UIKit/CoreGraphics/QuartzCore APIs available on iOS 6. There is no
  `UIVisualEffectView`, no `CCUI*`, no Swift and no bitmap assets.

The visible controls are drawn with `UIBezierPath`/`CALayer`, so the dylib
stays small and the 3GS GPU does not have to composite backdrop snapshots.

## Layout

| Path | Purpose |
| --- | --- |
| `meow.toml` | Meow project, armv7 slice, package metadata and release checks |
| `src/MRYVolumeHUD.h` | Public HUD controller/view interfaces |
| `src/MRYVolumeHUD.m` | HUD view, speaker glyph, gestures, timers, overlay window |
| `src/Tweak.xm` | Logos hooks and the iOS 6 volume bridge |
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
`build/com.blxckfvde.13hud.ios6_1.1.0_iphoneos-arm.deb` and the dylib to
`build/armv7/Legacy13HUD.dylib`.

A regular theos toolchain on Linux/macOS can also be used: delete the
`[slice.armv7]` section and let Meow generate the default slice.

## Install

Copy the `.deb` to the device and install it with `dpkg`, or use any package
manager that accepts a local Debian file:

```sh
dpkg -i com.blxckfvde.13hud.ios6_1.1.0_iphoneos-arm.deb
```

`postinst` resprings SpringBoard. If you install manually, run
`killall -9 SpringBoard` afterwards. To uninstall:

```sh
dpkg -r com.blxckfvde.13hud.ios6
```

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

The build was cross-compiled and statically checked in Termux. It was then
installed on an iPhone 3GS running iOS 6.1.6 and the volume HUD was verified
there: the stock HUD is replaced, the hardware buttons update it live, and
drag/tap changes the system volume. The 1.1.0 package is the same code with the
renamed product and was installed over 1.0.0 without issues.

## Credits

- Original [13HUD](https://github.com/Muirey03/13HUD) by Muirey03: the visual
  direction and the compact/expanded HUD behaviour.
- [LegacyUI](https://github.com/thepoplive/LegacyUI) by thepoplive: the
  verified iOS 6.1 `SBHUDController`/`SBVolumeHUDView` hook pattern and the
  `VolumeControl` volume bridge used as a reference.
- iOS 6 port and packaging: blxckfvde.

## License

The original [13HUD](https://github.com/Muirey03/13HUD) does not declare a
license, so no license is granted for the parts derived from it. This iOS 6
port is published for personal use; ask the original author before
redistributing it commercially.
