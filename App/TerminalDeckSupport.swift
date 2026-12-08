import Foundation

enum TerminalDeckSupport {
  static let email = "birkyboy@icloud.com"
  static let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "Unknown"
  static let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "Unknown"

  static func emailDraft(terminalName: String) -> URL? {
    let body = [
      "Hi,",
      "",
      "How can we reproduce the issue?",
      "",
      "Terminal Deck version: \(version)",
      "Build: \(build)",
      "macOS version: \(ProcessInfo.processInfo.operatingSystemVersionString)",
      "Selected terminal: \(terminalName)"
    ].joined(separator: "\r\n")

    var components = URLComponents()
    components.scheme = "mailto"
    components.path = email
    components.queryItems = [
      URLQueryItem(name: "subject", value: "Terminal Deck Support"),
      URLQueryItem(name: "body", value: body)
    ]
    components.percentEncodedQuery = components.percentEncodedQuery?
      .replacingOccurrences(of: "+", with: "%2B")
    return components.url
  }
}
