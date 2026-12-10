import AppKit
import SwiftUI

struct QuickRunMenu: View {
  var library: CommandLibrary
  @Binding var keepsDeckOnTop: Bool

  @AppStorage(TerminalApp.preferenceKey) private var terminal: TerminalApp = .terminal
  @AppStorage("finishedTerminalSetup") private var finishedTerminalSetup = false
  @Environment(\.openWindow) private var openWindow

  var body: some View {
    if finishedTerminalSetup {
      Section("Most Used Commands") {
        let tiles = library.quickRunTiles
        if tiles.isEmpty {
          Text("No saved commands")
        } else {
          ForEach(tiles) { tile in
            Button(tile.title, systemImage: tile.symbolName) {
              run(tile)
            }
            .disabled(library.isSendingCommand)
          }
        }
      }

      Divider()
    }

    Button("Open Terminal Deck", systemImage: "arrow.up.forward.app", action: openLibrary)
    Toggle("Keep Deck on Top", isOn: $keepsDeckOnTop)

    Divider()

    Button("Quit Terminal Deck", systemImage: "power") {
      NSApplication.shared.terminate(nil)
    }
  }

  private func run(_ tile: CommandTile) {
    let selectedTerminal = terminal

    Task { @MainActor in
      do throws(TerminalHandoffError) {
        try await library.run(tile, in: selectedTerminal)
      } catch {
        library.runError = error
        openLibrary()
      }
    }
  }

  private func openLibrary() {
    openWindow(
      id: TerminalDeckApp.libraryWindowID,
      value: TerminalDeckApp.libraryWindowID
    )
  }
}
