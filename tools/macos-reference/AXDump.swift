// axdump: reads and drives another app through the Accessibility API, to measure the layout of macOS's Music app.
//
//   axdump tree   <bundle> <out.json>     every window's elements: role, names, texts, frame, font of each text
//   axdump press  <bundle> <regex>        presses the first element whose title, description, identifier or value matches
//   axdump select <bundle> <regex>        selects the first row or cell holding a matching text (sidebar entries, songs)
//   axdump search <bundle> <text>         types into the first search field and confirms
//   axdump frame  <bundle> x y w h        moves and sizes the app's main window
//   axdump winid  <bundle>                the window number of the app's largest window, for `screencapture -l`
//   axdump texts  <bundle>                the titles and descriptions of every element, one per line, to find names
//
// Exit status 0 on success, 1 when the app, the element or the window is missing.

import ApplicationServices
import Cocoa

func appElement(_ bundle: String) -> (AXUIElement, pid_t)? {
    guard let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundle).first else { return nil }
    return (AXUIElementCreateApplication(running.processIdentifier), running.processIdentifier)
}

func attribute(_ element: AXUIElement, _ name: String) -> AnyObject? {
    var value: AnyObject?
    return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
}

func text(_ element: AXUIElement, _ name: String) -> String? {
    guard let value = attribute(element, name) else { return nil }
    if let string = value as? String { return string }
    if let number = value as? NSNumber { return number.stringValue }
    return nil
}

func point(_ element: AXUIElement, _ name: String) -> CGPoint? {
    guard let value = attribute(element, name), CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
    var result = CGPoint.zero
    return AXValueGetValue(value as! AXValue, .cgPoint, &result) ? result : nil
}

func size(_ element: AXUIElement, _ name: String) -> CGSize? {
    guard let value = attribute(element, name), CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
    var result = CGSize.zero
    return AXValueGetValue(value as! AXValue, .cgSize, &result) ? result : nil
}

func children(_ element: AXUIElement) -> [AXUIElement] {
    (attribute(element, kAXChildrenAttribute as String) as? [AXUIElement]) ?? []
}

func actions(_ element: AXUIElement) -> [String] {
    var names: CFArray?
    guard AXUIElementCopyActionNames(element, &names) == .success else { return [] }
    return (names as? [String]) ?? []
}

func windows(_ app: AXUIElement) -> [AXUIElement] {
    (attribute(app, kAXWindowsAttribute as String) as? [AXUIElement]) ?? []
}

// A CGColor as "#RRGGBBAA" in sRGB, or its description when it converts to nothing.
func colourText(_ value: AnyObject) -> String {
    guard CFGetTypeID(value) == CGColor.typeID else { return "\(value)" }
    let colour = value as! CGColor
    guard let srgb = CGColorSpace(name: CGColorSpace.sRGB),
          let converted = colour.converted(to: srgb, intent: .defaultIntent, options: nil),
          let parts = converted.components, parts.count >= 3 else { return "\(colour)" }
    let alpha = parts.count >= 4 ? parts[3] : 1
    return String(format: "#%02X%02X%02X%02X", Int(round(parts[0] * 255)), Int(round(parts[1] * 255)),
                  Int(round(parts[2] * 255)), Int(round(alpha * 255)))
}

// The font and colour of a text's first character, as the app reports them.
func textStyle(_ element: AXUIElement) -> [String: Any]? {
    guard let count = attribute(element, kAXNumberOfCharactersAttribute as String) as? NSNumber, count.intValue > 0 else {
        return nil
    }
    var range = CFRange(location: 0, length: 1)
    guard let rangeValue = AXValueCreate(.cfRange, &range) else { return nil }
    var out: AnyObject?
    guard AXUIElementCopyParameterizedAttributeValue(element, kAXAttributedStringForRangeParameterizedAttribute as CFString,
                                                     rangeValue, &out) == .success,
          let attributed = out as? NSAttributedString, attributed.length > 0 else { return nil }
    var style: [String: Any] = [:]
    for (key, value) in attributed.attributes(at: 0, effectiveRange: nil) {
        switch key.rawValue {
        case "AXFont":
            if let font = value as? [String: Any] { style["font"] = font }
        case "AXForegroundColor", "AXBackgroundColor":
            style[key.rawValue] = colourText(value as AnyObject)
        default:
            break
        }
    }
    return style.isEmpty ? nil : style
}

func describe(_ element: AXUIElement, depth: Int) -> [String: Any] {
    var node: [String: Any] = [:]
    for key in ["AXRole", "AXSubrole", "AXRoleDescription", "AXIdentifier", "AXTitle", "AXDescription", "AXHelp",
                "AXLabel", "AXPlaceholderValue"] {
        if let value = text(element, key), !value.isEmpty { node[key] = value }
    }
    if let value = attribute(element, kAXValueAttribute as String) {
        if let string = value as? String { node["AXValue"] = String(string.prefix(160)) }
        else if let number = value as? NSNumber { node["AXValue"] = number }
    }
    if let point = point(element, kAXPositionAttribute as String) {
        node["x"] = point.x
        node["y"] = point.y
    }
    if let size = size(element, kAXSizeAttribute as String) {
        node["w"] = size.width
        node["h"] = size.height
    }
    for key in ["AXSelected", "AXEnabled", "AXFocused", "AXExpanded", "AXDisclosing", "AXHidden"] {
        if let flag = attribute(element, key) as? NSNumber { node[key] = flag.boolValue }
    }
    let names = actions(element)
    if !names.isEmpty { node["actions"] = names }
    if let style = textStyle(element) { node["style"] = style }
    if depth < 60 {
        let kids = children(element).map { describe($0, depth: depth + 1) }
        if !kids.isEmpty { node["children"] = kids }
    }
    return node
}

