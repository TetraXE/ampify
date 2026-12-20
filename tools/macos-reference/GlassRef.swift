// glassref: shows AppKit's own Liquid Glass (NSGlassEffectView in both styles, a glass button, a sidebar split view
// with a source list, a toolbar with a search field) over a test pattern, then writes every layer of its windows: the
// geometry, the backdrop properties and every filter's inputs, as Core Animation holds them. A reference tool: it
// reads private classes through KVC, only through getters they answer.
//
//   glassref <out-dir> light|dark
//
// It writes <out-dir>/layers-<appearance>.txt and <out-dir>/windows-<appearance>.txt (one "name number" line per
// window, for `screencapture -l`), then waits for <out-dir>/done-<appearance> (or 40 s) and quits.

import Cocoa
import ObjectiveC
import QuartzCore

let arguments = CommandLine.arguments
let outDir = URL(fileURLWithPath: arguments.count > 1 ? arguments[1] : ".")
let appearanceName = arguments.count > 2 ? arguments[2] : "light"

// Bars of colour crossed by a black grid every 24 points, so a lens or a blur shows in a capture.
final class PatternView: NSView {
    override func draw(_ dirtyRect: NSRect) {
        let colours: [NSColor] = [.systemRed, .systemOrange, .systemYellow, .systemGreen, .systemTeal, .systemBlue,
                                  .systemPurple, .systemPink, .white, .black]
        let barWidth = bounds.width / CGFloat(colours.count)
        for (index, colour) in colours.enumerated() {
            colour.setFill()
            NSRect(x: CGFloat(index) * barWidth, y: 0, width: barWidth, height: bounds.height).fill()
        }
        NSColor.black.setFill()
        var x: CGFloat = 0
        while x < bounds.width { NSRect(x: x, y: 0, width: 1, height: bounds.height).fill(); x += 24 }
        var y: CGFloat = 0
        while y < bounds.height { NSRect(x: 0, y: y, width: bounds.width, height: 1).fill(); y += 24 }
        let label = "Glass reference" as NSString
        label.draw(at: NSPoint(x: 20, y: bounds.height - 40),
                   withAttributes: [.font: NSFont.systemFont(ofSize: 22, weight: .bold), .foregroundColor: NSColor.white])
    }
}

