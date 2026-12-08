import AppKit
import Foundation
import SwiftUI

struct ContentView: View {
  var library: CommandLibrary

  @AppStorage(TerminalApp.preferenceKey) private var terminal: TerminalApp = .terminal
  @AppStorage(DeckColor.tintPreferenceKey) private var appTint = ""
  @AppStorage("finishedTerminalSetup") private var finishedTerminalSetup = false
  @Environment(\.openSettings) private var openSettings
  @State private var section: LibrarySection? = .all
  @State private var search = ""
  @State private var draft: CommandTile?
  @State private var pendingDeletion: CommandTile?

  private var filteredTiles: [CommandTile] {
    let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
    return library.tiles.filter { activeSection.includes($0) && $0.matches(query) }
  }

  private var activeSection: LibrarySection { section ?? .all }

  var body: some View {
    NavigationSplitView {
      List(selection: $section) {
        Section("Library") {
          ForEach(LibrarySection.allCases) { item in
            Label {
              Text(item.title)
            } icon: {
              Image(systemName: item.icon)
                .foregroundStyle(.tint)
            }
            .badge(library.tiles.count(where: item.includes))
            .tag(item)
          }
        }
      }
      .listStyle(.sidebar)
      .navigationSplitViewColumnWidth(min: 168, ideal: 198, max: 250)
      .safeAreaInset(edge: .bottom, spacing: 0) {
        TerminalSidebarLink(terminal: terminal)
      }
    } detail: {
      CommandGrid(
        tiles: filteredTiles,
        section: activeSection,
        isSearching: !search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
        add: newTile,
        edit: { draft = $0 },
        run: run,
        duplicate: library.duplicate,
        delete: { pendingDeletion = $0 }
      )
      .navigationTitle(activeSection.title)
      .searchable(text: $search, prompt: "Search tiles")
      .toolbar {
        ToolbarItem(placement: .primaryAction) {
          Button("New Tile", systemImage: "plus", action: newTile)
            .keyboardShortcut("n")
            .disabled(!finishedTerminalSetup)
        }
      }
    }
    .sheet(
      isPresented: Binding(
        get: { !finishedTerminalSetup },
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
    .sheet(item: $draft) { tile in
      TileEditor(tile: tile, isNew: !library.contains(tile)) { tile in
        library.save(tile)
        if !activeSection.includes(tile) {
          section = .all
        }
        search = ""
      }
    }
    .alert(
      "Delete this tile?",
      isPresented: Binding(
        get: { pendingDeletion != nil },
        set: { if !$0 { pendingDeletion = nil } }
      ),
      presenting: pendingDeletion
    ) { tile in
      Button("Delete", role: .destructive) { library.delete(tile) }
      Button("Cancel", role: .cancel) {}
    } message: { tile in
      Text("“\(tile.title)” and its saved commands will be removed.")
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
    .tint(DeckColor(hex: appTint)?.swatch)
  }

  private func newTile() {
    draft = CommandTile()
  }

  private func run(_ tile: CommandTile) {
    let selectedTerminal = terminal

    Task { @MainActor in
      do throws(TerminalHandoffError) {
        try await library.run(tile, in: selectedTerminal)
      } catch {
        library.runError = error
      }
    }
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
  var section: LibrarySection
  var isSearching: Bool
  var add: () -> Void
  var edit: (CommandTile) -> Void
  var run: (CommandTile) -> Void
  var duplicate: (CommandTile) -> Void
  var delete: (CommandTile) -> Void

  var body: some View {
    if tiles.isEmpty {
      if isSearching {
        ContentUnavailableView.search
      } else {
        ContentUnavailableView {
          Label(section.emptyTitle, systemImage: section.icon)
        } description: {
          Text(section.emptyDescription)
        } actions: {
          Button("New Tile", systemImage: "plus", action: add)
            .buttonStyle(.borderedProminent)
        }
      }
    } else {
      ScrollView {
        LazyVGrid(
          columns: [GridItem(.adaptive(minimum: 156, maximum: 260), spacing: 14)],
          spacing: 14
        ) {
          ForEach(tiles) { tile in
            CommandTileCard(tile: tile) {
              edit(tile)
            } run: {
              run(tile)
            }
            .contextMenu {
              if tile.hasCommands {
                Button("Run", systemImage: "play.fill") { run(tile) }
              }
              Button("Edit", systemImage: "pencil") { edit(tile) }
              Button("Duplicate", systemImage: "doc.on.doc") { duplicate(tile) }
              Divider()
              Button("Delete", systemImage: "trash", role: .destructive) { delete(tile) }
            }
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(22)
      }
    }
  }
}

private struct TerminalSidebarLink: View {
  var terminal: TerminalApp

  var body: some View {
    SettingsLink {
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
        Image(systemName: "gearshape")
          .font(.caption)
          .foregroundStyle(.secondary)
          .accessibilityHidden(true)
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

private enum LibrarySection: String, CaseIterable, Identifiable {
  case all, commands, notes

  var id: Self { self }

  var title: String {
    switch self {
    case .all: "All Tiles"
    case .commands: "Commands"
    case .notes: "Notes Only"
    }
  }

  var icon: String {
    switch self {
    case .all: "square.grid.2x2"
    case .commands: "chevron.left.forwardslash.chevron.right"
    case .notes: "doc.text"
    }
  }

  var emptyTitle: String {
    switch self {
    case .all: "No Tiles Yet"
    case .commands: "No Command Tiles"
    case .notes: "No Note-Only Tiles"
    }
  }

  var emptyDescription: String {
    switch self {
    case .all: "Save a command sequence or a note in a new tile."
    case .commands: "Add shell commands to a tile to run them from here."
    case .notes: "Add a note and leave the commands field empty."
    }
  }

  func includes(_ tile: CommandTile) -> Bool {
    switch self {
    case .all: true
    case .commands: tile.hasCommands
    case .notes: !tile.hasCommands
    }
  }
}
