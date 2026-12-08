# Changelog

Every MirrorQR release, newest first. Korean: [CHANGELOG.ko.md](CHANGELOG.ko.md) ·
Manuals: [README.md](README.md) (English) · [README.ko.md](README.ko.md) (한국어)

MirrorQR updates itself: **MirrorQR → Check for Updates… (⌘U)** reads
[`control.json`](control.json), compares versions, downloads the `.zip`, verifies its sha256 and
relaunches itself. How that feed works is written up in [`docs/updates.md`](docs/updates.md).

Installers for every release from v1.2.2 on are on the
[Releases page](https://github.com/taken470/mirrorqr/releases). v1.0.0 – v1.2.1 are builds from
before the repository was made public; they are listed here so the whole history reads in one
place.

---

## v1.2.8 — 8 December 2026

**Blocked input named on screen — and every setup path in one FAQ**

<img src="docs/update-v1.2.8-card.png" width="720" alt="MirrorQR v1.2.8 update card (Korean UI)">

### When the phone refuses input, the app now says so

- On Xiaomi, POCO and Redmi (HyperOS/MIUI) with *USB debugging (Security settings)* off — or on but
  never rebooted — the picture mirrors fine while clicks and keys are dropped. scrcpy writes
  `… to have the INJECT_EVENTS permission` and *Make sure you have enabled "USB debugging (Security
  Settings)" and then rebooted your device* into its log, which nobody reads.
- MirrorQR now watches those lines while mirroring (and the failure message when a session ends)
  and puts an **orange banner at the top of Connect**: *Mouse & keyboard blocked (Xiaomi/POCO) —
  enable “USB debugging (Security Settings)” in Developer options and reboot your phone once.*
  The banner carries the phone path and a button into First setup. The app cannot flip the switch —
  only the phone can.
- **The switch can turn itself off again.** On POCO/Xiaomi phones we saw *USB debugging (Security
  settings)* go back to off **after the reboot**, which looks exactly like the first failure. The
  banner, the app FAQ and FAQ.md now say: reboot, then open Developer options and check the switch
  is still on before trying again (no second reboot needed).
- The same lines stay in *scrcpy warnings · errors*, so nothing is hidden from the log.

### Eleven answers inside the app

- *First setup* now ends with **Frequently asked questions**, eleven expandable cards. Every
  keyboard question sits under one heading — *“Keyboard not working / the mouse won't move either”* —
  and splits into the branch that matches the symptom:
  - setup paths for **Samsung Galaxy**, **Xiaomi · POCO · Redmi (HyperOS/MIUI)** and **Google
    Pixel** — where Developer options and Wireless debugging hide on each, which switches to turn
    on, and which ones a reboot switches off;
  - **keyboard ①: neither the mouse nor the keyboard** (INJECT_EVENTS, the security switch, one
    reboot, then check the switch is still on — some POCO phones turn it off again — and keep UHID);
  - **keyboard ②: the mouse works, letters don't** (Mac input source ABC, Shift+Space in the window,
    UHID ↔ SDK);
  - **keyboard ③: it worked, then letters suddenly stopped** (another app or a stray Caps Lock put
    the Mac back on Korean the moment you left the window — set the menu bar to ABC again and use
    Shift+Space inside the window);
  - **`protocol fault`** — scan from Wireless debugging, *Use device MAC*, macOS **Local Network**
    permission, **Restart adb**, IP·code pairing or one-time USB;
  - **black DRM screens** (Netflix, OTT, banking — `FLAG_SECURE`, every mirroring tool);
  - **phone screen off** (`Option (Alt) + O` / `Option (Alt) + Shift + O`);
  - **file transfer** (drag anywhere → `/sdcard/Download`) and **small-window sharpness**
    (HEVC · OpenGL, full resolution, 24 Mbps).

### FAQ.md and FAQ.ko.md

- The same answers, longer, with the exact menu paths and the order of fixes, in
  [`FAQ.md`](FAQ.md) and [`FAQ.ko.md`](FAQ.ko.md), linked from the top of both READMEs.

### Verified

