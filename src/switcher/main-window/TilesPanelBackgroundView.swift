protocol EffectView: NSView {
    func updateAppearance(cornerRadius: CGFloat)
    /// Where `TilesView` places its content (scroll view, search field, empty-state label).
    /// For `NSVisualEffectView` that's the view itself; for `NSGlassEffectView` it's `contentView`,
    /// the only place Apple guarantees rendering for embedded views.
    var hostView: NSView { get }
}

extension EffectView {
    func updateAppearance() { updateAppearance(cornerRadius: Appearance.windowCornerRadius) }
}

@available(macOS 26.0, *)
extension NSGlassEffectView: EffectView {
    func updateAppearance(cornerRadius: CGFloat) {
        self.cornerRadius = cornerRadius
        // Left rectangular, the clip set in `makeGlassEffectView` draws a straight outline outside the
        // glass shape on macOS 27 (#5757). Set here, not there: cached views are reused across style
        // and size changes.
        layer!.cornerRadius = cornerRadius
        tintColor = Self.restyleTint()
    }

    /// Tab private build: Settings → Appearance → Glass transparency tints the glass of every style, black in
    /// the dark theme and white in the light one. Set on every summon (cached views are reused across styles), so
    /// a new value shows the next time the switcher opens.
    private static func restyleTint() -> NSColor? {
        NateayTheme.glassTint(transparencyPercent: Preferences.glassTransparency, dark: Appearance.currentTheme == .dark)
    }

    var hostView: NSView { contentView! }
}

class FrostedGlassEffectView: NSVisualEffectView, EffectView {
    var hostView: NSView { self }

    convenience init() {
        self.init(frame: .zero)
        blendingMode = .behindWindow
        state = .active
        wantsLayer = true
        updateAppearance()
    }

    func updateAppearance(cornerRadius: CGFloat) {
        material = Appearance.material
        updateRoundedCorners(cornerRadius)
    }

    /// using layer!.cornerRadius works but the corners are aliased; this custom approach gives smooth rounded corners
    /// see https://stackoverflow.com/a/29386935/2249756
    private func updateRoundedCorners(_ cornerRadius: CGFloat) {
        if cornerRadius == 0 {
            maskImage = nil
        } else {
            let edgeLength = 2.0 * cornerRadius + 1.0
            let mask = NSImage(size: NSSize(width: edgeLength, height: edgeLength), flipped: false) { rect in
                let bezierPath = NSBezierPath(roundedRect: rect, xRadius: cornerRadius, yRadius: cornerRadius)
                NSColor.black.set()
                bezierPath.fill()
                return true
            }
            mask.capInsets = NSEdgeInsets(top: cornerRadius, left: cornerRadius, bottom: cornerRadius, right: cornerRadius)
            mask.resizingMode = .stretch
            maskImage = mask
        }
    }
}

/// The App Icons style uses the private `set_variant:` on `NSGlassEffectView` to get the macOS
/// Cmd-Tab-like clear glass look. `style = .clear` alone renders nearly fully transparent, so the
/// variant is what makes the panel visible. Lives here as a free helper (no NSGlassEffectView subclass).
enum LiquidGlass {
    private static let setVariantSelector = NSSelectorFromString("set_variant:")
    private typealias SetVariantFn = @convention(c) (AnyObject, Selector, Int) -> Void

    static let canUsePrivateLook: Bool = {
        if #available(macOS 26.0, *) {
            return class_getInstanceMethod(object_getClass(NSGlassEffectView()), setVariantSelector) != nil
        }
        return false
    }()

    @available(macOS 26.0, *)
    static func applyClearVariant(_ view: NSGlassEffectView) {
        guard let method = class_getInstanceMethod(object_getClass(view), setVariantSelector) else { return }
        let f = unsafeBitCast(method_getImplementation(method), to: SetVariantFn.self)
        f(view, setVariantSelector, 3)
    }
}

enum EffectViewKind {
    case frosted
    case liquidGlassRegular
    /// Tab private build: Apple's real clear Liquid Glass (Thumbnails).
    case liquidGlassClear
    /// App Icons: the private Cmd-Tab-like variant.
    case liquidGlassCmdTab
}

