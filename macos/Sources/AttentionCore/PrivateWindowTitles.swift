import Foundation

/// Recognizes private windows from their titles, in any interface language.
public struct PrivateWindowTitles: Sendable {
  private static let safariKey = "%@, Private Browsing"
  private let safariFormats: [(prefix: String, suffix: String)]

  /// Safari's own translations are read from the system instead of being copied here.
  public init(
    safariResources: [URL] = [
      "/System/Library/PrivateFrameworks/Safari.framework/Resources",
      "/System/Cryptexes/App/System/Library/PrivateFrameworks/Safari.framework/Resources",
    ].map { URL(fileURLWithPath: $0) }
  ) {
    var formats: Set<String> = [Self.safariKey]
    for resources in safariResources {
      let entries =
        (try? FileManager.default.contentsOfDirectory(
          at: resources.resolvingSymlinksInPath(), includingPropertiesForKeys: nil)) ?? []
      for entry in entries where entry.pathExtension == "lproj" {
        let table = Self.table(entry.appendingPathComponent("Localizable.strings"))
        if let format = table[Self.safariKey] as? String { formats.insert(format) }
      }
      let combined = Self.table(resources.appendingPathComponent("Localizable.loctable"))
      for case let table as [String: Any] in combined.values {
        if let format = table[Self.safariKey] as? String { formats.insert(format) }
      }
    }
    safariFormats = formats.compactMap { format in
      let format = Self.withoutInvisibleMarks(format)
      // Some languages use an annotated placeholder such as %[tt]@.
      guard let title = format.range(of: #"%(\[[^\]]*\])?@"#, options: .regularExpression)
      else { return nil }
      let prefix = String(format[..<title.lowerBound])
      let suffix = String(format[title.upperBound...])
      return prefix.isEmpty && suffix.isEmpty ? nil : (prefix, suffix)
    }
  }

  public func isPrivate(_ title: String, engine: BrowserEngine, browserName: String) -> Bool {
    let title = Self.withoutInvisibleMarks(title)
    switch engine {
    case .chromium:
      // "Page - Google Chrome (Incognito)". The word is translated, the brackets are not;
      // East Asian languages use full-width ones. Profile names follow a dash instead.
      guard let name = title.range(of: " - " + browserName, options: .backwards) else {
        return false
      }
      let mode = title[name.upperBound...].drop(while: \.isWhitespace)
      return mode.hasPrefix("(") || mode.hasPrefix("（")
    case .webKit:
      return safariFormats.contains { title.hasPrefix($0.prefix) && title.hasSuffix($0.suffix) }
    }
  }

  private static func table(_ url: URL) -> [String: Any] {
    guard let data = try? Data(contentsOf: url) else { return [:] }
    return (try? PropertyListSerialization.propertyList(from: data, format: nil))
      as? [String: Any] ?? [:]
  }

  private static func withoutInvisibleMarks(_ text: String) -> String {
    String(
      String.UnicodeScalarView(
        text.unicodeScalars.filter { $0.properties.generalCategory != .format }))
  }
}
