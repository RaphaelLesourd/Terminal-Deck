import SwiftUI

@main
struct TerminalDeckApp: App {
  static let libraryWindowID = "library"
  static let settingsWindowID = "settings"
  static let showMenuBarPreferenceKey = "showMenuBarExtra"

  @AppStorage(Self.showMenuBarPreferenceKey) private var showMenuBarExtra = true
  @Environment(\.openWindow) private var openWindow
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
      CommandGroup(replacing: .appSettings) {
        Button("Settings…") {
          openWindow(id: Self.settingsWindowID)
        }
        .keyboardShortcut(",")
      }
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
    .defaultSize(TerminalSettingsView.defaultSize)
    .windowResizability(.contentSize)
    .defaultLaunchBehavior(.suppressed)
    #endif

    Window("Terminal Deck Settings", id: Self.settingsWindowID) {
      TerminalSettingsView()
    }
    .defaultSize(TerminalSettingsView.defaultSize)
    .windowResizability(.contentSize)
    .defaultLaunchBehavior(.suppressed)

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
