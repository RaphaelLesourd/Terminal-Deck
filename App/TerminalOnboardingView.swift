import SwiftUI

struct TerminalOnboardingView: View {
  @AppStorage(TerminalApp.preferenceKey) private var terminal: TerminalApp = .terminal
  var finish: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 20) {
      VStack(alignment: .leading, spacing: 9) {
        TileBadge(symbolName: TileSymbol.code.glyph, color: TileColor.lagoon.rgb, size: 52)
          .padding(.bottom, 4)
        Text("Welcome to Terminal Deck")
          .font(.title.weight(.semibold))
          .accessibilityAddTraits(.isHeader)
        Text("Choose where your saved commands will run. You can change this anytime in Settings.")
          .foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
      }

      TerminalChooser(selection: $terminal)

      Text("macOS may ask for permission the first time you send a command.")
        .font(.caption)
        .foregroundStyle(.secondary)

      HStack {
        Spacer()
        Button("Continue", action: finish)
          .buttonStyle(.borderedProminent)
          .keyboardShortcut(.defaultAction)
          .disabled(terminal.availabilityIssue != nil)
      }
    }
    .padding(26)
    .frame(width: 450)
    .interactiveDismissDisabled()
  }
}
