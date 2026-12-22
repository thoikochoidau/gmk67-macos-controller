# GMK67 — macOS menu-bar controller

<p align="center">
  <img src="assets/icon.png" width="140" alt="GMK67 app icon — a keyboard inside an apple silhouette">
</p>

A lightweight native menu-bar app to configure the **Zuoya GMK67** keyboard
(USB `05ac:024f`, hfd.cn / HFD801 firmware) on macOS: **RGB lighting effects,
per-key RGB, and key remapping** — no Windows vendor driver needed.

It is a tiny Swift/AppKit agent (no Dock icon, no Electron), lives in the menu
bar, and can start at login and re-apply your saved look automatically.

## Download (prebuilt)

Grab **`GMK67.dmg`** from the [latest release](../../releases/latest), open it,
and **drag GMK67 onto the Applications folder**.

The app is self-signed (not notarized), so the first time you open it Gatekeeper
will complain. Either **right-click the app ▸ Open ▸ Open**, or clear the
quarantine flag once:

```bash
xattr -dr com.apple.quarantine /Applications/GMK67.app
```

Then open it and, in the **Device** tab, grant Input Monitoring and turn on
**Start at login**.

## Build from source

```bash
./build-app.sh      # builds and signs GMK67.app
open GMK67.app
./make-dmg.sh       # optional: package GMK67.dmg
```

To keep it around, move `GMK67.app` to `/Applications`.

## First-run permission (required)

macOS blocks HID access to keyboards until you allow it. Open the app from the
menu bar, go to the **Device** tab, click **Grant permission…**, then enable
**GMK67** under **System Settings ▸ Privacy & Security ▸ Input Monitoring**.
Reopen the popover and it should say *Connected*.

## Connection

- **Use a USB cable.** The 2.4 GHz dongle does **not** accept configuration
  (the vendor software is the same — wired only).
- The app auto-detects the wired board and the report mode.

## Features

- **Lighting** — 20 effects (Static … Shuttle, Off), solid color or rainbow,
  brightness, speed, direction.
- **Per-key RGB** — click keys on the on-screen board to paint them; set a base
  color for the rest; switches the board to custom lighting mode.
- **Remap** — normal layer and Fn layer, key→key remapping on the on-screen
  board, plus one-click presets: **Swap Fn ↔ Caps**, **Mac modifiers (⌘/⌥)**,
  and Caps → Esc / Control. Both layers are rewritten and committed on every
  apply, and a momentary-Fn key is mirrored onto both layers so it releases
  cleanly.
  *On stock HFD801 firmware only key→key remaps take effect; media targets are
  written but usually ignored by the firmware.*
- Settings are saved and re-applied on launch (the keyboard can't report its own
  state, so the app remembers it for you).

## Protocol

Transport is 64-byte HID **feature** reports (report id 0) on the wired keyboard
interface; every command is SET then GET and the reply echoes the command. All
commands begin with `04`; a transaction is `04 18` … `04 f0`.

| Command | Meaning |
|---|---|
| `04 13` + 1 page | lighting mode (effect/color/brightness/speed) |
| `04 23` + 9 pages | per-key colors, then select mode `0x80` |
| `04 11` / `04 27` + 9 pages | remap table, top / Fn layer |

"9 pages" = 576 bytes sent as nine 64-byte reports ending in `aa 55`. Keymap
writes are followed by an `04 02` commit (before `04 f0`) so they persist on the
board — this is required for remaps, unlike lighting writes.

### Credits / prior art (protocol reverse-engineering)

This app is an independent native-Swift implementation built from the
community's reverse-engineering of the vendor driver:

- [bitten-security/zuoya-gmk67](https://github.com/bitten-security/zuoya-gmk67) — protocol spec (`docs/PROTOCOL.md`), verified on hardware.
- [dogethememe3/gmk67ctl](https://github.com/dogethememe3/gmk67ctl) — Linux C implementation (ported here).
- [rcsn01/GMK-67-Driver](https://github.com/rcsn01/GMK-67-Driver) — macOS access notes.
- [snailb1007/MonKey](https://github.com/snailb1007/MonKey) — native-HID access notes for the same `05ac:024f` family.

Not affiliated with Zuoya. Use at your own risk.

## License

[GPL-3.0](LICENSE) — this project builds on the GPL-3.0 reverse-engineering in
bitten-security/zuoya-gmk67.
