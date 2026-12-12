# Tab

**A black-and-white build of [AltTab](https://github.com/lwouis/alt-tab-macos), the window switcher for macOS, with Apple's Liquid Glass.**
Hold ⌥ and press ⇥ to see every open window as a live preview, then let go on the one you want.

`open source · no updates · no telemetry`

## What's different from AltTab

- **Apple's Liquid Glass.** The switcher is a compact box (at most 65% of the screen) made of Apple's clear Liquid Glass: see-through, bending what's behind it, on a soft shadow.
- **Glass transparency, your call.** Set it in **Settings → Appearance → Glass transparency**; the previews in Settings change as you drag:
  - 0% is solid black glass;
  - 65%, the default, is Apple's glass with a dark tint;
  - above that the glass fades away, and at 100% it's fully see-through.
- **Made for a busy screen:**
  - smaller previews and a white selection;
  - apps without windows sit in a short icon strip at the bottom, centred in a slim section of their own.
- **Its own look:** a black-and-white Settings window with an LED pixel font, pixel icons and mono uppercase options.
- **Every feature is on,** with no Pro button, badges or prompts (see [About Pro](#about-pro)).
- **It stays on your Mac.** No automatic updates, crash reports or telemetry; Tab makes no network connections.

## Install

You build Tab yourself on your Mac; there's no download. You need **Xcode 26 or later** (free, from the App Store). Tab is made and tested on macOS 27, and Liquid Glass needs macOS 26 or later.

1. Open Xcode once so it finishes installing.
2. In Terminal, download Tab:

   ```bash
   git clone https://github.com/nqteay/tab.git
   ```

   ```bash
   cd tab
   ```

3. Make the signing certificate (once per Mac; macOS asks for your password). Thanks to it, macOS won't ask for Tab's permissions again after every update:

   ```bash
   scripts/tab/setup_signing.sh
   ```

4. Build and install `/Applications/Tab.app` (about a minute):

   ```bash
   scripts/tab/install.sh
   ```

5. When macOS asks, allow **Accessibility** and **Screen Recording** for Tab in System Settings → Privacy & Security. Tab needs them to switch windows and show their previews.

Tab has its own app ID, so it never touches an official AltTab on the same Mac. Don't run both at once, though: they'd both answer to ⌥⇥.

## Update and uninstall

**Update:**

```bash
git pull && scripts/tab/install.sh
```

**Uninstall:**
1. Quit Tab from its menu bar icon and delete `/Applications/Tab.app`.
2. Delete everything named `io.github.nqteay.tab` in these folders:
   - `~/Library/Preferences`
   - `~/Library/Application Support`
   - `~/Library/LaunchAgents`
   - `~/Library/Caches`
   - `~/Library/HTTPStorages`
3. Reset its permissions: `tccutil reset All io.github.nqteay.tab`

## About Pro

AltTab sells a Pro version. AltTab is free software under the GPL-3.0, which lets anyone change it and share the result, so this build includes those features. If Tab is useful to you, please support Louis Pontoise, who makes AltTab, by [buying AltTab Pro](https://alt-tab.app).

## Problems

If something is wrong in Tab, [open an issue](https://github.com/nqteay/tab/issues). If it happens in the official AltTab too, please report it [there](https://github.com/lwouis/alt-tab-macos/issues) instead.

## Development

The code map, every setting and hidden dial, the tests, and how to bring in a new AltTab release are in [DEVELOPMENT.md](DEVELOPMENT.md).

## Credits and license

- Tab is a **modified version of AltTab 11.11.0** by Louis Pontoise and [its contributors](docs/contributors.md), changed by [nqteay](https://github.com/nqteay) in December 2026.
- It's licensed under the GPL-3.0, like AltTab: [LICENCE.md](LICENCE.md). There is no warranty.
