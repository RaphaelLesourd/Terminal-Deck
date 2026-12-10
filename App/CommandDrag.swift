import CoreTransferable
import Foundation
import UniformTypeIdentifiers

struct CommandDrag: Transferable {
  let id: UUID
  private var command: String

  init(tile: CommandTile) {
    id = tile.id
    command = tile.hasCommands ? tile.commands : ""
    while command.last?.isNewline == true {
      command.removeLast()
    }
  }

  private init(id: UUID) {
    self.id = id
    command = ""
  }

  static var transferRepresentation: some TransferRepresentation {
    DataRepresentation(contentType: .commandTile) { drag in
      Data(drag.id.uuidString.utf8)
    } importing: { data in
      guard
        let payload = String(data: data, encoding: .utf8),
        let id = UUID(uuidString: payload)
      else { throw CocoaError(.coderReadCorrupt) }
      return CommandDrag(id: id)
    }
    .visibility(.ownProcess)

    ProxyRepresentation(exporting: \.command)
      .exportingCondition { !$0.command.isEmpty }
  }
}

private extension UTType {
  static let commandTile = UTType(exportedAs: "com.birkyboy.terminal-deck.command-tile", conformingTo: .data)
}
