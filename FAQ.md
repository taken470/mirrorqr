# MirrorQR — Frequently asked questions

Everything we hit on real phones: where each maker hides the developer menus, what each error
means, and the order of steps that fixed it. 한국어: **[FAQ.ko.md](FAQ.ko.md)** ·
Manual: [README.md](README.md) (English) · [README.ko.md](README.ko.md) (한국어) ·
Every version: [CHANGELOG.md](CHANGELOG.md).

The same ten answers are inside the app: **First setup → Frequently asked questions**
(`MirrorQR → 업데이트 확인` not needed — they ship with the app).

---

## Setup by phone maker

MirrorQR needs three switches on the phone before the first QR scan:

| Switch | What it is for |
|---|---|
| **USB debugging** | lets `adb` talk to the phone at all |
| **Wireless debugging** | connects over the same Wi-Fi, no cable, QR pairing |
| **USB debugging (Security settings)** | lets the Mac's **mouse and keyboard** act on the phone (Xiaomi/POCO/Redmi; a few other brands have it too) |

Both wireless debugging and the security switch are **switched off by a reboot** — turn them back
on afterwards.

### 1. Samsung Galaxy — Developer options and Wireless debugging

1. Settings › **About phone** › **Software information** › tap **Build number** seven times
   quickly. Enter your screen-lock code if asked; “Developer mode has been enabled” means it
   worked.
2. Settings › **Developer options** (bottom of the Settings list, or **System › Advanced**) —
   turn the switch at the top on.
3. Turn on **USB debugging** and **Wireless debugging**. When the phone asks “Allow USB
   debugging?”, tick **Always allow from this computer** and tap Allow.
4. Galaxy phones usually **do not have “USB debugging (Security settings)”** — skip it if it is
   not there. Turn it on only if your phone shows it.
5. Connection keeps dropping: Settings › **Connections** › **Wi-Fi** › the connected network ›
   **Advanced settings** › **MAC address type** › **Phone MAC**.

### 2. Xiaomi · POCO · Redmi (HyperOS / MIUI) — the menus that move

1. Settings › **About phone** › tap **OS version** seven times quickly (MIUI, before HyperOS:
   **MIUI version**). “Developer options are already enabled” means it was already on.
2. Settings › **Additional settings** › **Developer options** — turn the switch at the top on.
3. Turn on **USB debugging**, then **USB debugging (Security settings)**. The second one is the
   key to mouse and keyboard input. It may ask for your Mi Account password or fingerprint. Can't
   find it? Use the magnifier at the top of Developer options and search “security”.
4. **Reboot the phone once** after turning that switch on — Android only grants `INJECT_EVENTS`
   after a reboot.
5. **After the reboot, check the switch again.** On some POCO and Xiaomi phones
   *USB debugging (Security settings)* **switches itself off when the phone restarts**. Open
   Developer options and look: if it is off, turn it on again (no second reboot needed) and turn
   Wireless debugging back on.
6. Developer options, **bottom of the list**: tick **Turn off permission monitoring**. HyperOS can
   swallow keyboard letters without it.
7. Wi-Fi: Settings › **Wi-Fi** › the connected network › **Privacy** (or **Advanced**) ›
   **Use device MAC** — not “Use randomized MAC”.
8. Battery: Settings › **Battery** › turn power saving off, and turn **Turn off wireless debugging
   automatically** off in Developer options if your phone has it.

### 3. Google Pixel (and other stock Android)

1. Settings › **About phone** › tap **Build number** seven times quickly, then enter your PIN.
2. Settings › **System** › **Developer options** — turn the switch at the top on.
3. Turn on **USB debugging** and **Wireless debugging**. Pixel has **no** “USB debugging (Security
   settings)” item and does not need one for input.
4. Wireless debugging › **Pair device with QR code** — scan this app's QR from that screen, not
   from the Camera app.
5. Connection drops: Settings › **Network & internet** › **Internet** › the network's gear ›
   **Privacy** › **Use device MAC**.

---

## When something doesn't work

### 4. “Keyboard not working / the mouse won't move either”

Everything about input in one place. Read the branch that matches what you see — they look alike and
have different fixes.

#### 4-1. Neither the mouse nor the keyboard works (Xiaomi / POCO / Redmi)

