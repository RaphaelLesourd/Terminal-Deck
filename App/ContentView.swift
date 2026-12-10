import AppKit
import Foundation
import SwiftUI

struct ContentView: View {
  var library: CommandLibrary
  var isScreenshotLibrary = false

  @AppStorage(TerminalApp.preferenceKey) private var terminal: TerminalApp = .terminal
  @AppStorage(DeckColor.tintPreferenceKey) private var appTint = ""
  @AppStorage("finishedTerminalSetup") private var finishedTerminalSetup = false
  @Environment(\.openWindow) private var openWindow
  @State private var section: LibrarySection? = .all
  @FocusState private var focusedSidebarRow: LibrarySection?
  @State private var isSearchPresented = false
  @State private var searchFocusRequest = 0
  @State private var sectionEdit: SectionEdit?
  @State private var sectionName = ""
  @State private var sectionDropTarget: String?
  @State private var draft: CommandTile?
  @State private var pendingDeletion: LibraryDeletion?

  private var visibleCommands: [CommandTile] {
    if activeSection == .favorites { return library.favoriteTiles }
    return library.tiles.filter(activeSection.includes)
  }

  private var activeSection: LibrarySection { section ?? .all }
  private var customTint: DeckColor? { DeckColor(hex: appTint) }
  private var activeTerminal: TerminalApp { isScreenshotLibrary ? .terminal : terminal }
  private var needsTerminalSetup: Bool { !isScreenshotLibrary && !finishedTerminalSetup }

  var body: some View {
    NavigationSplitView {
      List {
        sidebarRow(for: .all)
        sidebarRow(for: .favorites)
        Section("Sections") {
          ForEach(library.sectionNames, id: \.self) { name in
            sectionRow(name)
          }
        }
      }
      .listStyle(.sidebar)
      .onMoveCommand(perform: moveSidebarSelection)
      .navigationSplitViewColumnWidth(min: 168, ideal: 198, max: 250)
      .safeAreaInset(edge: .bottom, spacing: 0) {
        VStack(spacing: 0) {
          Button {
            editSection()
          } label: {
            Label("New Section…", systemImage: "plus")
              .foregroundStyle(.primary)
              .frame(maxWidth: .infinity, alignment: .leading)
          }
          .buttonStyle(.bordered)
          .controlSize(.large)
          .keyboardShortcut("n", modifiers: [.command, .shift])
          .padding(.horizontal, 12)

          TerminalSidebarLink(terminal: activeTerminal, action: openSettings)
        }
      }
    } detail: {
      Group {
        if isSearchPresented {
          CommandSearchView(
            commands: library.tiles,
            focusRequest: searchFocusRequest,
            activate: activateSearchResult,
            copy: copyCommand,
            close: { isSearchPresented = false }
          )
        } else {
          CommandGrid(
            tiles: visibleCommands,
            favorites: library.favoriteTiles,
            sectionNames: library.sectionNames,
            section: activeSection,
            add: newTile,
            edit: { draft = $0 },
            run: run,
            copy: copyCommand,
            setFavorite: library.setFavorite,
            moveFavorite: library.moveFavorite,
            moveCommand: library.moveCommand,
            reorderCommand: library.reorderCommand,
            duplicate: library.duplicate,
            delete: { pendingDeletion = .command($0) }
          )
        }
      }
      .navigationTitle(activeSection.title)
      .toolbar {
        ToolbarItem(placement: .automatic) {
          Button("Search Commands", systemImage: "magnifyingglass") {
            isSearchPresented = true
            searchFocusRequest += 1
          }
          .keyboardShortcut("f")
        }
        ToolbarItem(placement: .primaryAction) {
          Button("New Command", systemImage: "plus", action: newTile)
            .keyboardShortcut("n")
            .disabled(needsTerminalSetup)
        }
      }
    }
    .sheet(
      isPresented: Binding(
        get: { needsTerminalSetup },
        set: { showing in
          if !showing { finishedTerminalSetup = true }
        }
      ),
      onDismiss: {
        if terminal == .t3Code { openSettings() }
      }
    ) {
      TerminalOnboardingView {
        finishedTerminalSetup = true
      }
    }
    .onChange(of: library.sectionNames) { _, names in
      if let name = activeSection.name, !names.contains(name) {
        section = .all
      }
    }
    .onChange(of: section) { isSearchPresented = false }
    .sheet(item: $draft) { tile in
      let isNew = !library.contains(tile)
      TileEditor(
        tile: tile,
        isNew: isNew,
        sectionNames: library.sectionNames,
        showsFullForm: isScreenshotLibrary
      ) { edited in
        if
          let saved = library.save(edited, original: isNew ? nil : tile),
          saved.sectionName != tile.sectionName || (isNew && activeSection == .favorites)
        {
          section = saved.sectionName.map(LibrarySection.named) ?? .all
        }
        isSearchPresented = false
      }
    }
    .alert(
      sectionEdit?.previousName == nil ? "New Section" : "Rename Section",
      isPresented: Binding(
        get: { sectionEdit != nil },
        set: { if !$0 { sectionEdit = nil } }
      ),
      presenting: sectionEdit
    ) { edit in
      TextField("Section name", text: $sectionName)
      Button(edit.previousName == nil ? "Create" : "Rename") {
        if let name = library.saveSection(sectionName, replacing: edit.previousName) {
          section = .named(name)
          isSearchPresented = false
        }
      }
      .disabled(library.availableSectionName(sectionName, replacing: edit.previousName) == nil)
      Button("Cancel", role: .cancel) {}
    }
    .alert(
      pendingDeletion?.title ?? "Delete?",
      isPresented: Binding(
        get: { pendingDeletion != nil },
        set: { if !$0 { pendingDeletion = nil } }
      ),
      presenting: pendingDeletion
    ) { deletion in
      Button("Delete", role: .destructive) {
        switch deletion {
        case .command(let tile): library.delete(tile)
        case .section(let name): library.deleteSection(name)
        }
      }
      Button("Cancel", role: .cancel) {}
    } message: { deletion in
      switch deletion {
      case .command(let tile):
        Text("“\(tile.title)” will be removed from your library.")
      case .section(let name):
        Text("Commands in “\(name)” will stay in All without a section.")
      }
    }
    .alert(
      "Couldn’t send commands",
      isPresented: Binding(
        get: { library.runError != nil },
        set: { if !$0 { library.runError = nil } }
      ),
      presenting: library.runError
    ) { error in
      if case .permissionDenied = error {
        Button("Open Automation Settings", action: openAutomationSettings)
        Button("Close", role: .cancel) {}
      } else if case .t3Code = error {
        Button("Open Terminal Deck Settings") {
          openSettings()
        }
        Button("Close", role: .cancel) {}
      } else {
        Button("OK", role: .cancel) {}
      }
    } message: { error in
      Text(error.localizedDescription)
    }
    .tint(customTint?.swatch)
  }