- New unit tests (`FAQTests`, 11 cases) cover the detector on the real Xiaomi log line, case and
  settings/settings variants, normal lines, banner text in both languages, the eleven FAQ items,
  their key phrases and the three keyboard branches, and check that `FAQ.md` · `FAQ.ko.md` exist
  with 4-1 to 4-3 under the keyboard heading and are linked from the READMEs.
- `--selftest` checks the same rules in both languages and renders the new banner and FAQ card;
  macOS CI (GitHub Actions) rendered every screen again, including `09-inject-events` and
  `10-guide-faq` in English and Korean.

## v1.2.7 — 8 December 2026

**Pairing that survives a stale adb — and a restart button you can press**

<img src="docs/update-v1.2.7-card.png" width="720" alt="MirrorQR v1.2.7 update card (Korean UI)">

### Why pairing suddenly failed: the adb daemon an auto-update left behind

- After several in-app updates the app bundle is replaced while an older `adb` daemon keeps
  running in the background on `127.0.0.1:5037` — quitting MirrorQR with ⌘Q does not stop it.
  A new `adb pair` then ended **in 0 seconds**, on the QR (Bonjour) path and on typing
  `adb pair 192.168.0.180:33053 904588` by hand alike, with
  `error: protocol fault (couldn't read status message): Undefined error: 0`.
- Now, when `adb pair` fails with that daemon/handshake error, the app **restarts adb itself** —
  `adb kill-server` → 0.5 s wait → `start-server` — and **tries the pair once more**. Every step
  is written into the Recent log (`adb kill-server — …`, `adb start-server — …`, *Paired on the
  second try*). A wrong password or an unreachable phone is not retried, because restarting adb
  cannot help those.

### A restart button — and 0.4 s of patience before pairing

- **Mac tools** in the sidebar now has **Restart adb** next to the refresh arrow: one click kills
  the daemon, starts the bundled `adb` again and rescans for the phone.
- When Bonjour (or the once-a-second `adb mdns services` poll) finds the pairing service, the app
  waits **0.4 seconds** before running `adb pair`, so the phone's TLS pairing socket is ready. The
  same address heard twice is scheduled only once, and the timeline shows *Phone found* while it
  waits.
- The *Pairing was interrupted* message now points at **Restart adb** under Mac tools, and at
  plugging the phone in over USB once.

## v1.2.6 — 8 December 2026

**Pairs with the QR you scanned, and a log you can copy**

<img src="docs/update-v1.2.6-card.png" width="720" alt="MirrorQR v1.2.6 update card (Korean UI)">

### QR pairing: only the service that belongs to the QR on screen

- While a QR is on screen the app watches `_adb-tls-pairing._tcp`, but a busy Wi-Fi can also carry
  **other pairing services**: a QR scanned a minute earlier (`MirrorQR-0000`), a *pair with a
  pairing code* session (`adb-…`) or another app's session (`studio-…`). The app used to grab
  whichever answered first, run `adb pair` with the current password, end on *That code doesn't
  match* and stop waiting — so the real QR never got its chance.
- Now the mDNS name is compared with the service name written into the QR (`MirrorQR-4821`) and the
  app **pairs only with that one**. Case, a trailing `.local.` and a suffix in brackets are
  ignored; a name that only starts the same (`MirrorQR-48211`) is not.
- A service that doesn't match stays in the diagnostics and is noted in the log once
  (`Ignored another pairing service — adb-… · waiting for MirrorQR-4821`), while pairing keeps
  waiting for the QR's own service. The once-a-second `adb mdns services` poll uses the same rule.

### A log that stays readable — and copies newest first

- `adb start-server` is checked every 15 seconds while the app runs. When adb was already up it
  printed nothing, yet the app still wrote `adb start-server — ` into the log — one empty line
  every 15 seconds, which pushed the real `adb pair` errors off the Recent log. The line is now
  written only when adb actually prints something, when a server conflict is found, or when a
  button checks on purpose (Clean up adb, Start mirroring).
- The Recent log header has a **Copy** button. It copies the whole log (not just the five lines on
  screen), **newest line first**, so a fresh error is at the very top when you paste it into a
  message or a report.

## v1.2.5 — 8 December 2026

**Files in one drop, scans from the right screen**

<img src="docs/update-v1.2.5-dropzone.png" width="720" alt="Connect screen with the new centre drop zone (Korean UI)">