let inputKeys = ["inputAberrationAmount", "inputAberrationAngle", "inputAberrationHeight", "inputAberrationOffset",
                 "inputAdaptive", "inputAddColor", "inputAddWhite", "inputAllowsGroup", "inputAlphaValues",
                 "inputAmount", "inputAngle", "inputAspectRatio", "inputBackColor0", "inputBackColor1",
                 "inputBackEnabled", "inputBackdropAware", "inputBackgroundColor", "inputBias", "inputBleedAmount",
                 "inputBleedBlurRadius", "inputBleedColorMatrixBlack", "inputBleedColorMatrixFillColor",
                 "inputBleedColorMatrixSaturation", "inputBleedColorMatrixWhite", "inputBleedDarkenBlend",
                 "inputBleedDistance0", "inputBleedDistance1", "inputBleedHeight", "inputBleedOpacity",
                 "inputBlueOffset", "inputBlueValues", "inputBlurDistance0", "inputBlurDistance1",
                 "inputBlurDistance2", "inputBlurDistance3", "inputBlurDistance4", "inputBlurFillBlurRadius",
                 "inputBlurFillDarkenOpacity", "inputBlurFillLightenOpacity", "inputBlurFillNormalOpacity",
                 "inputBlurOpacity0", "inputBlurOpacity1", "inputBlurOpacity2", "inputBlurOpacity3",
                 "inputBlurOpacity4", "inputBlurRadius", "inputBounds", "inputBrightness", "inputCenter",
                 "inputClamp", "inputClampPreserveHue", "inputColor", "inputColor0", "inputColor1", "inputColorMap",
                 "inputColorMatrix", "inputContrast", "inputCornerRadius", "inputCurvature", "inputDepth",
                 "inputDisplacement", "inputDisplayInvertAware", "inputDither", "inputEdgeEnd", "inputEdgeMode",
                 "inputEdgeOpacityEnd", "inputEdgeOpacityStart", "inputEdgeStart", "inputEffectHeight", "inputEnd",
                 "inputEndAngle", "inputExposure", "inputExtendEdges", "inputFaceColorMatrixBlack",
                 "inputFaceColorMatrixFillColor", "inputFaceColorMatrixMaxLuma", "inputFaceColorMatrixMaxLumaSDR",
                 "inputFaceColorMatrixSaturation", "inputFaceColorMatrixWhite", "inputFaceOpacity", "inputFade",
                 "inputFrontColor", "inputFrontEnabled", "inputGain", "inputGamma", "inputGaussianRadius",
                 "inputGreenOffset", "inputGreenValues", "inputHSVSpace", "inputHardEdges", "inputHeight",
                 "inputInnerRefractionAmount", "inputInnerRefractionHeight", "inputIntermediateBitDepth",
                 "inputKeyFillHighlightAmount", "inputKeyFillHighlightAngle", "inputKeyFillHighlightColorBias",
                 "inputKeyFillHighlightEffectOffset", "inputKeyFillHighlightHeight", "inputKeyFillHighlightSpread",
                 "inputKeyFillHighlightSpreadSDR", "inputLinear", "inputLuminance", "inputMaskImage",
                 "inputMaxHeadroom", "inputMode", "inputNormalizeEdges", "inputNormalizeEdgesTransparent",
                 "inputOffset", "inputOpacity", "inputOuterRefractionAmount", "inputOuterRefractionHeight",
                 "inputOverlayOpacity", "inputPoints", "inputPower", "inputPremultipliedValues", "inputQuality",
                 "inputRadius", "inputRedOffset", "inputRedValues", "inputRefractionAmount", "inputRefractionAngle",
                 "inputRefractionDistance0", "inputRefractionDistance1", "inputRefractionHeight",
                 "inputRefractionOffset", "inputRefractionOpacity", "inputReversed", "inputRingShadowBlurRadius",
                 "inputRingShadowMask", "inputRingShadowOffset", "inputRingShadowOpacity",
                 "inputRingShadowStrokeWidth", "inputSDRGradientDistance0", "inputSDRGradientDistance1",
                 "inputSDRHoldingToneEnabled", "inputSDRHoldingToneWhite", "inputSDRShadowOpacity",
                 "inputSaturation", "inputScale", "inputShadowAmount", "inputShadowBlurRadius", "inputShadowBounds",
                 "inputShadowColor", "inputShadowColorMatrixBlack", "inputShadowColorMatrixFillColor",
                 "inputShadowColorMatrixSaturation", "inputShadowColorMatrixWhite", "inputShadowDistanceOffset",
                 "inputShadowHeight", "inputShadowOffset", "inputShadowOpacity", "inputShadowRadius",
                 "inputShadowVibrancyContribution", "inputSigma", "inputSourceSublayerName", "inputSpread",
                 "inputStart", "inputStartAngle", "inputStrength", "inputThreshold", "inputTime", "inputTintColor",
                 "inputUseP3Space", "inputValues", "inputValuesTransparent", "inputWidth", "inputZeroFillEdges",
                 "inputZoom"]

func flat(_ value: Any) -> String {
    if let number = value as? NSNumber { return number.stringValue }
    if let string = value as? String { return string }
    if let value = value as? NSValue {
        let type = String(cString: value.objCType)
        if type.contains("CATransform3D") { return "\(value.caTransform3DValue)" }
        if type.contains("CGRect") { return "\(value.rectValue)" }
        if type.contains("CGPoint") { return "\(value.pointValue)" }
        if type.contains("CGSize") { return "\(value.sizeValue)" }
        if type.contains("CAColorMatrix") {
            var matrix = [Float](repeating: 0, count: 20)
            value.getValue(&matrix, size: MemoryLayout<Float>.size * 20)
            return "[" + matrix.map { String(format: "%.4f", $0) }.joined(separator: " ") + "]"
        }
        return "\(value)"
    }
    let object = value as AnyObject
    if CFGetTypeID(object) == CGColor.typeID {
        let colour = object as! CGColor
        let parts = colour.components ?? []
        let space: String = colour.colorSpace?.name.map { $0 as String } ?? "?"
        return "CGColor(" + parts.map { String(format: "%.4f", $0) }.joined(separator: ", ") + " space=" + space + ")"
    }
    if let array = value as? [Any] { return "[" + array.map(flat).joined(separator: ", ") + "]" }
    return "\(value)"
}

