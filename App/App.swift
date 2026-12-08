import SwiftUI

@main
struct TerminalDeckApp: App {
  @State private var library = CommandLibrary()

  var body: some Scene {
    Window("Terminal Deck", id: "library") {
      ContentView(library: library)
        .frame(minWidth: 560, minHeight: 420)
    }
    .defaultSize(width: 1040, height: 660)

    Settings {
      TerminalSettingsView()
    }
  }
}