**What you see.** The phone's picture is perfect in the mirror window, but clicks and keys never
arrive. `~/Library/Logs/MirrorQR/scrcpy.log` contains:

```
[server] ERROR: Could not invoke method
Caused by: java.lang.SecurityException: Injecting input events requires the caller (or the source
of the instrumentation, if any) to have the INJECT_EVENTS permission.
Make sure you have enabled "USB debugging (Security Settings)" and then rebooted your device.
```

**Why.** Android's own security rule: the `INJECT_EVENTS` permission is only handed to a debugging
shell after the vendor's security switch is on **and the phone has rebooted**. MirrorQR is not
broken — the phone is refusing the events.

**Fix, in this order.**

1. Settings › Additional settings › **Developer options** › turn on **USB debugging (Security
   settings)** — a different switch from “USB debugging”.
2. **Reboot the phone once.** This is the step people skip; without it nothing changes.
3. **After the reboot, open Developer options and check that the switch is still ON.** Some POCO and
   Xiaomi phones turn *USB debugging (Security settings)* **off again by themselves when they
   restart** — we hit exactly this on a POCO. If it is off, switch it on again; no second reboot is
   needed.
4. Turn **Wireless debugging** back on (the reboot switches that off too) and connect again.
5. Letters still missing? Tick **Turn off permission monitoring** at the bottom of Developer
   options and reopen the mirror window.

**Keyboard mode.** Once input works, keep **Keyboard mode = UHID** (the default): the phone sees a
real USB keyboard, which is the most reliable for Hangul switching. Change it in Connection options
on the Connect screen.

**In the app.** MirrorQR reads that line from the scrcpy log and puts an orange banner at the top
of **Connect** — “Mouse & keyboard blocked (Xiaomi/POCO)” — with the phone path and a button into
this section. The app cannot flip the switch for you: only the phone's own settings can.

#### 4-2. The mouse works but letters don't type

**What you see.** Touch and clicks work, numbers and brackets type, but Hangul or Latin letters
never appear — or only the first letter does.

**Why.** macOS is holding the keys inside its Korean input method (IME). While a Korean input
source is composing, key events are consumed by macOS and never reach scrcpy. The phone never sees
them.

**Fix, in this order.**

1. Set the Mac's input source to **ABC** (English): menu bar input menu, or macOS › System
   Settings › Keyboard › Input Sources › ABC. `Ctrl + Space` cycles input sources. MirrorQR also
   switches to ABC by itself while the mirror window is in front (Connection options › *Auto-switch
   Mac input to ABC*, on by default) and restores your Korean input when you leave.
2. Switch Korean/English **inside the phone** with `Shift + Space` in the mirror window — not with
   the Mac input method. (Gboard: Settings › Physical keyboard › *Input language switch* should be
   Shift+Space.)
3. Still nothing? Change **Keyboard mode** on the Connect screen: **UHID** (default, a real USB
   keyboard) or **SDK (stable)** (Android's keyboard API — try it when one particular app ignores
   UHID).
4. HyperOS only: tick **Turn off permission monitoring** in Developer options.

#### 4-3. It worked, then letters suddenly stopped

**What you see.** Mouse and scrolling still work and the window is fine, but letters stopped
arriving mid-session — after you clicked another app, left the window, or pressed a key by accident.

**Why.** The Mac input source changed under you. Clicking another app (KakaoTalk, a browser, the
mirror window after leaving it) or pressing the Mac's Korean/English key — **Caps Lock** with a
Korean keyboard, or `Ctrl + Space` — puts the menu bar back on Korean, and from that moment macOS
swallows the letters again. Numbers and brackets still type: that is the sign.

**Fix.**

1. Look at the menu bar: the input icon shows **한** (or 漢) instead of A/ABC.
2. Click once inside the mirror window, then set the menu bar input source back to **ABC**
   (English). `Ctrl + Space` cycles it.
3. Use `Shift + Space` inside the mirror window for Korean/English on the phone — never the Mac
   input method.
4. Keep Connection options › **Auto-switch Mac input to ABC** on (default) so coming back to the
   window restores ABC, and avoid Caps Lock while mirroring.

### 5. QR pairing drops at once with `protocol fault`

**What you see.** The QR is read and then pairing ends in 0 seconds:

```
error: protocol fault (couldn't read status message): Undefined error: 0
```