// The declared properties of a layer class (and its supers up to CALayer) whose type is a number, a struct or a
// string: read by name through KVC. Object properties are skipped (their getters may do work or assert).
func properties(of object: NSObject, pad: String) -> String {
    var out = ""
    var cls: AnyClass? = type(of: object)
    while let current = cls, current != CALayer.self, current != NSObject.self {
        var count: UInt32 = 0
        if let list = class_copyPropertyList(current, &count) {
            for index in 0..<Int(count) {
                let property = list[index]
                let name = String(cString: property_getName(property))
                let attributes = property_getAttributes(property).map { String(cString: $0) } ?? ""
                let simple = attributes.hasPrefix("Td") || attributes.hasPrefix("Tf") || attributes.hasPrefix("Ti") ||
                    attributes.hasPrefix("Tq") || attributes.hasPrefix("TB") || attributes.hasPrefix("Tc") ||
                    attributes.hasPrefix("TQ") || attributes.hasPrefix("TI") || attributes.hasPrefix("T{") ||
                    attributes.hasPrefix("T@\"NSString\"") || attributes.hasPrefix("T@\"NSNumber\"")
                guard simple, object.responds(to: NSSelectorFromString(name)), let value = object.value(forKey: name) else {
                    continue
                }
                out += "\(pad)\(name) = \(flat(value))\n"
            }
            free(list)
        }
        cls = class_getSuperclass(current)
    }
    return out
}

func filterLines(_ filter: Any, kind: String, pad: String) -> String {
    guard let object = filter as? NSObject, NSStringFromClass(type(of: object)).contains("Filter") else {
        return "\(pad)\(kind): \(filter)\n"
    }
    var out = "\(pad)\(kind): name=\(object.value(forKey: "name") ?? "-") type=\(object.value(forKey: "type") ?? "?")\n"
    for key in inputKeys {
        if let value = object.value(forKey: key) { out += "\(pad)  \(key) = \(flat(value))\n" }
    }
    return out
}

func dump(_ layer: CALayer, depth: Int, root: CALayer, into out: inout String) {
    let pad = String(repeating: "  ", count: depth)
    let cls = NSStringFromClass(type(of: layer))
    let frame = layer.convert(layer.bounds, to: root)
    out += "\(pad)\(cls) name=\(layer.name ?? "-") frame=\(frame) cornerRadius=\(layer.cornerRadius) "
        + "curve=\(layer.cornerCurve.rawValue) opacity=\(layer.opacity) hidden=\(layer.isHidden) "
        + "masks=\(layer.masksToBounds) scale=\(layer.contentsScale)\n"
    if let colour = layer.backgroundColor { out += "\(pad)  backgroundColor = \(flat(colour))\n" }
    if layer.borderWidth > 0, let colour = layer.borderColor {
        out += "\(pad)  border = \(layer.borderWidth) \(flat(colour))\n"
    }
    if layer.shadowOpacity > 0 {
        out += "\(pad)  shadow = opacity \(layer.shadowOpacity) radius \(layer.shadowRadius) offset \(layer.shadowOffset)"
            + " colour \(layer.shadowColor.map(flat) ?? "-")\n"
    }
    if let filter = layer.compositingFilter { out += filterLines(filter, kind: "compositingFilter", pad: pad + "  ") }
    for filter in layer.filters ?? [] { out += filterLines(filter, kind: "filter", pad: pad + "  ") }
    for filter in layer.backgroundFilters ?? [] { out += filterLines(filter, kind: "backgroundFilter", pad: pad + "  ") }
    if cls.contains("Backdrop") || cls.contains("SDF") || cls.contains("Glass") || cls.contains("Portal") ||
        cls.contains("Material") || cls.contains("Shape") {
        out += properties(of: layer, pad: pad + "  ")
    }
    if cls.contains("SDF") {
        for key in ["effect", "effects", "highlightEffect", "shadowEffect", "fillEffect"] {
            guard layer.responds(to: NSSelectorFromString(key)), let value = layer.value(forKey: key) else { continue }
            let objects: [Any] = (value as? [Any]) ?? [value]
            for object in objects {
                out += "\(pad)  \(key): \(type(of: object))\n"
                if let effect = object as? NSObject { out += properties(of: effect, pad: pad + "    ") }
            }
        }
    }
    if let mask = layer.mask {
        out += "\(pad)  mask:\n"
        dump(mask, depth: depth + 2, root: root, into: &out)
    }
    for sublayer in layer.sublayers ?? [] { dump(sublayer, depth: depth + 1, root: root, into: &out) }
}

