import SwiftUI

@main
struct TerminalDeckApp: App {
  static let libraryWindowID = "library"
  static let showMenuBarPreferenceKey = "showMenuBarExtra"

  @AppStorage(Self.showMenuBarPreferenceKey) private var showMenuBarExtra = true
  @State private var library = CommandLibrary()

  var body: some Scene {
    WindowGroup(
      "Terminal Deck",
      id: Self.libraryWindowID,
      for: String.self
    ) { _ in
      ContentView(library: library)
        .frame(minWidth: 220, minHeight: 420)
    } defaultValue: {
      Self.libraryWindowID
    }
    .defaultSize(width: 1040, height: 660)
    .commands {
      CommandGroup(replacing: .newItem) {}
    }

    #if DEBUG
    Window("Screenshot Library", id: "screenshot-library") {
      ScreenshotLibraryView()
    }
    .defaultSize(width: 1040, height: 760)
    .defaultLaunchBehavior(.suppressed)

    Window("Screenshot Settings", id: "screenshot-settings") {
      TerminalSettingsView(showsT3CodeConnection: false)
        .defaultAppStorage(ScreenshotLibraryView.preferences)
        .navigationTitle("Settings")
    }
    .windowResizability(.contentSize)
    .defaultLaunchBehavior(.suppressed)
    #endif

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