  private func sidebarRow(for item: LibrarySection) -> some View {
    let isSelected = activeSection == item
    let isDropTarget = item.name.map { $0 == sectionDropTarget } ?? false
    let tint = customTint
    let foreground = (isSelected ? tint?.foreground : nil) ?? .primary
    let accent = tint?.swatch ?? .accentColor
    let count = library.tiles.count(where: item.includes)

    return Button {
      section = item
    } label: {
      HStack(spacing: 8) {
        Label {
          Text(item.title)
            .lineLimit(1)
        } icon: {
          Image(systemName: item.icon)
            .foregroundStyle(isSelected && tint != nil ? foreground : accent)
        }

        Spacer(minLength: 4)

        if count > 0 {
          Text(count, format: .number)
            .font(.caption.monospacedDigit())
            .foregroundStyle(foreground.opacity(0.7))
            .accessibilityHidden(true)
        }
      }
      .foregroundStyle(foreground)
      .padding(.horizontal, 8)
      .frame(minHeight: 28)
      .background {
        if isSelected || isDropTarget {
          RoundedRectangle(cornerRadius: 7)
            .fill(isSelected ? tint?.swatch ?? accent.opacity(0.20) : accent.opacity(0.18))
        }
      }
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .focused($focusedSidebarRow, equals: item)
    .accessibilityAddTraits(isSelected ? .isSelected : [])
    .accessibilityValue(Text(count, format: .number))
  }

  private func moveSidebarSelection(_ direction: MoveCommandDirection) {
    let rows = [LibrarySection.all, .favorites] + library.sectionNames.map(LibrarySection.named)
    guard
      let focusedSidebarRow,
      let index = rows.firstIndex(of: focusedSidebarRow)
    else { return }

    let destination: Int
    switch direction {
    case .up: destination = index - 1
    case .down: destination = index + 1
    default: return
    }
    guard rows.indices.contains(destination) else { return }

    let row = rows[destination]
    section = row
    self.focusedSidebarRow = row
  }

  private func sectionRow(_ name: String) -> some View {
    sidebarRow(for: .named(name))
      .dropDestination(for: String.self) { payloads, _ in
        guard let id = CommandDrag.id(from: payloads) else { return false }
        return withAnimation(.snappy) { library.moveCommand(id, to: name) }
      } isTargeted: { isTargeted in
        if isTargeted {
          sectionDropTarget = name
        } else if sectionDropTarget == name {
          sectionDropTarget = nil
        }
      }
      .contextMenu {
        Button("Rename Section", systemImage: "pencil") { editSection(name) }
        Divider()
        Button("Delete Section…", systemImage: "trash", role: .destructive) {
          pendingDeletion = .section(name)
        }
      }
  }

  private func editSection(_ name: String? = nil) {
    sectionName = name ?? ""
    sectionEdit = SectionEdit(previousName: name)
  }

  private func activateSearchResult(_ tile: CommandTile) {
    isSearchPresented = false
    if tile.hasCommands { run(tile) } else { draft = tile }
  }

  private func copyCommand(_ tile: CommandTile) {
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(tile.commands, forType: .string)
  }

  private func newTile() {
    #if DEBUG
    if isScreenshotLibrary {
      draft = ScreenshotLibrary.newCommand(in: activeSection.name)
      return
    }
    #endif
    draft = CommandTile(sectionName: activeSection.name)
  }

  private func run(_ tile: CommandTile) {
    let selectedTerminal = activeTerminal

    Task { @MainActor in
      do throws(TerminalHandoffError) {
        try await library.run(tile, in: selectedTerminal)
      } catch {
        library.runError = error
      }
    }
  }

  private func openSettings() {
    openWindow(id: TerminalDeckApp.settingsWindowID)
  }

  private func openAutomationSettings() {
    let paths = [
      "com.apple.settings.PrivacySecurity.extension?Privacy_Automation",
      "com.apple.preference.security?Privacy_Automation"
    ]

    for path in paths {
      if
        let url = URL(string: "x-apple.systempreferences:\(path)"),
        NSWorkspace.shared.open(url)
      {
        return
      }
    }
  }
}

private struct CommandGrid: View {
  var tiles: [CommandTile]
  var favorites: [CommandTile]
  var sectionNames: [String]
  var section: LibrarySection
  var add: () -> Void
  var edit: (CommandTile) -> Void
  var run: (CommandTile) -> Void
  var copy: (CommandTile) -> Void
  var setFavorite: (Bool, CommandTile) -> Void
  var moveFavorite: (UUID, UUID) -> Bool
  var moveCommand: (UUID, String?) -> Bool
  var reorderCommand: (UUID, UUID) -> Bool
  var duplicate: (CommandTile) -> Void
  var delete: (CommandTile) -> Void

