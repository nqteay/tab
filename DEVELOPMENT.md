# Developing Tab

Tab is a modified version of [AltTab](https://github.com/lwouis/alt-tab-macos) 11.11.0 (release commit `9daadcac`), GPL-3.0. This file covers what Tab changes and where, its settings, how to build, test and update it, and the gotchas. `AGENTS.md` has AltTab's own engineering rules, which still apply.

## Contents

1. [What Tab changes](#what-tab-changes)
2. [Code map](#code-map)
3. [Settings and hidden dials](#settings-and-hidden-dials)
4. [Build, install, test](#build-install-test)
5. [Updating to a new AltTab release](#updating-to-a-new-alttab-release)
6. [Gotchas](#gotchas)

## What Tab changes

### Its own app
- **Name:** `APP_DISPLAY_NAME = Tab` (`config/base.xcconfig`), shown in Spotlight, the menus and permission prompts.
- **App ID:** `io.github.nqteay.tab`, so Tab never shares settings, permissions or an `/Applications` copy with the official AltTab. The executable (`AltTab`) and Swift module keep AltTab's names.
- **Build label:** `TAB_BUILD_LABEL` (`open source`) appears in the Settings sidebar and status line. Both can be changed per machine in `config/local.xcconfig` (gitignored).
- **Icon:** the macOS Tab-key symbol ⇥ (SF Symbol `arrow.right.to.line`), on the app, the menu bar and the Settings sidebar.
  - `swift scripts/tab/make_icons.swift` draws `resources/icons/app/app.png` (1024px, a black squircle) and `resources/icons/menubar/menubar-0.pdf` (22pt).
  - The symbol is rasterised at 3x before going into the PDF, because drawing it straight into a PDF gives a black box.

### Every feature on, nothing phones home
- **Pro:** `LicenseManager.unlockAllProFeatures = true` makes `computeState()` always `.pro`. No Pro UI shows: `ProBadgeView` is always hidden and `SidebarList.setProBadge` removes badges.
- **No updater:** Sparkle is linked but never started; `SUEnableAutomaticChecks` is false; `updatePolicy` defaults to manual.
- **No crash reports:** AppCenter is never started.
- **No feedback, donation or account menu items.** The About window credits AltTab, links to this source and shows the licence notice.
- **No `license` cookie:** AltTab wrote one to tag its update checks.
- AltTab's licence checker only calls its server when a licence key is saved in the keychain, under Tab's own app ID; Tab never saves one.

### Settings window
- Black and white, in the `$NATEAY` look of the LED board on [github.com/nqteay](https://github.com/nqteay):
  - section titles in its 5×7 pixel font;
  - pixel section icons;
  - a sidebar with a ⇥ tile and the **TAB** wordmark;
  - mono uppercase options, with whatever is selected in white.
- **Controls:** segmented controls are painted by `NateaySegmentedCell`, toggles by `NateayToggle`, and cards have hairline borders. No accent blue anywhere.
- **Appearance tab:** adds the **Glass transparency** slider. The style cards above it redraw their glass while it moves.

### Switcher
- **Size:** at most 65% of the screen wide, with 14pt edges and smaller previews.
- **Selection:** white.
- **Glass** (macOS 26+):
  - **Thumbnails** use Apple's real clear Liquid Glass, with Apple's window shadow.
  - **Titles** uses Apple's regular glass.
  - **App Icons** keeps AltTab's private Cmd-Tab-like variant.
  - `SwitcherGlassView` (`TilesPanelBackgroundView.swift`) wraps all of them:
    - The glass sits in a clip rounded like the box.
    - The glass is 3pt bigger than the box on every side, which cuts off the bright line macOS draws where glass meets the window's edge.
    - The content sits on top of the glass, so the glass can fade without fading the previews.
- **Bottom strip:** apps without windows sit in a slim row of 44pt icons below a hairline divider, 14pt from the divider and 14pt from the box's bottom edge. The box's bottom padding shrinks to match, except when the grid scrolls.

## Code map

Everything Tab changes is in `git diff 9daadcac..HEAD`. Changes are marked `Tab private build` or `Local restyle` in comments. These files are the most likely to conflict when merging a new AltTab release.

**Tab's own files:**
- `src/tab/NateayTheme.swift` (app and tests). Pure maths and drawing:
  - the palette and the ⇥ symbol;
  - the glass maths (`glassTintAlpha`, `glassTint`, `glassOpacity`, `glassPreviewOpacity`) and `GlassEdgeTrim`;
  - the pixel font and icons.
- `src/tab/NateayThemeTests.swift` (tests).
- `src/tab/NateayViews.swift` (app): the AppKit pieces, including the style preview cards (`NateayStylePreview`).
- These are registered in `project.pbxproj` with IDs starting `4E4154454159…`. The `Nateay…` names come from the `$NATEAY` look.
- `scripts/tab/`: `setup_signing.sh`, `install.sh`, `test.sh`, `make_icons.swift`, `readme_art.py`.
- `docs/tab/`: the README's pictures, drawn by `readme_art.py`.

**AltTab files Tab changes, by area:**
- **Build:** `config/base.xcconfig`, `config/release.xcconfig` (signing), `Info.plist`, `.gitignore`. AltTab's release workflow (`.github/workflows/ci_cd.yml`) is removed.
- **App and menus:** `src/App.swift`, `src/Menubar.swift`.
- **Pro:** `src/pro/license/LicenseManager.swift`, `src/pro/ui/ProBadgeView.swift`.
- **Settings:**
  - `src/preferences/Preferences.swift`;
  - under `src/preferences/settings-window/`: `SettingsWindow.swift`, `SidebarList.swift`, `TableGroupView.swift`, `LabelAndControl.swift`, and the tabs `AboutTab`, `GeneralTab`, `AppearanceTab`, `ControlsTab` and `ShortcutEditor`;
  - under `src/kit/`: `Switch.swift`, `ImageTextButtonView.swift`, `LocalizedIllustration.swift` and `SheetWindow.swift`.
- **Switcher:**
  - `src/switcher/Appearance.swift`: sizes, the white selection, the shadow rule and the hidden dials;
  - under `src/switcher/main-window/`: `TilesPanelBackgroundView.swift` (glass), `TileGridLayout.swift` with its tests (the strip), `TileView.swift` and `TilesView.swift`.

## Settings and hidden dials

**Glass transparency** (Settings → Appearance; preference `glassTransparency`, default 65):

| Slider | Black tint | Glass shown | Looks like |
|---|---|---|---|
| 0% | 1.00 | 100% | solid black glass |
| 35% | 0.65 | 100% | dark glass |
| 65% (default) | 0.35 | 100% | Apple's glass, dimmed (Apple's own recipe for clear glass) |
| 86% | 0.14 | 40% | mostly see-through |
| 100% | none | 0% | fully see-through, no glass |

Apple's glass stays frosted however little it's tinted, so above the default the glass itself fades. In the light theme the tint is white. The switcher picks up a new value the next time it opens.

**Hidden dials** (`RestyleDials` in `src/switcher/Appearance.swift`). Set one, then restart Tab:

```bash
defaults write io.github.nqteay.tab restyle.<key> -float <value>
```

| Key | Default | What it does |
|---|---|---|
| `maxWidthOnScreen` | 0.65 | widest the box may get, as a share of the screen |
| `windowPadding` | 14 | the glass edge around the tiles, in points |
| `cellCornerRadius` | 12 | tile and selection corner radius |
| `smallRowsCount` | 6 | rows that fit at size Small (more rows means smaller previews) |
| `stripIconSize` | 44 | bottom-strip icon size |
| `stripInset` | 6 | room around each strip icon inside its tile |
| `glassEdgeTrim` | 3 | points of the glass's outer edge cut off (0 shows the window-edge line again) |

## Build, install, test

- **First time on a Mac:** run `scripts/tab/setup_signing.sh`. It makes the certificate that Release builds are signed with, so macOS keeps Tab's permissions from one build to the next.
- **Build and install:** run `scripts/tab/install.sh`. It:
  1. builds into `DerivedData.noindex/`, which Spotlight skips;
  2. quits and replaces only copies of this exact app;
  3. checks the signature;
  4. deletes every build file.
- **Tests:** run `scripts/tab/test.sh`. It runs the unit tests and deletes the build folder and test preference files afterwards.
  - **68 failures are expected:** 66 in LicenseManagerTests, LateReminderTests and ProPromptFlowTests (35 test cases), plus 2 SidebarListTests `testSetProBadge…`. They test the trial, licence and Pro badges that Tab turns off. Everything else must pass.
  - One class only: `scripts/tab/test.sh -only-testing:unit-tests/NateayThemeTests`.
- **README pictures:** run `python3 scripts/tab/readme_art.py` to redraw `docs/tab/*.svg`. With `--check` it only fails if a picture is out of date.
  - The pixel font and icons come from `NateayTheme.swift`, so redraw after changing them. The Settings window is drawn by hand in `settings()`: update it when the Appearance tab changes.
  - Every picture brings its own black background (GitHub also has a light theme), loads nothing from outside and has at most one slow movement, which stops for people who ask for reduced motion.
- Never build into a plain `DerivedData/` folder here. Spotlight would show the build copy as a second app, and opening that copy asks to move itself to Applications.

## Updating to a new AltTab release

1. `git remote add upstream https://github.com/lwouis/alt-tab-macos.git` (once), then `git fetch upstream --tags`.
2. Merge the new release tag. Resolve conflicts using the code map.
3. Bump `CURRENT_PROJECT_VERSION` in `config/base.xcconfig`, and the version in `README.md`.
4. Run the tests, install, and check the switcher and Settings on screen.

## Gotchas

- **Settings window:**
  - The sidebar list uses the `.inset` table style; `.sourceList` forced Apple's frosted grey selection.
  - The sidebar colour comes from an opaque background subview, because the sidebar material covers the container's own layer colour.
  - `NateaySegmentedCell` paints every segment itself; AppKit's `drawInterior` would add a blue selected bezel.
- **Glass:**
  - None of `NSGlassEffectView`'s settings, private ones included, make it see-through; only fading it (`alphaValue`) does.
  - Views inside its `contentView` fade with it, which is why the switcher's content sits on top of the glass.
  - Clip glass with a rounded `masksToBounds` container. A layer `mask` on an ancestor can break its backdrop.
  - Lay out in `setFrameSize`; AppKit doesn't always call `resizeSubviews`.
  - A window screenshot leaves out what's behind the window. To compare glass fairly, put samples in a normal window over a picture.
- **macOS:**
  - `lsregister -u` needs an absolute path, and a build's own registration can arrive a moment after the build ends.
  - Drawing an SF Symbol straight into a PDF context gives a black box; rasterise it first.
