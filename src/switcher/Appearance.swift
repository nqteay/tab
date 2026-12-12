import Cocoa

class Appearance {
    // size
    static var resolvedSize = AppearanceSizePreference.medium
    static var hideThumbnails = Bool(false)
    static var windowPadding = CGFloat(1000)
    static var windowCornerRadius = CGFloat(1000)
    static var cellCornerRadius = CGFloat(1000)
    static var edgeInsetsSize = CGFloat(1000)
    static var maxWidthOnScreen = CGFloat(1000)
    static var rowsCount = CGFloat(1000)
    static var iconSize = CGFloat(1000)
    static var fontHeight = CGFloat(3)
    static var font = NSFont.systemFont(ofSize: fontHeight)
    static var windowMinWidthInRow = CGFloat(1000)
    static var windowMaxWidthInRow = CGFloat(1000)

    // size: constants
    static let maxHeightOnScreen = CGFloat(0.8)
    static let interCellPadding = CGFloat(1)
    static let intraCellPadding = CGFloat(5)
    static let appIconLabelSpacing = CGFloat(2)

    // theme
    static var fontColor = NSColor.red
    static var imagesShadowColor = NSColor.red // for icon, thumbnail and windowless images
    static var material = LegacyMaterial.ultraDark
    static var highlightBorderWidth = CGFloat(3)

    // theme: constants
    static var enablePanelShadow = true
    // Tab private build: the selection is white (black in the light theme, so it still shows) instead of Apple blue.
    private static var highlightInk: NSColor { currentTheme == .dark ? NateayTheme.ink : NateayTheme.accentInk }
    static var highlightFocusedBackgroundColor: NSColor { get { highlightInk.withAlphaComponent(0.16) } }
    static var highlightHoveredBackgroundColor: NSColor { get { highlightInk.withAlphaComponent(0.08) } }
    static var highlightFocusedBorderColor: NSColor { get { highlightInk } }
    static var highlightHoveredBorderColor: NSColor { get { highlightInk.withAlphaComponent(0.5) } }
    static var searchMatchHighlightColor: NSColor { get { NSColor.systemYellow.withAlphaComponent(0.5) } }
    static var searchMatchForegroundColor: NSColor { get { NSColor(calibratedWhite: 0.12, alpha: 1) } }

    private static var currentStyle: AppearanceStylePreference { Preferences.effectiveAppearanceStyle(SwitcherSession.activeShortcutIndex) }
    private static var currentSize: AppearanceSizePreference { Preferences.effectiveAppearanceSize(SwitcherSession.activeShortcutIndex) }
    static var currentTheme: AppearanceThemePreference {
        let theme = Preferences.effectiveAppearanceTheme(SwitcherSession.activeShortcutIndex)
        return theme == .system ? NSAppearance.currentDrawing().getThemeName() : theme
    }

    static func update() {
        updateSize()
        updateTheme()
    }

    private static func updateSize() {
        let isHorizontalScreen = NSScreen.preferred.isHorizontal()
        maxWidthOnScreen = AppearanceTestable.comfortableWidth(NSScreen.preferred.physicalSize().map { $0.width })
        if currentStyle == .thumbnails {
            maxWidthOnScreen = min(maxWidthOnScreen, RestyleDials.maxWidthOnScreen)
        }
        let sizeToApply: AppearanceSizePreference = currentSize == .auto ? .large : currentSize
        resolvedSize = sizeToApply
        applyConcreteSize(sizeToApply, isHorizontalScreen)
        updateFont()
    }

    static func applySize(_ size: AppearanceSizePreference) {
        let isHorizontalScreen = NSScreen.preferred.isHorizontal()
        resolvedSize = size
        applyConcreteSize(size, isHorizontalScreen)
        updateFont()
    }

    private static func applyConcreteSize(_ size: AppearanceSizePreference, _ isHorizontalScreen: Bool) {
        if currentStyle == .appIcons {
            appIconsSize(size)
        } else if currentStyle == .titles {
            titlesSize(size)
        } else {
            thumbnailsSize(isHorizontalScreen, size)
        }
    }

