import Foundation

@main struct Engines {
  static func main() {
    while let path = readLine() {
      print(BrowserEngine.detect(bundleURL: URL(fileURLWithPath: path)).map { "\($0)" } ?? "-")
    }
  }
}