final class Delegate: NSObject, NSApplicationDelegate, NSTableViewDataSource, NSTableViewDelegate {
    var windows: [(String, NSWindow)] = []
    let rows = ["Search", "Home", "New", "Radio", "Recently Added", "Artists", "Albums", "Songs"]
    let symbols = ["magnifyingglass", "house", "square.grid.2x2", "dot.radiowaves.left.and.right", "clock",
                   "music.mic", "square.stack", "music.note"]

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.appearance = NSAppearance(named: appearanceName == "dark" ? .darkAqua : .aqua)
        windows.append(("glass", makeGlassWindow()))
        windows.append(("sidebar", makeSidebarWindow()))
        for (_, window) in windows { window.makeKeyAndOrderFront(nil) }
        NSApp.activate(ignoringOtherApps: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { self.write() }
    }

    func makeGlassWindow() -> NSWindow {
        let window = NSWindow(contentRect: NSRect(x: 60, y: 80, width: 720, height: 520),
                              styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        window.title = "Glass"
        let pattern = PatternView(frame: NSRect(x: 0, y: 0, width: 720, height: 520))
        window.contentView = pattern
        if #available(macOS 26.0, *) {
            let regular = NSGlassEffectView(frame: NSRect(x: 40, y: 360, width: 300, height: 60))
            regular.cornerRadius = 30
            regular.identifier = NSUserInterfaceItemIdentifier("regular-capsule")
            pattern.addSubview(regular)

            let clear = NSGlassEffectView(frame: NSRect(x: 380, y: 360, width: 300, height: 60))
            clear.cornerRadius = 30
            clear.style = .clear
            clear.identifier = NSUserInterfaceItemIdentifier("clear-capsule")
            pattern.addSubview(clear)

            let panel = NSGlassEffectView(frame: NSRect(x: 40, y: 140, width: 300, height: 180))
            panel.cornerRadius = 16
            panel.identifier = NSUserInterfaceItemIdentifier("regular-panel")
            pattern.addSubview(panel)

            let tinted = NSGlassEffectView(frame: NSRect(x: 380, y: 140, width: 300, height: 180))
            tinted.cornerRadius = 16
            tinted.tintColor = NSColor.systemBlue.withAlphaComponent(0.5)
            tinted.identifier = NSUserInterfaceItemIdentifier("tinted-panel")
            pattern.addSubview(tinted)

            let button = NSButton(title: "Play", target: nil, action: nil)
            button.bezelStyle = .glass
            button.frame = NSRect(x: 40, y: 60, width: 120, height: 36)
            button.identifier = NSUserInterfaceItemIdentifier("glass-button")
            pattern.addSubview(button)
        }
        return window
    }

    func makeSidebarWindow() -> NSWindow {
        let window = NSWindow(contentRect: NSRect(x: 820, y: 80, width: 900, height: 560),
                              styleMask: [.titled, .closable, .resizable, .fullSizeContentView, .miniaturizable],
                              backing: .buffered, defer: false)
        window.title = "Sidebar"
        let split = NSSplitViewController()

        let table = NSTableView()
        table.style = .sourceList
        table.headerView = nil
        table.addTableColumn(NSTableColumn(identifier: NSUserInterfaceItemIdentifier("name")))
        table.dataSource = self
        table.delegate = self
        let scroll = NSScrollView()
        scroll.documentView = table
        scroll.drawsBackground = false
        let sidebarController = NSViewController()
        sidebarController.view = scroll
        let sidebar = NSSplitViewItem(sidebarWithViewController: sidebarController)
        sidebar.minimumThickness = 200
        split.addSplitViewItem(sidebar)

        let contentController = NSViewController()
        contentController.view = PatternView(frame: NSRect(x: 0, y: 0, width: 700, height: 560))
        split.addSplitViewItem(NSSplitViewItem(viewController: contentController))
        window.contentViewController = split

        let toolbar = NSToolbar(identifier: "reference")
        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
        window.toolbar = toolbar
        window.toolbarStyle = .unified
        table.reloadData()
        table.selectRowIndexes(IndexSet(integer: 1), byExtendingSelection: false)
        return window
    }

