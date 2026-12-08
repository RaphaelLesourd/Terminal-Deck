import Foundation

struct CommandTile: Codable, Identifiable {
  let id: UUID
  var title: String
  var symbol: TileSymbol
  var customSymbol: String?
  var color: TileColor
  var customColor: DeckColor?
  var note: String
  var commands: String
  var sectionName: String?
  var favoriteSince: Date?

  init(
    id: UUID = UUID(),
    title: String = "",
    symbol: TileSymbol = .code,
    customSymbol: String? = nil,
    color: TileColor = .lagoon,
    customColor: DeckColor? = nil,
    note: String = "",
    commands: String = "",
    sectionName: String? = nil
  ) {
    self.id = id
    self.title = title
    self.symbol = symbol
    self.customSymbol = customSymbol
    self.color = color
    self.customColor = customColor
    self.note = note
    self.commands = commands
    self.sectionName = sectionName
  }

  var displayColor: DeckColor { customColor ?? color.rgb }
  var symbolName: String { customSymbol ?? symbol.glyph }

  var hasCommands: Bool {
    !commands.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
  }

  var commandPreview: String? {
    commands.split(whereSeparator: \.isNewline)
      .lazy
      .map { $0.trimmingCharacters(in: .whitespaces) }
      .first { !$0.isEmpty && !$0.hasPrefix("#") }
  }

  var canSave: Bool {
    !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      && (hasCommands || !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
  }

  func matches(_ search: String) -> Bool {
    search.isEmpty || [title, note, commands, sectionName ?? ""].contains {
      $0.localizedStandardContains(search)
    }
  }
}

enum TileSymbol: String, CaseIterable, Codable {
  case code, folder, network, server, package, hammer, bolt, disk, document, settings

  var name: String {
    switch self {
    case .code: "Code"
    case .folder: "Folder"
    case .network: "Network"
    case .server: "Server"
    case .package: "Package"
    case .hammer: "Build"
    case .bolt: "Bolt"
    case .disk: "Disk"
    case .document: "Document"
    case .settings: "Gear"
    }
  }

  var glyph: String {
    switch self {
    case .code: "chevron.left.forwardslash.chevron.right"
    case .folder: "folder"
    case .network: "network"
    case .server: "server.rack"
    case .package: "shippingbox"
    case .hammer: "hammer"
    case .bolt: "bolt.fill"
    case .disk: "externaldrive"
    case .document: "doc.text"
    case .settings: "gearshape"
    }
  }
}

enum TileColor: String, CaseIterable, Codable {
  case lagoon, ocean, iris, berry, clay, moss

  var name: String { rawValue.capitalized }

  var rgb: DeckColor {
    switch self {
    case .lagoon: DeckColor(red: 0.00, green: 0.78, blue: 0.71)
    case .ocean: DeckColor(red: 0.15, green: 0.62, blue: 1.00)
    case .iris: DeckColor(red: 0.64, green: 0.42, blue: 1.00)
    case .berry: DeckColor(red: 1.00, green: 0.40, blue: 0.72)
    case .clay: DeckColor(red: 1.00, green: 0.59, blue: 0.20)
    case .moss: DeckColor(red: 0.29, green: 0.84, blue: 0.34)
    }
  }
}
