@main struct Accept {
  static func main() {
    let policy = CapturePolicy(enabled: true, excludedDomains: ["private.example.com"])
    while let line = readLine() { print(policy.acceptedURL(line) ?? "-") }
  }
}
