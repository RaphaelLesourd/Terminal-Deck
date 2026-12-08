#if DEBUG
import Foundation
import SwiftUI

struct ScreenshotLibraryView: View {
  static let preferences: UserDefaults = {
    let suite = "com.birkyboy.terminal-deck.screenshots"
    guard let defaults = UserDefaults(suiteName: suite) else {
      preconditionFailure("Could not create screenshot preferences.")
    }
    if defaults.persistentDomain(forName: suite)?[DeckColor.tintPreferenceKey] == nil {
      defaults.set("5264C5", forKey: DeckColor.tintPreferenceKey)
    }
    return defaults
  }()

  @State private var library = ScreenshotLibrary.make()

  var body: some View {
    ContentView(library: library, isScreenshotLibrary: true)
      .defaultAppStorage(Self.preferences)
      .frame(minWidth: 220, minHeight: 420)
  }
}
#endif
