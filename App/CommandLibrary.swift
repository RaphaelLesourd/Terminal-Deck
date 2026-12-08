import Foundation
import Observation

@MainActor
@Observable
final class CommandLibrary {
  private(set) var tiles: [CommandTile]
  private(set) var isSendingCommand = false
  var runError: TerminalHandoffError?

  private var runCounts: [String: Int]
  private let defaults: UserDefaults
  private let storageKey = "commandTiles"
  private let runCountsKey = "commandTileRunCounts"

  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
    runCounts = defaults.dictionary(forKey: runCountsKey) as? [String: Int] ?? [:]
    if let data = defaults.data(forKey: storageKey),
       let savedTiles = try? JSONDecoder().decode([CommandTile].self, from: data) {
      tiles = savedTiles
    } else {
      tiles = Self.starterTiles
    }
  }

  var quickRunTiles: [CommandTile] {
    let ranked = tiles.filter(\.hasCommands).sorted {
      runCounts[$0.id.uuidString, default: 0] > runCounts[$1.id.uuidString, default: 0]
    }
    return Array(ranked.prefix(5))
  }

  func run(
    _ tile: CommandTile,
    in terminal: TerminalApp
  ) async throws(TerminalHandoffError) {
    guard
      !isSendingCommand,
      tile.hasCommands
    else { return }

    isSendingCommand = true
    defer { isSendingCommand = false }
    try await terminal.run(tile)

    if contains(tile) {
      runCounts[tile.id.uuidString, default: 0] += 1
      defaults.set(runCounts, forKey: runCountsKey)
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
    if runCounts.removeValue(forKey: tile.id.uuidString) != nil {
      defaults.set(runCounts, forKey: runCountsKey)
    }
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
