import AppKit
import ApplicationServices
import AttentionCore

@MainActor
final class BrowserReader {
  enum Result {
    case page(PageIdentity, browser: String)
    case unavailable(String)
  }

  private enum Lookup {
    case found(url: String, element: AXUIElement)
    case missing
    case ambiguous
    case incomplete
  }

  private var engines: [URL: BrowserEngine?] = [:]
  private let privateTitles = PrivateWindowTitles()

  func read(policy: CapturePolicy) -> Result {
    guard AXIsProcessTrusted() else { return .unavailable("Accessibility permission needed") }
    guard let app = NSWorkspace.shared.frontmostApplication, let engine = engine(of: app) else {
      return .unavailable("Waiting for a Chromium or WebKit browser")
    }
    let name = app.localizedName ?? "Browser"
    let root = AXUIElementCreateApplication(app.processIdentifier)
    guard let window = element(root, kAXFocusedWindowAttribute),
      value(window, kAXMinimizedAttribute) as? Bool != true
    else {
      return .unavailable("No active \(name) window")
    }
    // Checked before the URL is read. A window that cannot be checked is skipped.
    guard let windowTitle = value(window, kAXTitleAttribute) as? String,
      let children = value(window, kAXChildrenAttribute) as? [AXUIElement]
    else {
      return .unavailable("\(name) window could not be checked")
    }
    guard let labeledIncognito = hasIncognitoLabel(children) else {
      return .unavailable("\(name) window could not be checked")
    }
    guard !labeledIncognito,
      !privateTitles.isPrivate(windowTitle, engine: engine, browserName: name)
    else {
      return .unavailable("Private window · not recorded")
    }
    let document: (url: String, element: AXUIElement)
    switch activeDocument(in: window, children: children) {
    case .found(let url, let element): document = (url, element)
    case .missing: return .unavailable("No web page found in \(name)")
    case .ambiguous: return .unavailable("\(name) shows more than one page")
    case .incomplete: return .unavailable("\(name) document lookup incomplete")
    }
    guard let url = policy.acceptedURL(document.url) else {
      return .unavailable("Page excluded by your rules")
    }
    // Policy is evaluated before reading or retaining the document title.
    var title = value(document.element, kAXTitleAttribute) as? String ?? ""
    if title.isEmpty {  // Safari titles only the window.
      title = windowTitle
    }
    // Chromium window titles end with the browser name and sometimes a profile name.
    if let suffix = title.range(of: " - \(name)", options: .backwards) {
      title = String(title[..<suffix.lowerBound])
    }
    guard NSWorkspace.shared.frontmostApplication?.processIdentifier == app.processIdentifier else {
      return .unavailable("Active application changed")
    }
    return .page(PageIdentity(url: url, title: String(title.prefix(512))), browser: name)
  }

  private func engine(of app: NSRunningApplication) -> BrowserEngine? {
    guard let bundle = app.bundleURL else { return nil }
    if let known = engines[bundle] { return known }
    let engine = BrowserEngine.detect(bundleURL: bundle)
    engines.updateValue(engine, forKey: bundle)
    return engine
  }

  /// Ardia leaves the mode out of the window title and labels its sidebar instead.
  /// Returns nil when a read fails, because the label may be the part that was missed.
  private func hasIncognitoLabel(_ children: [AXUIElement]) -> Bool? {
    do {
      for child in children where try checkedValue(child, kAXRoleAttribute) == kAXGroupRole {
        let nested: [AXUIElement] = try checkedValue(child, kAXChildrenAttribute) ?? []
        for element in nested where try checkedValue(element, kAXRoleAttribute) == kAXGroupRole {
          if try checkedValue(element, kAXTitleAttribute) == "Incognito" { return true }
        }
      }
      return false
    } catch {
      return nil
    }
  }

  private struct ReadFailure: Error {}

  /// Separates an absent attribute (nil) from a timeout or another failed read (throws).
  private func checkedValue<T>(_ element: AXUIElement, _ attribute: String) throws -> T? {
    AXUIElementSetMessagingTimeout(element, 0.04)
    var result: CFTypeRef?
    switch AXUIElementCopyAttributeValue(element, attribute as CFString, &result) {
    case .success: return result as? T
    case .noValue, .attributeUnsupported: return nil
    default: throw ReadFailure()
    }
  }

  private func activeDocument(in window: AXUIElement, children: [AXUIElement]) -> Lookup {
    // Arc and Safari keep page content in split groups. Starting there avoids
    // spending the budget on Arc's sidebar tabs and spaces.
    let splitGroups = children.filter {
      value($0, kAXRoleAttribute) as? String == kAXSplitGroupRole
    }
    guard splitGroups.isEmpty else {
      let lookup = webArea(in: splitGroups)
      if case .missing = lookup { return windowDocument(window) ?? .missing }
      return lookup
    }
    // Chrome hides its web areas until assistive technology is detected, but
    // publishes the active tab's URL on the window itself.
    return windowDocument(window) ?? webArea(in: children)
  }

  private func windowDocument(_ window: AXUIElement) -> Lookup? {
    // Terminals and editors publish file URLs here.
    guard let url = urlString(value(window, kAXDocumentAttribute)),
      ["http", "https"].contains(URLComponents(string: url)?.scheme?.lowercased() ?? "")
    else { return nil }
    return .found(url: url, element: window)
  }

  /// Reads only document identities, never arbitrary text fields or the page body.
  /// A split view or an incomplete accessibility tree is deliberately not attributed.
  private func webArea(in roots: [AXUIElement]) -> Lookup {
    let limit = 600
    let deadline = ProcessInfo.processInfo.systemUptime + 0.4
    var queue: [(AXUIElement, Int)] = roots.map { ($0, 0) }
    var cursor = 0
    var documents: [(url: String, element: AXUIElement)] = []
    while cursor < queue.count {
      guard ProcessInfo.processInfo.systemUptime < deadline else { return .incomplete }
      let (node, depth) = queue[cursor]
      cursor += 1
      if value(node, "AXHidden") as? Bool == true { continue }
      let role = value(node, kAXRoleAttribute) as? String
      if role == kAXToolbarRole { continue }
      if role == "AXWebArea" {
        if let url = urlString(value(node, kAXURLAttribute)) {
          documents.append((url, node))
        }
        continue  // Never traverse article text, links, or form fields.
      }
      guard depth < 10 else { return .incomplete }
      if let children = value(node, kAXChildrenAttribute) as? [AXUIElement] {
        guard queue.count + children.count <= limit else { return .incomplete }
        queue.append(contentsOf: children.map { ($0, depth + 1) })
      }
    }
    guard let document = documents.first else { return .missing }
    return documents.count == 1
      ? .found(url: document.url, element: document.element) : .ambiguous
  }

  private func value(_ element: AXUIElement, _ attribute: String) -> CFTypeRef? {
    AXUIElementSetMessagingTimeout(element, 0.04)
    var result: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, attribute as CFString, &result) == .success else {
      return nil
    }
    return result
  }

  private func element(_ root: AXUIElement, _ attribute: String) -> AXUIElement? {
    guard let result = value(root, attribute), CFGetTypeID(result) == AXUIElementGetTypeID() else {
      return nil
    }
    return unsafeDowncast(result, to: AXUIElement.self)
  }

  private func urlString(_ value: CFTypeRef?) -> String? {
    if let url = value as? URL { return url.absoluteString }
    return value as? String
  }
}
