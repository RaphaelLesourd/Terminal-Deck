import Foundation

struct T3CodeDestination: Codable {
  static let preferenceKey = "t3CodeDestination"

  var origin: URL
  var pane: T3CodePane?

  static func decode(_ data: Data?) -> Self? {
    guard let data else { return nil }
    return try? JSONDecoder().decode(Self.self, from: data)
  }

  mutating func selectPane(from panes: [T3CodePane]) {
    let selectedID = pane?.id
    pane = panes.first { $0.id == selectedID }
      ?? panes.first { !$0.hasRunningSubprocess }
      ?? panes.first
  }

  func save() throws {
    let data = try JSONEncoder().encode(self)
    UserDefaults.standard.set(data, forKey: Self.preferenceKey)
  }
}