func requiredEffectViewKind() -> EffectViewKind {
    if #available(macOS 26.0, *) {
        let style = Preferences.effectiveAppearanceStyle(SwitcherSession.activeShortcutIndex)
        if style == .appIcons, LiquidGlass.canUsePrivateLook {
            return .liquidGlassCmdTab
        }
        // Tab private build: Thumbnails use Apple's real clear Liquid Glass, dimmed by Settings → Appearance →
        // Glass transparency (Apple's own recipe for clear glass: a dimming layer, 35% by default). The Cmd-Tab
        // variant it used before looked like flat frosted plastic with a bright line along the top and bottom.
        if style == .thumbnails {
            return .liquidGlassClear
        }
        return .liquidGlassRegular
    }
    return .frosted
}

@available(macOS 26.0, *)
private func makeGlassEffectView(style: NSGlassEffectView.Style, cmdTabVariant: Bool) -> EffectView {
    SwitcherGlassView(style: style, cmdTabVariant: cmdTabVariant)
}

/// Tab private build: the switcher's Liquid Glass inside a clip rounded like the switcher.
/// - The clip keeps the glass's own shadow from showing as dark bits in the window's corners.
/// - It also hides the glass's outer edge. Where Liquid Glass meets the window's edge, macOS draws a bright line along
///   the top and bottom, above any tint, so the darker the glass, the more it shows. The glass is
///   `RestyleDials.glassEdgeTrim` points (3) bigger than this view on every side, so the clip cuts that line off
///   (`GlassEdgeTrim` has the geometry).
/// - The content (`host`) sits on top of the glass, not inside it, so Settings → Appearance → Glass transparency can
///   fade the glass alone (`NateayTheme.glassOpacity`): Apple's glass stays frosted however little it's tinted, and
///   fading it is the only way to see through it. `TilesView` sizes `host` to the box, so nothing moves.
@available(macOS 26.0, *)
final class SwitcherGlassView: NSView, EffectView {
    private let glass = NSGlassEffectView()
    private let host = NSView()
    private var trim = CGFloat(0)
    var hostView: NSView { host }

    init(style: NSGlassEffectView.Style, cmdTabVariant: Bool) {
        super.init(frame: .zero)
        glass.style = style
        if cmdTabVariant {
            LiquidGlass.applyClearVariant(glass)
        }
        glass.contentView = NSView()
        // without this, there are weird shadows around the corners (most visible with .regular glass)
        glass.wantsLayer = true
        glass.layer!.masksToBounds = true
        glass.layer!.cornerCurve = .continuous
        addSubview(glass)
        addSubview(host) // above the glass: the scroll view, search field and empty-state label
        // the clip, rounded like the switcher
        wantsLayer = true
        layer!.masksToBounds = true
        layer!.cornerCurve = .continuous
        updateAppearance()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func updateAppearance(cornerRadius: CGFloat) {
        trim = RestyleDials.glassEdgeTrim
        layer!.cornerRadius = cornerRadius
        glass.updateAppearance(cornerRadius: GlassEdgeTrim.glassCornerRadius(boxCornerRadius: cornerRadius, trim: trim))
        glass.alphaValue = NateayTheme.glassOpacity(transparencyPercent: Preferences.glassTransparency)
        layoutGlass()
    }

    /// AppKit calls this for every size change, however the frame is set (`TilesView` sets it on every summon).
    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        layoutGlass()
    }

    private func layoutGlass() {
        glass.frame = GlassEdgeTrim.glassFrame(boxSize: bounds.size, trim: trim)
        glass.contentView?.frame = glass.bounds
    }
}

func makeEffectView(for kind: EffectViewKind) -> EffectView {
    if #available(macOS 26.0, *) {
        switch kind {
            case .liquidGlassClear:
                return makeGlassEffectView(style: .clear, cmdTabVariant: false)
            case .liquidGlassCmdTab:
                return makeGlassEffectView(style: .clear, cmdTabVariant: true)
            case .liquidGlassRegular:
                if Preferences.effectiveAppearanceStyle(SwitcherSession.activeShortcutIndex) == .appIcons {
                    Logger.error {
                        let os = ProcessInfo.processInfo.operatingSystemVersion
                        return "Private API set_variant is no longer available. macOS version: \(os.majorVersion).\(os.minorVersion).\(os.patchVersion)"
                    }
                }
                return makeGlassEffectView(style: .regular, cmdTabVariant: false)
            case .frosted:
                break
        }
    }
    return FrostedGlassEffectView()
}
