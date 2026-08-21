# No Screen Shield

No Screen Shield removes iOS restrictions that block screenshots and screen recording of apps that opt out of capture. It is always-on: there is no preferences bundle, no toggle, and no menu. Once installed it is active everywhere for the user.

<a href="https://github.com/Kyle-Ye/ScreenShieldKit">Reference</a>

The package identifier is `com.frostynxth.noscreenshield`.

## What it does

iOS exposes two mechanisms that apps use to prevent screenshots and screen recording of their content.

The screenshot-action mechanism runs in `SpringBoard`. Apps post `UIDidTakeScreenshotAction` (or an action whose type is 18) through `FBScene.sendActions:`. No Screen Shield hooks that dispatch point and drops any screenshot action whose originating client is a normal user process (uid 501). Non-target processes are left untouched.

The layer-update gate runs in `backboardd`. `CA::Render::Updater::prepare_layer0` consults a `disableUpdateMask` branch that the system uses to refuse rendering layers it considers uncapturable. No Screen Shield scans that function at runtime, locates the conditional branch, and replaces it with a NOP. It then hooks `CA::WindowServer::Server::get_display_info` (and its XPC entry point `__XGetDisplayInfo`) and clears the cloned-display flag (bit 0x4) from the display-state output for target clients. That flag is what surfaces the screen-recording indicator, so clearing it suppresses the recording state for the requesting user.

Both mechanisms verify the caller via its pid and audit token and only apply to uid 501. System daemons and the root account are never targeted.

## Supported environments

- Target iOS: 14.0 and later.
- Jailbreaks: legacy, rootless, and roothide, built from the same source.
- Architectures: `arm64` and `arm64e`. The Makefile declares both.

Building on Linux cross-compiles `arm64` only. `arm64e` requires Apple's clang/Xcode toolchain, so `arm64e` slices are produced in an Apple-based environment. On-device or macOS theos builds produce both.

## Installation

Install the matching Deb for your jailbreak variant.

- Sileo, Zebra, or any APT front end on the device.
- Or side-load the built Deb with `dpkg -i` or `apt install ./package.deb`.

Respring SpringBoard (`killall backboardd` or via your package manager's respring) after installing.

For a rootless jailbreak, install the `iphoneos-arm64` package. For roothide, install the `iphoneos-arm64e` package. The legacy `iphoneos-arm` package covers non-rootless setups.

## Building from source

Requires theos, the iOS 16.5 SDK, ldid, and the iOS arm64 toolchain. Set up the environment with:

```bash
export THEOS=~/theos
export PATH="$THEOS/bin:$HOME/.local/bin:$HOME/.local/opt/pkgroot/usr/bin:$PATH"
```

With the theos roothide fork, the iOS 16.5 SDK installed under `~/theos/sdks/iPhoneOS16.5.sdk`, ldid at `~/.local/bin/ldid`, and `dpkg-deb` available from a home-directory package root, build all three variants from the project root:

```bash
# Legacy (iphoneos-arm)
make clean package FINALPACKAGE=1 ARCHS=arm64

# Rootless (iphoneos-arm64)
make clean package FINALPACKAGE=1 ARCHS=arm64 THEOS_PACKAGE_SCHEME=rootless

# Roothide (iphoneos-arm64e)
make clean package FINALPACKAGE=1 ARCHS=arm64e THEOS_PACKAGE_SCHEME=roothide
```

Built Debs land in `packages/`. Output is verified for the expected Architecture and control metadata. The `testapp` target is DEBUG-only and never ships in a release Deb.

### Dependencies

No Screen Shield links statically against Dobby (`lib/libdobby.a`, bundled with `arm64` and `arm64e` slices), so no external Dobby package is required at install time. It depends only on `firmware (>= 14.0)`. PreferenceLoader is not a dependency and is not loaded.

## Debugging and logging

No Screen Shield logs through `os_log` under the subsystem `com.frostynxth.noscreenshield`. The following categories are used:

- `tweak` - load events and the entry point.
- `patchfinder` - symbol resolution and the runtime instruction scan.
- `screenshot-actions` - screenshot action hooking in SpringBoard.
- `capture-state` - `get_display_info` flag patching in backboardd.

Inspect from the device with:

```bash
log show --predicate 'subsystem == "com.frostynxth.noscreenshield"' --last 1h
```

Logs use `%{public}s` formatting so path and symbol values are visible without private-data suppression.

## Project layout

```
NoScreenShield.mm        Entry point and all hooks
Makefile                 Build rules, arch + scheme selection
control                  Package metadata (identifier, deps, scheme)
NoScreenShield.plist     Filter bundle: backboardd, SpringBoard
lib/libdobby.a           Statically linked Dobby, arm64 + arm64e slices
include/                 Public headers consumed by the build
layout/DEBIAN            postinst / prerm (no-op maintainers)
scripts/verify-dsc-patterns.py  Validate QuartzCore instruction patterns against dyld caches
.github/workflows/       CI build and release packaging
testapp/                 DEBUG-only companion, excluded from release builds
```

## How it works (developer notes)

The tweak is injected into `backboardd` and `SpringBoard` (see `NoScreenShield.plist` and `INSTALL_TARGET_PROCESSES` in the Makefile). Injection is decided at load time by `getprogname()`:

- `SpringBoard` - install only the screenshot-action hooks (`FBScene.sendActions:` via `MSHookMessageEx`).
- Anything else, including `backboardd` - install the disableUpdateMask code patch and the capture-state hooks.

The disableUpdateMask patch is resolved at runtime by scanning `CA::Render::Updater::prepare_layer0` in the loaded `QuartzCore` image. Two resolution strategies are kept: a modern path that follows a call to `allowed_in_update` and the clear-store that follows it, and a legacy fallback that matches a `TST` of `disableUpdateMask` followed by a `B.NE`. The located branch is patched to NOP (`0xD503201F`) with `DobbyCodePatch`.

The capture-state hooks resolve `get_display_info` and `__XGetDisplayInfo` by their mangled symbol names and walk the instructions in `get_display_info` to find the display-info struct offset that holds the cloned bit, supporting both the pre-iOS-18 and iOS-18-expanded layouts. The offset is stored per-load and the bit is cleared only for the thread that is currently serving a verified target client.

## Limitations and notes

- Targeting is restricted to uid 501. Apps running as a different uid are not affected.
- The instruction-pattern scan is what keeps the tweak working across iOS point releases. A future QuartzCore refactor that changes either `prepare_layer0` or `get_display_info` enough to break the scan will make capture bypass and screenshot bypass stop working for that release until the patterns are relearned.
- Screen recording indicators controlled outside these two mechanisms are not touched.
- No Screen Shield is always-on. If you need to disable it, remove the package or disable the tweak by its bundle name in your jailbreak's tweak manager.
