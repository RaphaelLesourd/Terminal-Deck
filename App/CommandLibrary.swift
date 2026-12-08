import Foundation
import Observation

@MainActor
@Observable
final class CommandLibrary {
  private(set) var tiles: [CommandTile]
  private let defaults: UserDefaults
  private let storageKey = "commandTiles"

  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
    if let data = defaults.data(forKey: storageKey),
       let savedTiles = try? JSONDecoder().decode([CommandTile].self, from: data) {
      tiles = savedTiles
    } else {
      tiles = Self.starterTiles
    }
  }

  func contains(_ tile: CommandTile) -> Bool {
    tiles.contains { $0.id == tile.id }
  }

  func save(_ tile: CommandTile) {
    var tile = tile
    tile.title = tile.title.trimmingCharacters(in: .whitespacesAndNewlines)
    tile.note = tile.note.trimmingCharacters(in: .whitespacesAndNewlines)
    guard tile.canSave else { return }

    if let index = tiles.firstIndex(where: { $0.id == tile.id }) {
      tiles[index] = tile
    } else {
      tiles.insert(tile, at: 0)
    }
    persist()
  }

  func duplicate(_ tile: CommandTile) {
    save(CommandTile(
      title: "\(tile.title) Copy",
      symbol: tile.symbol,
      customSymbol: tile.customSymbol,
      color: tile.color,
      customColor: tile.customColor,
      note: tile.note,
      commands: tile.commands
    ))
  }

  func delete(_ tile: CommandTile) {
    tiles.removeAll { $0.id == tile.id }
    persist()
  }

  private func persist() {
    if let data = try? JSONEncoder().encode(tiles) {
      defaults.set(data, forKey: storageKey)
    }
  }

  private static let starterTiles = [
    CommandTile(
      title: "Current Folder",
      symbol: .folder,
      color: .lagoon,
      note: "Print the working directory and list its files.",
      commands: "pwd\nls -lah"
    ),
    CommandTile(
      title: "System Version",
      symbol: .code,
      color: .iris,
      note: "Show the installed macOS version.",
      commands: "sw_vers"
    ),
    CommandTile(
      title: "Disk Space",
      symbol: .disk,
      color: .clay,
      note: "Check free space on the startup disk.",
      commands: "df -h /"
    )
  ]
}
