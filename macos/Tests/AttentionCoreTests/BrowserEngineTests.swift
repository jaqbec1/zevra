import Foundation
import Testing

@testable import AttentionCore

private func makeApp(
  schemes: [String] = ["http", "https"], files: [String] = [], linking library: String? = nil,
  universal: Bool = false
) throws -> URL {
  let app = FileManager.default.temporaryDirectory
    .appendingPathComponent("\(UUID().uuidString).app")
  let contents = app.appendingPathComponent("Contents")
  func write(_ data: Data, to path: String) throws {
    let url = contents.appendingPathComponent(path)
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try data.write(to: url)
  }
  let info: [String: Any] = [
    "CFBundleExecutable": "Browser", "CFBundleURLTypes": [["CFBundleURLSchemes": schemes]],
  ]
  try write(
    PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0),
    to: "Info.plist")
  for file in files { try write(Data(), to: "Frameworks/" + file) }

  let commands = Data((library ?? "/usr/lib/libSystem.B.dylib").utf8)
  var executable = Data()
  if universal {
    executable += [0xCA, 0xFE, 0xBA, 0xBE, 0, 0, 0, 1]
    executable += [UInt8](repeating: 0, count: 8) + [0, 0, 0, 64]
    executable += [UInt8](repeating: 0, count: 64 - executable.count)
  }
  executable += [0xCF, 0xFA, 0xED, 0xFE] + [UInt8](repeating: 0, count: 16)
  executable += [UInt8(commands.count), 0, 0, 0] + [UInt8](repeating: 0, count: 8)
  executable += commands
  try write(executable, to: "MacOS/Browser")
  return app
}

private let webKit = "/System/Library/Frameworks/WebKit.framework/Versions/A/WebKit"

@Test func detectsUnknownBrowsersByEngine() throws {
  let chromium = try makeApp(
    files: ["Any Name.framework/Versions/1.2.3/Resources/chrome_100_percent.pak"], linking: webKit)
  let webKitApp = try makeApp(linking: webKit)
  let universal = try makeApp(linking: webKit, universal: true)
  let safari = try makeApp(
    linking: "/System/Library/PrivateFrameworks/Safari.framework/Versions/A/Safari")
  defer {
    for app in [chromium, webKitApp, universal, safari] {
      try? FileManager.default.removeItem(at: app)
    }
  }
  #expect(BrowserEngine.detect(bundleURL: chromium) == .chromium)
  #expect(BrowserEngine.detect(bundleURL: webKitApp) == .webKit)
  #expect(BrowserEngine.detect(bundleURL: universal) == .webKit)
  #expect(BrowserEngine.detect(bundleURL: safari) == .webKit)
}

@Test func ignoresAppsThatAreNotChromiumOrWebKitBrowsers() throws {
  let electron = try makeApp(
    files: ["Electron Framework.framework/Versions/A/Resources/resources.pak"], linking: webKit)
  let embedded = try makeApp(schemes: ["example"], linking: webKit)
  let otherEngine = try makeApp()
  defer {
    for app in [electron, embedded, otherEngine] { try? FileManager.default.removeItem(at: app) }
  }
  #expect(BrowserEngine.detect(bundleURL: electron) == nil)
  #expect(BrowserEngine.detect(bundleURL: embedded) == nil)
  #expect(BrowserEngine.detect(bundleURL: otherEngine) == nil)
  #expect(BrowserEngine.detect(bundleURL: URL(fileURLWithPath: "/nonexistent.app")) == nil)
}