  @State private var favoriteDropTarget: UUID?
  @State private var commandDropTarget: UUID?

  var body: some View {
    VStack(spacing: 0) {
      if section != .favorites && !favorites.isEmpty {
        favoritesRow
        Divider()
      }
      grid
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
  }

  private var favoritesRow: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text("Favorites")
        .font(.subheadline.weight(.semibold))
        .accessibilityAddTraits(.isHeader)
        .padding(.horizontal, 22)

      ScrollView(.horizontal) {
        LazyHStack(spacing: 8) {
          ForEach(favorites) { tile in
            Button {
              if tile.hasCommands { run(tile) } else { edit(tile) }
            } label: {
              HStack(spacing: 7) {
                TileBadge(symbolName: tile.symbolName, color: tile.displayColor, size: 22)
                Text(tile.title)
                  .lineLimit(1)
                  .frame(maxWidth: 132, alignment: .leading)
              }
              .padding(.vertical, 3)
            }
            .buttonStyle(.bordered)
            .accessibilityLabel(tile.hasCommands ? "Run \(tile.title)" : "Edit \(tile.title)")
            .help(tile.title)
            .background {
              if favoriteDropTarget == tile.id {
                RoundedRectangle(cornerRadius: 8).fill(Color.accentColor.opacity(0.22))
              }
            }
            .draggable(CommandDrag.payload(for: tile.id))
            .dropDestination(for: String.self) { payloads, _ in
              guard let id = CommandDrag.id(from: payloads) else { return false }
              return moveFavorite(id, tile.id)
            } isTargeted: { isTargeted in
              if isTargeted {
                favoriteDropTarget = tile.id
              } else if favoriteDropTarget == tile.id {
                favoriteDropTarget = nil
              }
            }
            .contextMenu { commandMenu(for: tile) }
          }
        }
        .padding(.horizontal, 22)
      }
      .fixedSize(horizontal: false, vertical: true)
    }
    .padding(.vertical, 12)
  }