### File transfer: a large drop zone in the middle of Connect

- The file sender grew from one line at the bottom of the window into a **large dashed card in
  the middle of the Connect screen**. Drag files in from Finder, or press **Choose files…**.
- Everything is reported inside that card as it happens: the file name, its turn (`2 / 4`), its
  size (`4.6 MB`, `45.9 MB`), a progress bar, the destination `/sdcard/Download`, the phone it is
  going to, and a ✓ on each file that lands. Five files are listed at a time; the rest are summed
  up as `+ n more file(s)`.
- When the last file is done the card turns green with **Clear**; if some files fail it stays
  amber and asks you to check the cable or Wi-Fi and send again.
- Photos, videos and music are media-scanned straight after the push, so they appear in
  Gallery · Files without a rescan.
- Two refinements from the same release: the card's height is capped at 340 pt so a long transfer
  list does not push the rest of the screen away, and sizes of 10 MB and above are printed as
  whole numbers (`12 MB`).

### QR pairing: scan it from Wireless debugging, not the camera app

<img src="docs/update-v1.2.5-qr-warning.png" width="720" alt="QR pairing screen with the red warning box above the code">

- A **dark red warning box** sits right above the QR code, written in Korean and English at once:
  *Do NOT use the normal Camera app. You MUST open Settings > Developer options > Wireless
  debugging > Pair device with QR code on your phone to scan.*
- A normal camera app reads the code happily but cannot pair — only the *Pair device with QR code*
  screen opens the camera with wireless debugging rights.

### “Turn the phone screen off” explains what it does

- The toggle now carries its real behaviour: the phone's panel goes black **from the moment
  mirroring starts** and the Mac keeps showing the screen. There is nothing to press on the phone.
- Pressing the phone's **physical power button** wakes Android to the lock screen, so the mirror
  window turns black (locked) as well. Stay in the mirror window instead:
  `Option (Alt) + O` turns the phone screen off, `Option (Alt) + Shift + O` turns it back on.
- scrcpy 5.0.1 honours `--stay-awake` (the **Stay awake** toggle) only while the phone charges over
  **USB**. On a wireless (TCP/IP) connection it has no effect, so a long idle stretch can still let
  the phone lock — `Option + Shift + O` in the mirror window wakes it. If *Stay awake* is off, the
  note offers a **Also keep the phone awake** button.
- Switching the toggle while mirroring takes effect the next time mirroring is closed and started
  again.
- With the phone screen off the panel is dark, but touch and keyboard input through the mirror
  window keep working as usual.

### A sidebar that follows where you are

- **First launch** — `1. First setup → 2. QR Pairing → 3. Connect`, opening on First setup,
  because that is where a new phone starts.
- **After the first successful pairing or connection** — `1. Connect → 2. QR Pairing → 3. First
  setup`, so the everyday button sits at the top.
- The order changes by itself the moment a phone is paired or connected, and the history is kept in
  `UserDefaults`, so it stays that way after a relaunch.

### Verified

- 64 unit tests (file-size formatting, transfer progress, sidebar order, the guidance wording in
  both languages), `--selftest` (`SELFTEST OK`), `--smoke` (`SMOKE OK`) and 15 rendered screens,
  including the new drop zone in mid-transfer.
- Installers: `MirrorQR-v1.2.5.dmg` (fresh install) and `MirrorQR-v1.2.5.zip` (the asset
  `control.json` points at, sha256 `8ac50a93f80c33c9b74873e038445afa98e456c580371e000824e4dc22f564fc`).

---

## v1.2.4 — 8 December 2026

**Crisp small window, round two: HEVC at 24 Mbps**

- **HEVC (H.265) at 24 Mbps by default** — the stream was H.264 at 16 Mbps, which left mosquito
  noise and ringing on the edges of light text. The default codec is now H.265 at 24 Mbps, and the
  phone's native resolution is kept (`--max-size` is not set).
- **Automatic H.264 fallback** — if the phone has no HEVC encoder, or the Mac cannot open a
  decoder, MirrorQR reads the actual error line from the scrcpy log and retries **once** with
  H.264 and the same settings. A device that failed once is remembered, so the next connection
  starts on H.264 and the window always opens.
