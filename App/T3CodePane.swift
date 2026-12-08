import Foundation

struct T3CodePane: Codable, Identifiable {
  struct ID: Codable, Hashable {
    var threadID: String
    var terminalID: String
  }

  var threadId: String
  var terminalId: String
  var cwd: String
  var label: String
  var status: String
  var pid: Int?
  var hasRunningSubprocess: Bool

  var id: ID { ID(threadID: threadId, terminalID: terminalId) }

  var title: String {
    let terminalLabel = label.isEmpty ? terminalId : label
    return "\(terminalLabel) — \(cwd) [\(threadId.prefix(8))]"
  }
}