**Why.** Either something other than your phone answered the pairing service, the network hides the
phone (MAC randomisation, client isolation, VPN), the Mac has no Local Network permission, or an
old `adb` daemon left behind by a previous version is holding port 5037.

**Fix, in this order** (the app does step 4 for you once, automatically, since v1.2.7):

1. **Scan from the right screen.** Phone: Settings › Developer options › Wireless debugging ›
   **Pair device with QR code**. A normal camera app reads the code but cannot pair.
2. **Phone Wi-Fi:** under the network's **Privacy / Advanced** settings choose **Use device MAC**
   (Galaxy: **Phone MAC**) instead of a randomised MAC, so the port stops changing.
3. **Mac:** System Settings › **Privacy & Security** › **Local Network** › allow **MirrorQR**, then
   quit and reopen the app.
4. **Restart adb:** sidebar › **Mac tools** › **Restart adb**, then try the QR again. The app also
   does `adb kill-server` → 0.5 s → `start-server` and retries the pair once by itself when it sees
   this error.
5. **Alternatives:** Pairing screen › **Pair with IP · code** (type the IP, port and 6-digit code
   shown in Wireless debugging › *Pair device with pairing code*), or plug the phone in over **USB**
   once and let it connect.
6. **Router:** phone and Mac on the same Wi-Fi, no VPN, and **client isolation (AP isolation)** off.

**Local Network permission path:** macOS 13 Ventura and later › System Settings › Privacy & Security
› Local Network › the **MirrorQR** switch. If MirrorQR is not listed, open the app once, then look
again; if it was denied, remove it with “−” and re-add it by launching the app.

### 6. Netflix, OTT and banking apps show a black screen with sound or subtitles only

**Why.** Those apps set `FLAG_SECURE`, and Android's DRM forbids every screen-capture path from
reading their window. scrcpy receives a black frame; audio and (in some players) subtitles still
come through.

**What to do.** Nothing — this is correct behaviour, not a MirrorQR bug, and no setting turns it
off. A USB cable, another mirroring app and Android's built-in screen recorder produce the same
black screen. Watch those apps on the phone itself; everything else mirrors normally.

### 7. Phone screen off, watching only on the Mac

- Connection options › **Turn the phone screen off** before you start, or press
  **`Option (Alt) + O`** inside the mirror window at any time. From that moment the phone stays
  black and the Mac window keeps showing it.
- **`Option (Alt) + Shift + O`** turns the phone screen back on.
- **Do not press the phone's physical power button** — it wakes Android to the lock screen, and the
  mirror window goes black (locked) too.
- Over Wi-Fi, *Stay awake* has no effect (Android honours it only while charging over USB). If the
  phone locks by itself, use `Option + Shift + O`.

---

## Everyday use

### 8. Sending files from the Mac to the phone

- Drag files from Finder onto the mirror window — **anywhere** on the window works — or press
  **Choose files…** in the drop zone on Connect.
- Each file's name, turn (`2 / 4`), size and progress bar are shown as it goes, with ✓ when it
  lands. **Clear** appears once everything has gone through.
- Files are saved to **`/sdcard/Download`** on the phone: open the phone's **Files** app ›
  **Downloads**.

### 9. Making small-window text sharp

- Keep Connection options › **Crisp small window (HEVC · OpenGL)** on. It keeps the phone's
  **native resolution**, encodes H.265 at **24 Mbps** and enables OpenGL mipmap filtering, so a
  smaller window keeps text crisp instead of shimmering.
- If the phone cannot encode H.265, MirrorQR falls back to H.264 **once**, by itself, and remembers
  that phone.
- A 1× external monitor has a physical limit no setting can pass: a 4K phone screen shown at a
  quarter of its size cannot be pixel-perfect. Open the window larger for fine print.
- Wireless quality follows the Wi-Fi; a **USB cable** gives the steadiest picture if the window
  keeps stuttering.

---

## Still stuck?

- Full log: **`~/Library/Logs/MirrorQR/scrcpy.log`**, and the **Recent log** in the sidebar copies
  with one button (newest line first).
- **MirrorQR → Check for Updates… (⌘U)** — a newer version may already fix it; every change is in
  [CHANGELOG.md](CHANGELOG.md).
- Open an issue with the log and your phone model:
  https://github.com/taken470/mirrorqr/issues