- **OpenGL mipmap + trilinear downscaling kept** — macOS's default metal renderer cannot filter
  when it scales down and drops horizontal strokes, so `--render-driver=opengl` with LOD −1 is
  still used (`--no-mipmaps` is never passed).
- **Stronger checks** — unit tests for the codec arguments and the fallback decision, and
  `--selftest` now proves the bundled scrcpy really accepts `--video-codec=`, `h265` and that
  mipmaps are not disabled. The reasoning behind the settings is written up alongside the code.

---

## v1.2.3 — 7 December 2026

**Native resolution kept, 16 Mbps, sharper small window**

- **Receive at the phone's own resolution** — the *Crisp small window* option used to pass
  `--max-size=1280`, which cut a tall phone (for example 1220×2712) down to 576 px wide, where
  Hangul strokes collapse into each other. That limit is gone.
- **16 Mbps + OpenGL downscale correction** — the native resolution arrives at
  `--video-bit-rate=16M`, and `--render-driver=opengl` filters with mipmaps and trilinear sampling,
  so text stays sharp even when the window is small.
- Toggle captions, both READMEs, `--selftest` and the unit tests were updated to match.

---

## v1.2.2 — 7 December 2026 — first public release

**In-app updates**

- **MirrorQR → Check for Updates… (⌘U)**, or the button at the bottom of the sidebar: the app reads
  [`control.json`](control.json), compares versions, downloads the `.zip`, verifies its **sha256**,
  swaps `MirrorQR.app` and reopens itself. If anything fails it puts the previous bundle back.
- A quiet background check **once a day** on launch; failures say nothing.
- **App and Edit menus**, so ⌘C / ⌘V work in the address field and other text fields.
- The repository was renamed `droidqr` → `mirrorqr`; the app tries the old feed address as well, so
  builds made under the old name keep updating.
- Includes the v1.2.1 fixes below.

---

## v1.2.1 — 7 December 2026 (build before the public release)

- `--render-driver=opengl` fixes the missing horizontal letter strokes when the window is scaled
  down on macOS.
- `Could not load disconnected icon` no longer shows up as an error: the icons scrcpy looks for
  ship inside the bundle and harmless icon lines are filtered out.
- Files can be dropped on **any part** of the Connect screen, not only on the drop strip.

---

## v1.2.0 — 7 December 2026 (first MirrorQR build, before the public release)

- Renamed from DroidQR to **MirrorQR** for the public release.
- **English · Korean UI** following the macOS system language, down to the setup guide, menus,
  toasts and error messages — 14 numbered steps with the exact menu names for Galaxy,
  Xiaomi · POCO and other phones.
- **Mac input-source guard** — while the mirror window is in front the Mac switches to an
  ASCII-capable input source and restores the Korean one afterwards; a red banner warns if it
  cannot switch.
- **adb conflict cleanup** — an old `adb` from Homebrew, Android Studio or another app holding port
  5037 is detected, the bundled `adb` is restarted with `kill-server`, and a **Clean up adb** button
  is offered.
- **Live scrcpy diagnostics** — `WARN:` / `ERROR:` lines appear in the app as they happen instead of
  staying in the log file.
- **Drag & drop file transfer** — files are pushed with `adb push` to `/sdcard/Download` and
  media-scanned so they show up in Gallery · Files.
- Sharper small window: `--max-size=1280` at 16 Mbps.

---

## v1.1.0 — 7 December 2026 (build before the public release)

- **Everything bundled** — `adb`, `scrcpy` and `scrcpy-server` live inside
  `MirrorQR.app/Contents/Resources/tools`, so a clean Mac needs no Homebrew and no PATH work.
- **Keyboard mode switch** — `--keyboard=uhid` makes the phone see a real keyboard;
  `--keyboard=sdk` is there for devices that refuse letters.
- **Port-change recovery** — stale `offline` wireless devices are pruned and reconnected on the new
  mDNS port after the phone sleeps.
- **Per-brand first setup** — the numbered guide carries the real Korean and English menu names.

---

## v1.0.0 — 7 December 2026 (first build)

- DroidQR: a one-time `_adb-tls-pairing._tcp` service, a `WIFI:T:ADB;…` QR code, and `adb pair` +
  `adb connect` run by the app — one scan, no terminal.