    private static func updateTheme() {
        highlightBorderWidth = currentStyle == .titles ? 2 : 3
        if currentTheme == .dark {
            darkTheme()
        } else {
            lightTheme()
        }
        // for the Cmd-Tab-like Liquid Glass, we don't want a shadow around the panel. Tab private build: Thumbnails
        // use Apple's standard clear glass now, which floats on a shadow like Apple's glass panels (and Titles).
        if #available(macOS 26.0, *), currentStyle == .appIcons && LiquidGlass.canUsePrivateLook {
            enablePanelShadow = false
        } else {
            enablePanelShadow = true
        }
    }

    private static func thumbnailsSize(_ isHorizontalScreen: Bool, _ size: AppearanceSizePreference) {
        hideThumbnails = false
        windowPadding = 18
        windowCornerRadius = 23
        cellCornerRadius = 10
        edgeInsetsSize = 12
        if #available(macOS 26.0, *) {
            windowPadding = RestyleDials.windowPadding
            cellCornerRadius = RestyleDials.cellCornerRadius
            windowCornerRadius = cellCornerRadius + windowPadding
        }
        switch size {
            case .small:
                rowsCount = isHorizontalScreen ? RestyleDials.smallRowsCount : RestyleDials.smallRowsCount + 3
                iconSize = 16
                fontHeight = 13
            case .medium:
                rowsCount = isHorizontalScreen ? 4 : 7
                iconSize = 26
                fontHeight = 14
            case .large, .auto:
                rowsCount = isHorizontalScreen ? 3 : 6
                iconSize = 28
                fontHeight = 16
        }
        let tilesPanelRatio = (NSScreen.preferred.frame.width * maxWidthOnScreen) / (NSScreen.preferred.frame.height * maxHeightOnScreen)
        (windowMinWidthInRow, windowMaxWidthInRow) = AppearanceTestable.goodValuesForThumbnailsWidthMinMax(tilesPanelRatio, rowsCount)
    }

    private static func appIconsSize(_ size: AppearanceSizePreference) {
        hideThumbnails = true
        windowPadding = 25
        windowCornerRadius = 23
        cellCornerRadius = 10
        edgeInsetsSize = 5
        if #available(macOS 26.0, *) {
            edgeInsetsSize = 6
        }
        windowMinWidthInRow = 0.04
        windowMaxWidthInRow = 0.3
        rowsCount = 1
        switch size {
            case .small:
                iconSize = 70
                fontHeight = 13
                if #available(macOS 26.0, *) {
                    windowCornerRadius = 50
                    cellCornerRadius = 24
                }
            case .medium:
                iconSize = 110
                fontHeight = 14
                if #available(macOS 26.0, *) {
                    windowCornerRadius = 55
                    cellCornerRadius = 35
                }
            case .large, .auto:
                windowPadding = 28
                iconSize = 150
                fontHeight = 16
                if #available(macOS 26.0, *) {
                    windowCornerRadius = 75
                    cellCornerRadius = 45
                }
        }
    }

    private static func titlesSize(_ size: AppearanceSizePreference) {
        hideThumbnails = true
        windowPadding = 18
        windowCornerRadius = 23
        cellCornerRadius = 10
        edgeInsetsSize = 7
        windowMinWidthInRow = 0.6
        windowMaxWidthInRow = 0.9
        rowsCount = 1
        switch size {
            case .small:
                iconSize = 18
                fontHeight = 13
            case .medium:
                iconSize = 24
                fontHeight = 14
            case .large, .auto:
                iconSize = 30
                fontHeight = 16
        }
    }

    private static func updateFont() {
        if #available(macOS 26.0, *) {
            font = NSFont.systemFont(ofSize: fontHeight, weight: currentStyle == .appIcons ? .semibold : .medium)
        } else {
            font = NSFont.systemFont(ofSize: fontHeight)
        }
    }

    private static func lightTheme() {
        fontColor = .black.withAlphaComponent(0.8)
        imagesShadowColor = .gray.withAlphaComponent(0.8)
        material = LegacyMaterial.mediumLight
    }

    private static func darkTheme() {
        fontColor = .white.withAlphaComponent(0.85)
        imagesShadowColor = .gray.withAlphaComponent(0.8)
        material = LegacyMaterial.dark
    }
}

/// The only `NSVisualEffectView.Material` values that pin light or dark explicitly. Deprecated in
/// 10.14 in favour of semantic materials, which we can't use: those follow the view's
/// `NSAppearance`, whereas our theme comes from the user's own preference (see `updateTheme`).
/// Referenced by rawValue because naming the cases trips `SWIFT_TREAT_WARNINGS_AS_ERRORS`.
enum LegacyMaterial {
    static let dark = NSVisualEffectView.Material(rawValue: 2)!
    static let mediumLight = NSVisualEffectView.Material(rawValue: 8)!
    static let ultraDark = NSVisualEffectView.Material(rawValue: 9)!
}

/// Local restyle of the Thumbnails switcher (Tab). Hidden dials, read from the app's defaults so the
/// look can be tuned without a rebuild: `defaults write <bundle ID> <key> -float <value>`, then
/// restart AltTab. A missing or non-numeric value falls back to the default here.
enum RestyleDials {
    /// Widest the switcher may get, as a fraction of the screen width (AltTab's own cap is up to 0.9).
    static var maxWidthOnScreen: CGFloat { read("restyle.maxWidthOnScreen", 0.65) }
    /// Glass edge around the tiles, in points (macOS 26+).
    static var windowPadding: CGFloat { read("restyle.windowPadding", 14) }
    /// Tile and highlight corner radius; the panel's corner adds `windowPadding` so the curves stay concentric.
    static var cellCornerRadius: CGFloat { read("restyle.cellCornerRadius", 12) }
    /// Rows that fit on a horizontal screen at size Small; more rows means smaller previews.
    static var smallRowsCount: CGFloat { read("restyle.smallRowsCount", 6) }
    /// Size of each icon in the bottom strip of apps without windows.
    static var stripIconSize: CGFloat { read("restyle.stripIconSize", 44) }
    /// Space around each strip icon, inside its tile.
    static var stripInset: CGFloat { read("restyle.stripInset", 6) }
    /// Points of the glass's outer edge hidden past the box (`SwitcherGlassView`). Where Liquid Glass meets the
    /// switcher window's edge, macOS draws a bright line along the top and bottom, about 3 points thick (glass
    /// inside a window has none); 3 cuts it off, 0 shows it.
    static var glassEdgeTrim: CGFloat { read("restyle.glassEdgeTrim", 3) }

    private static func read(_ key: String, _ fallback: CGFloat) -> CGFloat {
        guard let number = UserDefaults.standard.object(forKey: key) as? NSNumber else { return fallback }
        return CGFloat(number.doubleValue)
    }
}
