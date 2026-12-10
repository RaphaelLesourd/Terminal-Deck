import SwiftUI

struct TerminalSettingsView: View {
  static let defaultSize = CGSize(width: 485, height: 520)

  var showsT3CodeConnection = true
  var keepDeckOnTop: Binding<Bool>?

  @AppStorage(TerminalApp.preferenceKey) private var terminal: TerminalApp = .terminal
  @AppStorage(DeckColor.tintPreferenceKey) private var appTint = ""
  @AppStorage(TerminalDeckApp.showMenuBarPreferenceKey) private var showMenuBarExtra = true

  @Environment(\.openURL) private var openURL
  @State private var showsMailError = false
  @State private var legalDocument: LegalDocument.Kind?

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
      }

      if terminal == .t3Code && showsT3CodeConnection {
        T3CodeSettingsView()
      }

      Section("Menu Bar") {
        Toggle("Show Terminal Deck in Menu Bar", isOn: $showMenuBarExtra)
      }

      Section("Appearance") {
        if let keepDeckOnTop {
          Toggle("Keep Deck on Top", isOn: keepDeckOnTop)
        }
        ColorPicker("App Tint", selection: tintSelection, supportsOpacity: false)
        Button("Reset to Default Tint") { appTint = "" }
          .disabled(appTint.isEmpty)
      }

      Section {
        LabeledContent("Version", value: TerminalDeckSupport.version)
        LabeledContent("Build", value: TerminalDeckSupport.build)
        LabeledContent {
          Text(TerminalDeckSupport.email)
            .textSelection(.enabled)
        } label: {
          Button("Contact Us", action: contactSupport)
        }
        Button("Privacy Policy") { legalDocument = .privacyPolicy }
          .buttonStyle(.link)
        Button("Terms and Conditions") { legalDocument = .termsAndConditions }
          .buttonStyle(.link)
      } header: {
        Text("About Terminal Deck")
      }
    }
    .formStyle(.grouped)
    .frame(width: Self.defaultSize.width)
    .frame(minHeight: 320, maxHeight: .infinity)
    .tint(DeckColor(hex: appTint)?.swatch)
    .alert("Couldn’t Open an Email Draft", isPresented: $showsMailError) {
      Button("OK", role: .cancel) {}
    } message: {
      Text("You can email \(TerminalDeckSupport.email) from your email app.")
    }
    .sheet(item: $legalDocument) { kind in
      LegalDocumentSheet(kind: kind, document: kind.load())
    }
  }

  private func contactSupport() {
    guard
      let url = TerminalDeckSupport.emailDraft(terminalName: terminal.name)
    else {
      showsMailError = true
      return
    }
    openURL(url) { accepted in
      if !accepted {
        showsMailError = true
      }
    }
  }
}