  @ViewBuilder
  private var grid: some View {
    if tiles.isEmpty {
      ContentUnavailableView {
        Label(
          section == .favorites ? "No Favorites Yet" : "No Commands Yet",
          systemImage: section.icon
        )
      } description: {
        Text(section.emptyDescription)
      } actions: {
        if section != .favorites {
          Button("New Command", systemImage: "plus", action: add)
            .buttonStyle(.borderedProminent)
        }
      }
    } else {
      ScrollView {
        LazyVStack(alignment: .leading, spacing: 24) {
          if section == .all {
            let tilesBySection = Dictionary(grouping: tiles, by: \.sectionName)
            let namedSections = tilesBySection.keys.compactMap { $0 }.sorted {
              $0.localizedStandardCompare($1) == .orderedAscending
            }

            ForEach(namedSections, id: \.self) { name in
              sectionGrid(tilesBySection[name, default: []], title: Text(name))
            }
            if let unsectionedTiles = tilesBySection[nil] {
              sectionGrid(unsectionedTiles, title: Text("No Section"))
            }
          } else {
            sectionGrid(tiles)
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(22)
      }
    }
  }

  private func sectionGrid(_ sectionTiles: [CommandTile], title: Text? = nil) -> some View {
    CommandSectionGrid(title: title) {
      ForEach(sectionTiles) { tile in
        CommandTileCard(
          tile: tile,
          isFavorite: Binding(
            get: { tile.favoriteSince != nil },
            set: { setFavorite($0, tile) }
          )
        ) {
          edit(tile)
        } run: {
          run(tile)
        }
        .overlay {
          if commandDropTarget == tile.id {
            CommandTileCard.shape
              .strokeBorder(.primary, lineWidth: 3)
              .allowsHitTesting(false)
          }
        }
        .draggable(CommandDrag.payload(for: tile.id))
        .dropDestination(for: String.self) { payloads, _ in
          guard let id = CommandDrag.id(from: payloads) else { return false }
          return moveInGrid(id, to: tile.id)
        } isTargeted: { isTargeted in
          if isTargeted {
            commandDropTarget = tile.id
          } else if commandDropTarget == tile.id {
            commandDropTarget = nil
          }
        }
        .contextMenu { commandMenu(for: tile, sectionTiles: sectionTiles) }
      }
    }
  }

  @discardableResult
  private func moveInGrid(_ id: UUID, to target: UUID) -> Bool {
    withAnimation(.snappy) {
      if section == .favorites { return moveFavorite(id, target) }
      return reorderCommand(id, target)
    }
  }

  @ViewBuilder
  private func commandMenu(
    for tile: CommandTile,
    sectionTiles: [CommandTile]? = nil
  ) -> some View {
    let isFavorite = tile.favoriteSince != nil

    if tile.hasCommands {
      Button("Run", systemImage: "play.fill") { run(tile) }
      Button("Copy Command", systemImage: "document.on.document") { copy(tile) }
    }
    Button("Edit", systemImage: "pencil") { edit(tile) }
    Button(
      isFavorite ? "Remove from Favorites" : "Add to Favorites",
      systemImage: isFavorite ? "heart.fill" : "heart"
    ) {
      setFavorite(!isFavorite, tile)
    }
    if let index = favorites.firstIndex(where: { $0.id == tile.id }) {
      if index > favorites.startIndex {
        Button("Move Favorite Earlier") { _ = moveFavorite(tile.id, favorites[index - 1].id) }
      }
      if index + 1 < favorites.endIndex {
        Button("Move Favorite Later") { _ = moveFavorite(tile.id, favorites[index + 1].id) }
      }
    }
    if
      section != .favorites,
      let sectionTiles,
      let index = sectionTiles.firstIndex(where: { $0.id == tile.id })
    {
      if index > sectionTiles.startIndex {
        Button("Move Earlier") { moveInGrid(tile.id, to: sectionTiles[index - 1].id) }
      }
      if index + 1 < sectionTiles.endIndex {
        Button("Move Later") { moveInGrid(tile.id, to: sectionTiles[index + 1].id) }
      }
    }
    if !sectionNames.isEmpty {
      Menu("Move to Section") {
        Button("No Section") { _ = moveCommand(tile.id, nil) }
          .disabled(tile.sectionName == nil)
        ForEach(sectionNames, id: \.self) { name in
          Button(name) { _ = moveCommand(tile.id, name) }
            .disabled(tile.sectionName == name)
        }
      }
    }
    Button("Duplicate", systemImage: "doc.on.doc") { duplicate(tile) }
    Divider()
    Button("Delete", systemImage: "trash", role: .destructive) { delete(tile) }
  }
}

private struct CommandSectionGrid<Cards: View>: View {
  var title: Text?
  @ViewBuilder var cards: () -> Cards

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      if let title {
        title
          .font(.subheadline.weight(.semibold))
          .accessibilityAddTraits(.isHeader)
      }

      LazyVGrid(
        columns: [GridItem(.adaptive(minimum: 156, maximum: 260), spacing: 14)],
        spacing: 14
      ) {
        cards()
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

private struct SectionEdit {
  var previousName: String?
}

private enum LibraryDeletion {
  case command(CommandTile)
  case section(String)

  var title: String {
    switch self {
    case .command: "Delete this command?"
    case .section: "Delete this section?"
    }
  }
}

private enum CommandDrag {
  private static let prefix = "terminal-deck-command:"

  static func payload(for id: UUID) -> String {
    prefix + id.uuidString
  }

  static func id(from payloads: [String]) -> UUID? {
    guard let payload = payloads.first, payload.hasPrefix(prefix) else { return nil }
    return UUID(uuidString: String(payload.dropFirst(prefix.count)))
  }
}

private struct TerminalSidebarLink: View {
  var terminal: TerminalApp
  var action: () -> Void

  var body: some View {
    Button(action: action) {
      HStack(spacing: 9) {
        Image(systemName: "chevron.left.forwardslash.chevron.right")
          .font(.system(size: 12, weight: .semibold))
          .foregroundStyle(.tint)
          .accessibilityHidden(true)

        VStack(alignment: .leading, spacing: 2) {
          Text("Run in")
            .font(.caption2)
            .foregroundStyle(.secondary)
          Text(terminal.name)
            .font(.caption.weight(.medium))
        }
        Spacer(minLength: 0)
      }
      .padding(9)
      .background(.quaternary.opacity(0.65), in: .rect(cornerRadius: 9))
      .contentShape(.rect(cornerRadius: 9))
    }
    .buttonStyle(.plain)
    .accessibilityLabel("Preferred terminal")
    .accessibilityValue(terminal.name)
    .help("Change the preferred terminal")
    .padding(12)
  }
}

private enum LibrarySection: Hashable {
  case all
  case favorites
  case named(String)

  var name: String? {
    if case .named(let name) = self { return name }
    return nil
  }

  var title: String {
    switch self {
    case .all: "All"
    case .favorites: "Favorites"
    case .named(let name): name
    }
  }

  var icon: String {
    switch self {
    case .all: "square.grid.2x2"
    case .favorites: "heart"
    case .named: TileSymbol.folder.glyph
    }
  }

  var emptyDescription: String {
    switch self {
    case .all: "Save your first command. Give it a section to group it with others."
    case .favorites: "Click the heart on a command to add it to Favorites."
    case .named: "Save a command in this section."
    }
  }

  func includes(_ tile: CommandTile) -> Bool {
    switch self {
    case .all: true
    case .favorites: tile.favoriteSince != nil
    case .named(let name): tile.sectionName == name
    }
  }
}
