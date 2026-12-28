import Foundation

public enum BrowserEngine: Equatable, Sendable {
  case chromium
  case webKit

  /// Identifies a browser from its bundle instead of a list of known products.
  /// The app must offer to open web links and ship Chromium or link WebKit.
  /// Electron apps are excluded: they show their own interface, not browsed pages.
  public static func detect(bundleURL: URL) -> BrowserEngine? {
    let contents = bundleURL.appendingPathComponent("Contents")
    guard
      let data = try? Data(contentsOf: contents.appendingPathComponent("Info.plist")),
      let info = try? PropertyListSerialization.propertyList(from: data, format: nil)
        as? [String: Any],
      opensWebLinks(info)
    else { return nil }

    let frameworks = directories(in: contents.appendingPathComponent("Frameworks"))
      .filter { $0.pathExtension == "framework" }
    if frameworks.contains(where: { $0.lastPathComponent == "Electron Framework.framework" }) {
      return nil
    }
    if frameworks.contains(where: containsChromiumResources) { return .chromium }

    guard let executable = info["CFBundleExecutable"] as? String,
      linksWebKit(contents.appendingPathComponent("MacOS").appendingPathComponent(executable))
    else { return nil }
    return .webKit
  }

  private static func opensWebLinks(_ info: [String: Any]) -> Bool {
    let types = info["CFBundleURLTypes"] as? [[String: Any]] ?? []
    let schemes = types.flatMap { $0["CFBundleURLSchemes"] as? [String] ?? [] }
      .map { $0.lowercased() }
    return Set(schemes).isSuperset(of: ["http", "https"])
  }

  private static func directories(in url: URL) -> [URL] {
    (try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)) ?? []
  }

  private static func containsChromiumResources(_ framework: URL) -> Bool {
    let versions = directories(in: framework.appendingPathComponent("Versions"))
    return ([framework] + versions).contains { root in
      directories(in: root.appendingPathComponent("Resources"))
        .contains { $0.pathExtension == "pak" }
    }
  }

  /// Reads only the Mach-O load commands of the first architecture.
  private static func linksWebKit(_ executable: URL) -> Bool {
    guard let file = try? FileHandle(forReadingFrom: executable) else { return false }
    defer { try? file.close() }

    func read(at offset: UInt64, count: Int) -> Data? {
      guard (try? file.seek(toOffset: offset)) != nil,
        let data = try? file.read(upToCount: count), data.count == count
      else { return nil }
      return data
    }
    func bigEndian(_ bytes: Data) -> UInt64 { bytes.reduce(0) { $0 << 8 | UInt64($1) } }

    guard let magic = read(at: 0, count: 4) else { return false }
    var start: UInt64 = 0
    // Universal headers are big-endian; the first slice offset follows two CPU fields.
    switch bigEndian(magic) {
    case 0xCAFE_BABE:
      guard let offset = read(at: 16, count: 4) else { return false }
      start = bigEndian(offset)
    case 0xCAFE_BABF:
      guard let offset = read(at: 16, count: 8) else { return false }
      start = bigEndian(offset)
    default: break
    }
    guard let header = read(at: start, count: 32),
      Array(header.prefix(4)) == [0xCF, 0xFA, 0xED, 0xFE]
    else { return false }
    let size = Int(bigEndian(Data(header[20..<24].reversed())))
    guard size <= 1 << 20, let commands = read(at: start + 32, count: size) else { return false }
    // Safari reaches WebKit through its own Safari.framework.
    return ["/WebKit.framework/", "/Safari.framework/"].contains {
      commands.range(of: Data($0.utf8)) != nil
    }
  }
}
