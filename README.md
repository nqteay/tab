<p align="center"><img src="docs/tab/hero-scene.svg" width="100%" alt="Tab: every window, one keystroke. The ⌥ and ⇥ keys above a glass switcher showing a chart, a web page, code, a terminal and music, with a pixel moon rising behind the glass."></p>

**Tab is a black-and-white [AltTab](https://github.com/lwouis/alt-tab-macos) for macOS.** Hold ⌥ and press ⇥, and every open window appears as a live preview in Apple's Liquid Glass. Let go on the one you want.

<br>

<p align="center"><img src="docs/tab/glass.svg" width="100%" alt="The same moon behind three switchers. 0%: solid black glass hides it. 65%: Apple's glass frosts it. 100%: it shines straight through."></p>

### See-through, your way

**Settings → Appearance → Glass transparency.** 0% is solid black glass. 65%, the default, is Apple's glass with a dark tint. Above that the glass fades, and at 100% you see straight through it. The previews in Settings change as you drag.

<br>

<p align="center"><img src="docs/tab/settings.svg" width="100%" alt="Tab's Settings window: black and white, with an LED pixel font, pixel icons and the Glass transparency slider."></p>

### Black, white and pixels

- **Settings in an LED pixel font,** with pixel icons and nothing in colour.
- **A compact switcher:** at most 65% of the screen, smaller previews, a white selection, and apps without windows in a slim strip at the bottom.
- **Every feature on.** No Pro button, badges or prompts ([why](#about-pro)).
- **It stays on your Mac.** No updates, no telemetry, no network connections.

<br>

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

## More

- **Something wrong in Tab?** [Open an issue](https://github.com/nqteay/tab/issues). If it happens in the official AltTab too, please report it [there](https://github.com/lwouis/alt-tab-macos/issues) instead.
- **Want to change something?** [DEVELOPMENT.md](DEVELOPMENT.md) has the code map, every setting and hidden dial, the tests, and how to bring in a new AltTab release.
- **Credits and license:** Tab is a **modified version of AltTab 11.11.0** by Louis Pontoise and [its contributors](docs/contributors.md), changed by [nqteay](https://github.com/nqteay) in December 2026. It's licensed under the GPL-3.0, like AltTab ([LICENCE.md](LICENCE.md)), and comes with no warranty.

<br>

<p align="center"><img src="docs/tab/footer.svg" width="100%" alt="Open source, no updates, no telemetry."></p>