// Every element under the app's windows, depth first.
func walk(_ app: AXUIElement, _ visit: (AXUIElement) -> Bool) -> Bool {
    func go(_ element: AXUIElement, _ depth: Int) -> Bool {
        if visit(element) { return true }
        guard depth < 60 else { return false }
        for child in children(element) where go(child, depth + 1) { return true }
        return false
    }
    for window in windows(app) where go(window, 0) { return true }
    return false
}

func names(of element: AXUIElement) -> [String] {
    var found: [String] = []
    for key in ["AXTitle", "AXDescription", "AXIdentifier", "AXLabel"] {
        if let value = text(element, key), !value.isEmpty { found.append(value) }
    }
    if let value = attribute(element, kAXValueAttribute as String) as? String, !value.isEmpty { found.append(value) }
    return found
}

func matches(_ element: AXUIElement, _ pattern: NSRegularExpression) -> Bool {
    names(of: element).contains { pattern.firstMatch(in: $0, range: NSRange($0.startIndex..., in: $0)) != nil }
}

func holdsMatch(_ element: AXUIElement, _ pattern: NSRegularExpression, depth: Int = 0) -> Bool {
    if matches(element, pattern) { return true }
    guard depth < 6 else { return false }
    return children(element).contains { holdsMatch($0, pattern, depth: depth + 1) }
}

func fail(_ message: String) -> Never {
    FileHandle.standardError.write((message + "\n").data(using: .utf8)!)
    exit(1)
}

let args = CommandLine.arguments
guard args.count >= 3 else { fail("usage: axdump tree|press|select|search|frame|winid|texts <bundle> ...") }
guard AXIsProcessTrusted() else { fail("no Accessibility permission for this process") }
let command = args[1]
guard let (app, pid) = appElement(args[2]) else { fail("app not running: \(args[2])") }

switch command {
case "tree":
    guard args.count >= 4 else { fail("usage: axdump tree <bundle> <out.json>") }
    let tree: [String: Any] = ["windows": windows(app).map { describe($0, depth: 0) }]
    let data = try JSONSerialization.data(withJSONObject: tree, options: [.prettyPrinted, .sortedKeys])
    try data.write(to: URL(fileURLWithPath: args[3]))
    print("tree: \(windows(app).count) window(s)")

case "press":
    guard args.count >= 4, let pattern = try? NSRegularExpression(pattern: args[3], options: [.caseInsensitive]) else {
        fail("usage: axdump press <bundle> <regex>")
    }
    let pressed = walk(app) { element in
        guard actions(element).contains(kAXPressAction as String), matches(element, pattern) else { return false }
        return AXUIElementPerformAction(element, kAXPressAction as CFString) == .success
    }
    if !pressed { fail("nothing to press for \(args[3])") }
    print("pressed \(args[3])")

case "select":
    guard args.count >= 4, let pattern = try? NSRegularExpression(pattern: args[3], options: [.caseInsensitive]) else {
        fail("usage: axdump select <bundle> <regex>")
    }
    let selected = walk(app) { element in
        let role = text(element, "AXRole") ?? ""
        guard role == "AXRow" || role == "AXCell" || role == "AXOutlineRow", holdsMatch(element, pattern) else { return false }
        return AXUIElementSetAttributeValue(element, kAXSelectedAttribute as CFString, kCFBooleanTrue) == .success
    }
    if !selected { fail("no row for \(args[3])") }
    print("selected \(args[3])")

case "search":
    guard args.count >= 4 else { fail("usage: axdump search <bundle> <text>") }
    let typed = walk(app) { element in
        guard text(element, "AXSubrole") == "AXSearchField" || text(element, "AXRole") == "AXSearchField" else { return false }
        AXUIElementSetAttributeValue(element, kAXFocusedAttribute as CFString, kCFBooleanTrue)
        guard AXUIElementSetAttributeValue(element, kAXValueAttribute as CFString, args[3] as CFString) == .success else {
            return false
        }
        AXUIElementPerformAction(element, kAXConfirmAction as CFString)
        return true
    }
    if !typed { fail("no search field") }
    print("searched")

case "frame":
    guard args.count >= 7, let x = Double(args[3]), let y = Double(args[4]), let w = Double(args[5]),
          let h = Double(args[6]) else { fail("usage: axdump frame <bundle> x y w h") }
    guard let window = (attribute(app, kAXMainWindowAttribute as String) as! AXUIElement?) ?? windows(app).first else {
        fail("no window")
    }
    var origin = CGPoint(x: x, y: y)
    var wanted = CGSize(width: w, height: h)
    AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, AXValueCreate(.cgPoint, &origin)!)
    AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, AXValueCreate(.cgSize, &wanted)!)
    let now = size(window, kAXSizeAttribute as String) ?? .zero
    print("frame: \(Int(now.width))x\(Int(now.height))")

case "winid":
    let list = (CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]) ?? []
    let own = list.filter { ($0[kCGWindowOwnerPID as String] as? pid_t) == pid && ($0[kCGWindowLayer as String] as? Int) == 0 }
    func area(_ info: [String: Any]) -> Double {
        let bounds = info[kCGWindowBounds as String] as? [String: Double] ?? [:]
        return (bounds["Width"] ?? 0) * (bounds["Height"] ?? 0)
    }
    guard let largest = own.max(by: { area($0) < area($1) }), let number = largest[kCGWindowNumber as String] else {
        fail("no window on screen")
    }
    print(number)

case "texts":
    _ = walk(app) { element in
        let found = names(of: element)
        if !found.isEmpty { print("\(text(element, "AXRole") ?? "?"): \(found.joined(separator: " | "))") }
        return false
    }

default:
    fail("unknown command \(command)")
}
