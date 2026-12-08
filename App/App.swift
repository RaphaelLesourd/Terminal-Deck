import SwiftUI

@main
struct TerminalDeckApp: App {
  static let libraryWindowID = "library"
  static let showMenuBarPreferenceKey = "showMenuBarExtra"

  @AppStorage(Self.showMenuBarPreferenceKey) private var showMenuBarExtra = true
  @State private var library = CommandLibrary()

  var body: some Scene {
    Window("Terminal Deck", id: Self.libraryWindowID) {
      ContentView(library: library)
        .frame(minWidth: 220, minHeight: 420)
    }
    .defaultSize(width: 1040, height: 660)

    Settings {
      TerminalSettingsView()
    }

    MenuBarExtra(
      "Terminal Deck",
      image: "MenuBarIcon",
      isInserted: $showMenuBarExtra
    ) {
      QuickRunMenu(library: library)
        .labelStyle(.titleAndIcon)
    }
  }
}
