import Foundation
import Testing

@testable import AttentionCore

@Test func recognizesChromiumPrivateWindowsInAnyLanguage() {
  let titles = PrivateWindowTitles(safariResources: [])
  func isPrivate(_ title: String) -> Bool {
    titles.isPrivate(title, engine: .chromium, browserName: "Google Chrome")
  }
  #expect(isPrivate("Example - Google Chrome (Incognito)"))
  #expect(isPrivate("Example - Google Chrome (anonym)"))
  #expect(isPrivate("Example - Google Chrome（シークレット モード）"))
  #expect(!isPrivate("Example - Google Chrome"))
  #expect(!isPrivate("Example - Google Chrome - Kuba (Work)"))
  #expect(!isPrivate("Review - Google Chrome (beta) - Google Chrome"))
  #expect(!isPrivate("What is private browsing? (Incognito)"))
}

@Test func recognizesSafariPrivateWindowsFromSystemTranslations() throws {
  let resources = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: resources) }
  let formats = [
    "pl": "%@, przeglądanie prywatne", "th": "ส่วนตัว%[tt]@", "ar": "\u{200F}%@، التصفح الخاص",
  ]
  for (language, format) in formats {
    let folder = resources.appendingPathComponent("\(language).lproj")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try PropertyListSerialization.data(
      fromPropertyList: ["%@, Private Browsing": format], format: .binary, options: 0
    ).write(to: folder.appendingPathComponent("Localizable.strings"))
  }
  try PropertyListSerialization.data(
    fromPropertyList: ["ja": ["%@, Private Browsing": "%@、プライベートブラウズ"]], format: .binary,
    options: 0
  ).write(to: resources.appendingPathComponent("Localizable.loctable"))

  let titles = PrivateWindowTitles(safariResources: [resources])
  func isPrivate(_ title: String) -> Bool {
    titles.isPrivate(title, engine: .webKit, browserName: "Safari")
  }
  #expect(isPrivate("Example, przeglądanie prywatne"))
  #expect(isPrivate("ส่วนตัวExample"))
  #expect(isPrivate("\u{200F}Example، التصفح الخاص"))
  #expect(isPrivate("Example、プライベートブラウズ"))
  #expect(isPrivate("Example, Private Browsing"))
  #expect(!isPrivate("Personal — Example"))
  #expect(!isPrivate("Private Browsing explained"))
}