    func numberOfRows(in tableView: NSTableView) -> Int { rows.count }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let cell = NSTableCellView()
        let image = NSImageView(image: NSImage(systemSymbolName: symbols[row], accessibilityDescription: nil) ?? NSImage())
        let label = NSTextField(labelWithString: rows[row])
        cell.addSubview(image)
        cell.addSubview(label)
        cell.imageView = image
        cell.textField = label
        image.translatesAutoresizingMaskIntoConstraints = false
        label.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            image.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 2),
            image.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
            label.leadingAnchor.constraint(equalTo: image.trailingAnchor, constant: 6),
            label.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
        ])
        return cell
    }

    func write() {
        let workspace = NSWorkspace.shared
        var layers = "glassref on \(ProcessInfo.processInfo.operatingSystemVersionString), appearance \(appearanceName), "
            + "reduceTransparency \(workspace.accessibilityDisplayShouldReduceTransparency), "
            + "increaseContrast \(workspace.accessibilityDisplayShouldIncreaseContrast), "
            + "glassTint \(UserDefaults.standard.object(forKey: "NSGlassTintAmount") ?? "default"), "
            + "key \(NSApp.keyWindow?.title ?? "none")\n"
        var list = ""
        for (name, window) in windows {
            list += "\(name) \(window.windowNumber)\n"
            guard let frameView = window.contentView?.superview, let root = frameView.layer else { continue }
            layers += "\n=== window \(name) frame=\(window.frame) backing=\(window.backingScaleFactor)\n"
            dump(root, depth: 0, root: root, into: &layers)
            layers += "--- views\n"
            layers += views(frameView, depth: 0)
        }
        try? layers.write(to: outDir.appendingPathComponent("layers-\(appearanceName).txt"), atomically: true, encoding: .utf8)
        try? list.write(to: outDir.appendingPathComponent("windows-\(appearanceName).txt"), atomically: true, encoding: .utf8)
        print("glassref: wrote layers and windows for \(appearanceName)")
        let done = outDir.appendingPathComponent("done-\(appearanceName)").path
        var waited = 0.0
        Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { timer in
            waited += 0.5
            if FileManager.default.fileExists(atPath: done) || waited > 40 {
                timer.invalidate()
                NSApp.terminate(nil)
            }
        }
    }

    // The view tree with each view's class, identifier and frame in window coordinates.
    func views(_ view: NSView, depth: Int) -> String {
        let pad = String(repeating: "  ", count: depth)
        let frame = view.convert(view.bounds, to: nil)
        var out = "\(pad)\(NSStringFromClass(type(of: view))) id=\(view.identifier?.rawValue ?? "-") frame=\(frame)\n"
        for subview in view.subviews { out += views(subview, depth: depth + 1) }
        return out
    }
}

extension Delegate: NSToolbarDelegate {
    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.toggleSidebar, .sidebarTrackingSeparator, NSToolbarItem.Identifier("back"), .flexibleSpace,
         NSToolbarItem.Identifier("share"), NSToolbarItem.Identifier("more"), NSToolbarItem.Identifier("search")]
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        toolbarDefaultItemIdentifiers(toolbar)
    }

    func toolbar(_ toolbar: NSToolbar, itemForItemIdentifier identifier: NSToolbarItem.Identifier,
                 willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        switch identifier.rawValue {
        case "search":
            let item = NSSearchToolbarItem(itemIdentifier: identifier)
            item.searchField.placeholderString = "Find in Album"
            return item
        case "back", "share", "more":
            let symbol = ["back": "chevron.left", "share": "square.and.arrow.up", "more": "ellipsis"][identifier.rawValue]!
            let item = NSToolbarItem(itemIdentifier: identifier)
            item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: identifier.rawValue)
            item.label = identifier.rawValue
            item.isBordered = true
            return item
        default:
            return nil
        }
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.regular)
let delegate = Delegate()
app.delegate = delegate
app.run()
