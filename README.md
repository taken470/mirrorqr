# MirrorQR

**macOS iPhone Mirroring for Android — Zero Terminal, Native SwiftUI, QR Wireless**

[![Platform](https://img.shields.io/badge/platform-macOS%2013%2B-black)](https://www.apple.com/macos/)
[![Swift](https://img.shields.io/badge/Swift-5.9-orange)](https://swift.org)
[![UI](https://img.shields.io/badge/UI-SwiftUI%20%2B%20AppKit-blue)](https://developer.apple.com/swiftui/)
[![License](https://img.shields.io/badge/license-MIT-green)](LICENSE)
[![Changelog](https://img.shields.io/badge/changelog-v1.2.8-lightgrey)](CHANGELOG.md)
[![FAQ](https://img.shields.io/badge/FAQ-setup%20%C2%B7%20mouse%20%C2%B7%20texts-blue)](FAQ.md)
[![한국어](https://img.shields.io/badge/README-한국어-blue)](README.ko.md)

Put your Android phone on the Mac and type on it with the Mac keyboard — the way iPhone
Mirroring works on macOS Sequoia, but for Android. Wireless debugging is set up by scanning
**one QR code**, and from then on it is a single button. No terminal, no Homebrew, no
`adb` commands to memorize.

<img src="docs/MirrorQR-demo.gif" width="820" alt="MirrorQR demo">

> **Something not working?** Every maker's setup path and the fixed order of steps — no mouse,
> no letters, `protocol fault`, black screens — is in the **[FAQ](FAQ.md)** (한국어:
> **[FAQ.ko.md](FAQ.ko.md)**). The same answers are inside the app under *First setup* →
> *Frequently asked questions*.

> [!CAUTION]
> **Letters not typing? Switch the Mac input source to `ABC` (English), then press `Shift+Space`
> inside the mirror window to toggle Korean/IME.**
> A Korean (non-ASCII) input source makes macOS hold letter keys back in its IME, so `scrcpy`
> never receives them — numbers and brackets still type, letters do not. MirrorQR switches the
> Mac input to `ABC` automatically while the mirror window is in front, and restores your Korean
> input when you leave (Connection options → *Auto-switch Mac input to ABC*).

![Connect screen](docs/screenshot-en.png)

## What's new in 1.2.8

- **Blocked input is now named on screen** — when scrcpy writes
  `… to have the INJECT_EVENTS permission` / *Make sure you have enabled "USB debugging (Security
  Settings)"*, MirrorQR shows an orange banner on **Connect** — including the POCO quirk where the
  switch turns itself off again after the reboot: *Mouse & keyboard blocked
  (Xiaomi/POCO)*, with the exact phone path and a button to the guide.
- **FAQ inside the app** — *First setup* ends with eleven expandable answers: Samsung, Xiaomi/POCO/
  Redmi (HyperOS) and Pixel setup paths, then every keyboard question under one heading with three
  branches — mouse *and* keyboard dead (INJECT_EVENTS + reboot, then check the switch is still on),
  letters only (ABC + Shift+Space), and “it worked, then stopped” (another app or Caps Lock put the
  Mac back on Korean) — plus `protocol fault`, black DRM screens, screen-off shortcuts, file
  transfer and small-window sharpness.
- **FAQ.md · FAQ.ko.md** — the same answers, longer, in the repository, linked from both READMEs.

## What's new in 1.2.7

- **Pairing survives a stale adb** — after several in-app updates an older `adb` daemon can be
  left running in the background, and `adb pair` (QR or typed by hand) then dies in 0 seconds with
  `protocol fault (couldn't read status message): Undefined error: 0`. The app now restarts adb by
  itself (`kill-server` → 0.5 s → `start-server`) and tries the pair **once more**, logging each
  step.
- **Restart adb** — a new button under *Mac tools* in the sidebar kills the daemon, starts the
  bundled adb again and rescans for the phone.
- **0.4 s of patience** — when Bonjour or the mDNS poll finds the pairing service, the app waits
  briefly before `adb pair` so the phone's TLS pairing socket is ready; the same address is never
  queued twice. *Pairing was interrupted* now points at **Restart adb** and at a one-time USB
  connection.

## What's new in 1.2.6

- **Pairing listens to the right QR** — a stale pairing service on the same Wi-Fi (an earlier QR,
  a *pair with a pairing code* session, another app) is no longer tried first and left failing with
  *That code doesn't match*. Only the mDNS service whose name matches the QR on screen is paired,
  and anything else is noted once in the log.
- **A log that stays readable** — the 15-second `adb start-server` check no longer writes an empty
  line while adb is already running, so real `adb pair` errors stay in the Recent log.
- **Copy the log** — a **Copy** button in the Recent log header copies the whole log with the
  newest line first, ready to paste into a message.

## What's new in 1.2.5

- **One large drop zone in the middle of Connect** — drag files onto it from Finder or press
  *Choose files…*. Each file's name, turn (`2 / 4`), size, progress bar, the `/sdcard/Download`
  destination and a ✓ as it lands are shown inside the card, and **Clear** appears once everything
  has gone through.
- **QR pairing warning** — a red box above the code (Korean and English) names the only screen that
  can pair: *Settings → Developer options → Wireless debugging → Pair device with QR code*. A normal
  camera app reads the QR but cannot pair.
- **Screen-off guidance** — what *Turn the phone screen off* really does, why the phone's power
  button brings up the lock screen, the `Option (Alt) + O` / `Option (Alt) + Shift + O` shortcuts,
  and that `--stay-awake` only counts while charging over USB.
- **A sidebar that adapts** — `First setup → QR Pairing → Connect` on first launch, then
  `Connect → QR Pairing → First setup` after the first pairing or connection.

Every version, English and Korean: [`CHANGELOG.md`](CHANGELOG.md) · [`CHANGELOG.ko.md`](CHANGELOG.ko.md).

## Why MirrorQR?

`scrcpy` is excellent, but on macOS it assumes a terminal and a working `adb`/`scrcpy` install.
MirrorQR packages the whole path into one `.dmg` and one QR scan.

| | Terminal `scrcpy` | **MirrorQR** |
|---|---|---|
| Install | `brew install scrcpy android-platform-tools` | Open the `.dmg`, drag to Applications |
| First connection | Enable wireless debugging, read IP/port, `adb pair`, `adb connect` | Scan one QR code |
| Every time after | `adb connect IP:PORT`, then `scrcpy` | Press **Start mirroring** |
| Port changes after sleep | `Server connection failed` — redo pairing | Finds the new mDNS port and reconnects |
| Keyboard stops working | Read `WARN:`/`ERROR:` in the terminal | Warnings appear in the app, Mac input auto-switches to `ABC` |
| Phone menus in Korean vs English | Guide is whatever you remember | 14 numbered steps per brand (Galaxy / Xiaomi·POCO / other) |
| Language | English only | English and Korean, following the macOS system language |

## Features

- **One QR, zero terminal** — MirrorQR advertises a one-time `_adb-tls-pairing._tcp` service,
  renders the `WIFI:T:ADB;…` payload, and runs `adb pair` + `adb connect` for you.
- **Everything bundled** — `adb`, `scrcpy` and `scrcpy-server` live inside
  `MirrorQR.app/Contents/Resources/tools`. A clean Mac needs nothing else (0 Homebrew paths).
- **Mac keyboard input** — `--keyboard=uhid` makes the phone see a real keyboard, so
  `Shift+Space`, Korean IMEs, Gboard and Samsung Keyboard work as usual. Switch to
  `--keyboard=sdk` if a device refuses letters.
- **Mac input source guard** — while the mirror window is in front, the Mac input source is
  switched to `ABC` (and restored afterwards), because a Korean IME otherwise swallows letters.
  A red banner warns you if it could not switch.
- **adb conflict cleanup** — an old `adb` from Homebrew/Android Studio/another app can hold port
  5037 and block keyboard input. MirrorQR detects the conflict, restarts the bundled `adb` with
  `kill-server`, and offers a one-click **Clean up adb** button.
- **Live scrcpy diagnostics** — `WARN:` / `ERROR:` lines from `scrcpy.log` are shown in the app
  as they happen, instead of staying hidden in a file. Harmless icon-loading lines
  (`Could not load disconnected icon`) are filtered out, and the two icons scrcpy wants
  (`scrcpy.png`, `disconnected.png`) ship inside the app bundle (`SCRCPY_ICON_DIR`).
- **Large file drop zone (`Download`)** — the middle of the Connect screen is one big drop card.
  Drag files in from Finder or press *Choose files…*, and the card itself reports each file's name,
  its turn (`2 / 4`), size, a progress bar, the destination `/sdcard/Download` and a ✓ as it lands
  (five files listed, the rest as `+ n more file(s)`). Files go by `adb push` and are media-scanned
  right after, so photos, videos and music show up in Gallery · Files immediately; when everything
  is sent a green check and **Clear** appear.
- **QR pairing that cannot be scanned in the wrong place** — a dark red warning box sits above the
  code, in Korean and English, naming the exact menu: *Settings → Developer options → Wireless
  debugging → Pair device with QR code*. A normal camera app reads the code but never pairs.
- **Screen off while mirroring, explained** — *Turn the phone screen off* blackens the phone's panel
  from the start while the Mac keeps streaming it. `Option (Alt) + O` / `Option (Alt) + Shift + O`
  toggle it from the mirror window; the phone's physical power button brings up Android's lock
  screen instead, and scrcpy 5.0.1's *Stay awake* only counts while charging over USB. See
  [Screen off & staying awake](#screen-off--staying-awake).
- **A sidebar that adapts** — first launch lists `1. First setup → 2. QR Pairing → 3. Connect` and
  opens on First setup; after the first successful pairing or connection it reorders itself to
  `1. Connect → 2. QR Pairing → 3. First setup` and stays that way across launches.
- **Crisp small window (HEVC · OpenGL)** — `--video-codec=h265 --video-bit-rate=24M --render-driver=opengl`
  by default: the phone's native resolution is streamed at HEVC 24 Mbps, which removes most of the
  H.264 4:2:0 mosquito noise around small text. OpenGL mipmap filtering (trilinear, LOD −1) keeps
  Hangul strokes intact when the window is small — the default macOS metal renderer cannot filter
  on downscale. Phones (or Macs) without an H.265 encoder automatically retry with H.264, so the
  window always opens. Toggle it off to return to scrcpy defaults — 8 Mbps, h264, metal.
- **Port-change recovery** — stale `offline` wireless devices are pruned and reconnected on the
  new mDNS port automatically.
- **In-app updates** — **MirrorQR → Check for Updates… (⌘U)**, or the same button at the bottom of
  the sidebar. It reads [`control.json`](control.json), compares versions, downloads the `.zip`,
  verifies its `sha256`, swaps `MirrorQR.app` and reopens itself. It also checks once a day in the
  background and stays quiet on any failure. What each version changed is in
  [`CHANGELOG.md`](CHANGELOG.md); the feed itself is described in [`docs/updates.md`](docs/updates.md).
- **English · 한국어 UI** — the app follows the macOS system language, including the setup guide,
  menus, toasts and error messages.
- **Private by design** — no screen, contact or file data leaves your Mac. Only preferences are
  stored in `UserDefaults`; the mirroring log stays in `~/Library/Logs/MirrorQR/scrcpy.log`.

## Install

1. Download `MirrorQR-v1.2.7.dmg` from Releases and drag **MirrorQR.app** into **Applications**.
2. The app is ad-hoc signed, so Gatekeeper asks once: **right-click the app → Open**.
   If it is still blocked:
   ```bash
   xattr -dr com.apple.quarantine /Applications/MirrorQR.app
   ```
3. That's it — no terminal, no Homebrew.

Requires macOS 13 Ventura or later (Apple silicon and Intel, universal build) and Android 11+
for wireless debugging.

## Connect in 3 steps

```
Phone: Settings → Developer options → Wireless debugging → "Pair device with QR code"
Mac:   MirrorQR → QR Pairing  (the QR is shown automatically)
       → the app finds the phone over mDNS and runs adb pair for you
       → it then runs adb connect on the new port
Next time: Connect → Start mirroring
```

- **First run only**: enable Developer options (tap *Build number* / *OS version* seven times),
  then **USB debugging**, **USB debugging (Security settings)** (needed for keyboard input on
  Xiaomi/POCO) and **Wireless debugging**. The app's **First setup** screen lists all 14 steps
  with the exact menu names for your brand.
- No QR (AP isolation on the router)? Use the **IP · code** tab and type the IP, port and 6-digit
  code from *Pair device with pairing code*.

## Screen off & staying awake

Two toggles in **Connection options** look alike but do different things:

| Toggle | What it actually does |
|---|---|
| **Turn the phone screen off** (`--turn-screen-off`) | The phone's panel goes black the moment mirroring starts; the Mac keeps showing the screen, and touch and keyboard keep working through the mirror window. |
| **Stay awake** (`--stay-awake`) | Asks Android not to lock the screen. scrcpy 5.0.1 only gets this while the phone charges over **USB** — on a wireless (TCP/IP) connection it has no effect. |

- Switch the phone screen on and off from the mirror window: **Option (Alt) + O** turns it off,
  **Option (Alt) + Shift + O** turns it back on.
- Pressing the phone's **physical power button** is not the way — Android wakes to the lock screen
  and the mirror window turns black with it. `Option + Shift + O` in the window brings the picture
  back.
- Changing either toggle while mirroring applies the next time you close the window and press
  **Start mirroring** again.
- Nothing has to be touched on the phone with its screen off. For a long session, plug it into USB so
  *Stay awake* can do its job.

## Keyboard & input source

| Symptom | Cause | Fix |
|---|---|---|
| Numbers and `[]` type, letters do not | macOS Korean input source is active (IME `markedText` swallows letters) | Switch the Mac input to `ABC`, then press `Shift+Space` **inside the mirror window** |
| Nothing types at all | Phone's *USB debugging (Security settings)* is off, or an old `adb` holds port 5037 | Enable it / press **Clean up adb** |
| EN/KR does not toggle | Gboard physical-keyboard shortcut differs | Gboard → Settings → Physical keyboard → *Input language switch* → `Shift+Space` or `Ctrl+Space` |
| Mouse works, keyboard does not | HyperOS permission monitoring | Developer options → bottom → *Turn off permission monitoring* |
| Window opens and closes at once | See the app's **scrcpy warnings · errors** card | The exact `WARN:`/`ERROR:` line tells you why |

MirrorQR also offers **Auto-switch Mac input to ABC** (on by default): when you click the mirror
window it selects an ASCII-capable input source, and when you move to another Mac app it restores
the Korean input source you had.

## Troubleshooting

**POCO / Xiaomi (HyperOS)**
- Enable *USB debugging (Security settings)* and complete its 3 confirmation dialogs.
- Scroll to the bottom of Developer options and tick *Turn off permission monitoring*.
- Set Wi-Fi to *Use device MAC* (not randomized) and turn power saving off, otherwise wireless
  debugging turns itself off and the port changes.

**Samsung Galaxy**
- *USB debugging (Security settings)* usually does not exist — skip it.
- Settings → Connections → Wi-Fi → *MAC address type* → *Phone MAC*.

**Any phone**
- Phone and Mac must be on the same Wi-Fi without client isolation; a VPN on either side breaks mDNS.
- If the address changes after sleep, press **Refresh** — the new mDNS port is found automatically.

## Updates

- **In the app** — **MirrorQR → Check for Updates… (⌘U)**, or the same button at the bottom of the
  sidebar: it reads [`control.json`](control.json), compares versions, downloads the `.zip`, verifies
  its `sha256`, replaces `MirrorQR.app` and reopens it. It also checks once a day in the background
  and says nothing on failure. [`docs/updates.md`](docs/updates.md) describes the feed.
- **What changed in each version** — [`CHANGELOG.md`](CHANGELOG.md) (English) and
  [`CHANGELOG.ko.md`](CHANGELOG.ko.md) (한국어), with the same notes on every
  [release page](https://github.com/taken470/mirrorqr/releases).

## Privacy

MirrorQR does not store, upload or share your screen, contacts or files. It browses mDNS on the
local network to find the phone, then runs the bundled `adb` and `scrcpy`. Preferences (toggles,
keyboard mode, phone brand, last device) live in `UserDefaults` under `kr.yeonhwa.mirrorqr`;
the mirroring log is written to `~/Library/Logs/MirrorQR/scrcpy.log`. Nothing is sent anywhere.
The Mac input-source check (`TISCopyCurrentKeyboardInputSource`) is a read-only system API and
requires no permission.

## Build from source

```bash
git clone https://github.com/taken470/mirrorqr.git && cd mirrorqr
swift test                 # 30+ unit tests (core logic, diagnostics, localization)
bash build/ci_macos.sh     # dist/MirrorQR.app, .zip, .dmg and dist/shots/{en,ko}/*.png
```

The same script runs in GitHub Actions (`.github/workflows/build-macos.yml`, `macos-latest`):
unit tests, universal release build, tool bundling, ad-hoc codesign, `--selftest`,
`--render-shots` in both languages, an `--smoke` launch, DMG creation, `hdiutil verify`, and a real
DMG mount check that all eight third-party notice documents are present.

### Self checks

- `--version` — print the version
- `--selftest` — QR payload, adb/mDNS parsing, scrcpy arguments, the 14-step guide in **both
  languages**, port recovery, adb-conflict detection, scrcpy log parsing, settings migration,
  the input-source swap state machine, the update feed (`UpdateFeed` · `UpdateVersion` · `sha256`
  mismatch rejection) and that the menu carries **Check for Updates…**, and that the bundled
  `adb`/`scrcpy`/`scrcpy-server` and scrcpy window · disconnected icons really run/load
  (`SELFTEST OK`)
- `--render-shots <dir>` — renders every screen in English and Korean plus the input-source
  warning, scrcpy-warning and adb-conflict states (`SHOTS OK`)
- `--smoke` — opens the real window (`SMOKE OK`)
- `--lang en|ko` — force the UI language

## Project layout

```
Sources/MirrorQRCore/    logic: QR payload, adb/mDNS parsing, tools, recovery,
                         scrcpy options, adb conflict, scrcpy log, input-source policy,
                         localization (L10n), 14-step setup guide, update feed (UpdateFeed · UpdateDigest)
Sources/MirrorQR/        app: SwiftUI screens, AppModel, Bonjour, adb runner,
                         InputSourceMonitor/Guard (Carbon TIS), Updater, MainMenu
Tests/MirrorQRCoreTests/ unit tests
Resources/               LICENSES.txt · SOURCES.txt · NOTICE-adb.txt · LICENSE-*.txt
build/ci_macos.sh        macOS build · bundle · check · package
control.json             update feed the app reads (see docs/updates.md)
CHANGELOG.md             what changed in every version (CHANGELOG.ko.md 한국어)
docs/                    MirrorQR-demo.gif · screenshot-en/ko.png · updates.md · update-v1.2.7-*.png
```

## Third-party software

MirrorQR bundles unmodified official builds:

- [scrcpy](https://github.com/Genymobile/scrcpy) 5.0.1 (+ `scrcpy-server`) — Apache License 2.0
- adb — Android SDK Platform-Tools 37.0.1 — Apache License 2.0
- Statically linked inside them: FFmpeg 9.0.2 (LGPL-2.1+), libusb 1.0.30 (LGPL-2.1+),
  dav1d 1.5.4 (BSD-2-Clause), SDL 3.4.18 (zlib), zlib (zlib)

Full notices, license texts, exact versions, SHA-256 checksums and the three-year source offer are
in [`Resources/LICENSES.txt`](Resources/LICENSES.txt) and
[`Resources/SOURCES.txt`](Resources/SOURCES.txt). The same documents ship inside
`MirrorQR.app/Contents/Resources/tools` and at the root of the DMG; the app's
**First setup → Licenses** button opens the folder.

## License

MirrorQR's own Swift code is MIT licensed — see [LICENSE](LICENSE).
The bundled tools keep their own licenses, listed above.

## Credits

Built by 마이클정 (Melach / 연화사진관) and 연화. Named **MirrorQR** for the global open-source release.
Issues and pull requests are welcome.
