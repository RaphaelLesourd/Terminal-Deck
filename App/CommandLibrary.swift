import Foundation
import Observation

@MainActor
@Observable
final class CommandLibrary {
  private(set) var tiles: [CommandTile]
  private(set) var sectionNames: [String]
  private(set) var isSendingCommand = false
  var runError: TerminalHandoffError?

  private var favoriteOrder: [UUID]
  private var runCounts: [String: Int]
  private let defaults: UserDefaults?
  private let storageKey = "commandLibrary"
  private let runCountsKey = "commandTileRunCounts"

  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
    runCounts = defaults.dictionary(forKey: runCountsKey) as? [String: Int] ?? [:]
    let decoder = JSONDecoder()
    if
      let data = defaults.data(forKey: storageKey),
      let saved = try? decoder.decode(SavedLibrary.self, from: data)
    {
      tiles = saved.tiles
      sectionNames = saved.sectionNames
      favoriteOrder = saved.favoriteOrder
    } else {
      let legacyTiles = defaults.data(forKey: "commandTiles").flatMap {
        try? decoder.decode([CommandTile].self, from: $0)
      } ?? Self.starterTiles
      tiles = legacyTiles
      sectionNames = Set(legacyTiles.compactMap(\.sectionName)).sorted(by: Self.sectionComesBefore)
      favoriteOrder = legacyTiles.compactMap { tile in
        tile.favoriteSince.map { (id: tile.id, date: $0) }
      }
      .sorted { $0.date > $1.date }
      .map { $0.id }
    }
  }

  #if DEBUG
  init(screenshotCommands: [CommandTile]) {
    defaults = nil
    tiles = screenshotCommands
    sectionNames = Set(screenshotCommands.compactMap(\.sectionName)).sorted(by: Self.sectionComesBefore)
    favoriteOrder = []
    runCounts = [:]
  }
  #endif

  var quickRunTiles: [CommandTile] {
    let ranked = tiles.filter(\.hasCommands).sorted {
      runCounts[$0.id.uuidString, default: 0] > runCounts[$1.id.uuidString, default: 0]
    }
    return Array(ranked.prefix(5))
  }

  var favoriteTiles: [CommandTile] {
    let tilesByID = Dictionary(tiles.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    return favoriteOrder.compactMap { tilesByID[$0] }
  }

  func setFavorite(_ isFavorite: Bool, for tile: CommandTile) {
    guard
      let index = tiles.firstIndex(where: { $0.id == tile.id }),
      (tiles[index].favoriteSince != nil) != isFavorite
    else { return }

    tiles[index].favoriteSince = isFavorite ? .now : nil
    favoriteOrder.removeAll { $0 == tile.id }
    if isFavorite { favoriteOrder.insert(tile.id, at: 0) }
    persist()
  }

  @discardableResult
  func moveFavorite(_ id: UUID, to target: UUID) -> Bool {
    guard
      let previousIndex = favoriteOrder.firstIndex(of: id),
      let targetIndex = favoriteOrder.firstIndex(of: target),
      previousIndex != targetIndex
    else { return false }

    favoriteOrder.remove(at: previousIndex)
    favoriteOrder.insert(id, at: targetIndex)
    persist()
    return true
  }

  func availableSectionName(_ name: String, replacing previousName: String?) -> String? {
    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
    guard
      !trimmed.isEmpty,
      !sectionNames.contains(where: {
        $0 != previousName && $0.localizedCaseInsensitiveCompare(trimmed) == .orderedSame
      })
    else { return nil }
    return trimmed
  }

  func saveSection(_ name: String, replacing previousName: String?) -> String? {
    guard
      let name = availableSectionName(name, replacing: previousName),
      previousName.map(sectionNames.contains) ?? true
    else { return nil }

    if let previousName {
      sectionNames.removeAll { $0 == previousName }
      for index in tiles.indices where tiles[index].sectionName == previousName {
        tiles[index].sectionName = name
      }
    }
    sectionNames.append(name)
    sectionNames.sort(by: Self.sectionComesBefore)
    persist()
    return name
  }

  func deleteSection(_ name: String) {
    guard let sectionIndex = sectionNames.firstIndex(of: name) else { return }

    sectionNames.remove(at: sectionIndex)
    for index in tiles.indices where tiles[index].sectionName == name {
      tiles[index].sectionName = nil
    }
    persist()
  }

  @discardableResult
  func moveCommand(_ id: UUID, to name: String?) -> Bool {
    guard
      let index = tiles.firstIndex(where: { $0.id == id }),
      name.map(sectionNames.contains) ?? true,
      tiles[index].sectionName != name
    else { return false }

    tiles[index].sectionName = name
    if let name {
      let command = tiles.remove(at: index)
      let lastInSection = tiles.lastIndex { $0.sectionName == name }
      tiles.insert(command, at: lastInSection.map { $0 + 1 } ?? min(index, tiles.endIndex))
    }
    persist()
    return true
  }

  @discardableResult
  func reorderCommand(_ id: UUID, to target: UUID, inSection name: String?) -> Bool {
    guard
      let previousIndex = tiles.firstIndex(where: { $0.id == id }),
      let targetIndex = tiles.firstIndex(where: { $0.id == target }),
      previousIndex != targetIndex,
      name.map({ tiles[targetIndex].sectionName == $0 }) ?? true
    else { return false }

    var command = tiles.remove(at: previousIndex)
    if let name { command.sectionName = name }
    tiles.insert(command, at: targetIndex)
    persist()
    return true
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
      defaults?.set(runCounts, forKey: runCountsKey)
    }
  }

  func contains(_ tile: CommandTile) -> Bool {
    tiles.contains { $0.id == tile.id }
  }

  @discardableResult
  func save(_ tile: CommandTile, original: CommandTile? = nil) -> CommandTile? {
    var tile = tile
    tile.title = tile.title.trimmingCharacters(in: .whitespacesAndNewlines)
    tile.note = tile.note.trimmingCharacters(in: .whitespacesAndNewlines)
    guard tile.canSave else { return nil }

    let index = tiles.firstIndex(where: { $0.id == tile.id })
    if let index, let original, tile.sectionName == original.sectionName {
      tile.sectionName = tiles[index].sectionName
    }
    let sectionName = tile.sectionName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    if sectionName.isEmpty {
      tile.sectionName = nil
    } else {
      tile.sectionName = sectionNames.first {
        $0.localizedCaseInsensitiveCompare(sectionName) == .orderedSame
      } ?? sectionName
      if let name = tile.sectionName, !sectionNames.contains(name) {
        sectionNames.append(name)
        sectionNames.sort(by: Self.sectionComesBefore)
      }
    }

    if let index {
      tile.favoriteSince = tiles[index].favoriteSince
      tiles[index] = tile
    } else {
      tiles.insert(tile, at: 0)
    }
    persist()
    return tile
  }

  func duplicate(_ tile: CommandTile) {
    save(CommandTile(
      title: "\(tile.title) Copy",
      symbol: tile.symbol,
      customSymbol: tile.customSymbol,
      color: tile.color,
      customColor: tile.customColor,
      note: tile.note,
      commands: tile.commands,
      sectionName: tile.sectionName
    ))
  }

  func delete(_ tile: CommandTile) {
    tiles.removeAll { $0.id == tile.id }
    favoriteOrder.removeAll { $0 == tile.id }
    if runCounts.removeValue(forKey: tile.id.uuidString) != nil {
      defaults?.set(runCounts, forKey: runCountsKey)
    }
    persist()
  }

  private func persist() {
    guard let defaults else { return }
    let saved = SavedLibrary(tiles: tiles, sectionNames: sectionNames, favoriteOrder: favoriteOrder)
    if let data = try? JSONEncoder().encode(saved) {
      defaults.set(data, forKey: storageKey)
    }
  }

  private nonisolated static func sectionComesBefore(_ left: String, _ right: String) -> Bool {
    left.localizedStandardCompare(right) == .orderedAscending
  }

  private struct SavedLibrary: Codable {
    var tiles: [CommandTile]
    var sectionNames: [String]
    var favoriteOrder: [UUID]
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
