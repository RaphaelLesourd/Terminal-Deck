import SwiftUI

struct TerminalSettingsView: View {
  @AppStorage(TerminalApp.preferenceKey) private var terminal: TerminalApp = .terminal
  @AppStorage(DeckColor.tintPreferenceKey) private var appTint = ""
  @AppStorage(TerminalDeckApp.showMenuBarPreferenceKey) private var showMenuBarExtra = true

  private var tintSelection: Binding<Color> {
    Binding {
      DeckColor(hex: appTint)?.swatch ?? .accentColor
    } set: { swatch in
      if let color = DeckColor(swatch: swatch) {
        appTint = color.hex
      }
    }
  }

  var body: some View {
    Form {
      Section {
        TerminalChooser(selection: $terminal)
      } header: {
        Text("Terminal")
      } footer: {
        Text("Run opens a new window in your preferred terminal.")
      }

      Section("Menu Bar") {
        Toggle("Show Terminal Deck in Menu Bar", isOn: $showMenuBarExtra)
      }

      Section("Appearance") {
        ColorPicker("App Tint", selection: tintSelection, supportsOpacity: false)
        Button("Reset to Default Tint") { appTint = "" }
          .disabled(appTint.isEmpty)
      }
    }
    .formStyle(.grouped)
    .frame(width: 485)
    .fixedSize(horizontal: false, vertical: true)
    .tint(DeckColor(hex: appTint)?.swatch)
  }
}
