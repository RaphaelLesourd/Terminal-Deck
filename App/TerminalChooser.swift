import Foundation
import SwiftUI
import UniformTypeIdentifiers

struct TerminalChooser: View {
  @Binding var selection: TerminalApp
  @State private var isDropTargeted = false
  @State private var showingAppPicker = false
  @State private var feedback: String?

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      Picker("Preferred terminal", selection: $selection) {
        ForEach(TerminalApp.allCases) { app in
          let issue = app.availabilityIssue
          Text(issue.map { "\(app.name) (\($0))" } ?? app.name)
            .tag(app)
            .disabled(issue != nil)
        }
      }
      .pickerStyle(.menu)
      .onChange(of: selection) { feedback = nil }

      Button {
        showingAppPicker = true
      } label: {
        HStack(spacing: 11) {
          Image(systemName: "arrow.down")
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(.tint)
            .frame(width: 32, height: 32)
            .background(.tint.opacity(0.10), in: .rect(cornerRadius: 8))
            .accessibilityHidden(true)

          VStack(alignment: .leading, spacing: 3) {
            Text("Drop your terminal app here")
              .font(.subheadline.weight(.semibold))
            Text("Drag an app from Finder, or click to browse.")
              .font(.caption)
              .foregroundStyle(.secondary)
          }
          Spacer(minLength: 0)
        }
        .padding(12)
        .background(.tint.opacity(isDropTargeted ? 0.16 : 0.05), in: .rect(cornerRadius: 10))
        .overlay {
          RoundedRectangle(cornerRadius: 10)
            .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            .foregroundStyle(.tint.opacity(isDropTargeted ? 0.9 : 0.38))
        }
        .contentShape(.rect(cornerRadius: 10))
      }
      .buttonStyle(.plain)
      .accessibilityLabel("Choose a terminal app from Finder")
      .dropDestination(for: URL.self) { urls, _ in
        guard urls.count == 1, let url = urls.first else {
          feedback = "Drop one terminal app at a time."
          return false
        }
        return selectApp(at: url)
      } isTargeted: {
        isDropTargeted = $0
      }
      .fileImporter(isPresented: $showingAppPicker, allowedContentTypes: [.applicationBundle]) { result in
        switch result {
        case .success(let url):
          selectApp(at: url)
        case .failure:
          feedback = "The app couldn’t be opened. Try choosing it again."
        }
      }

      if let feedback {
        Label(feedback, systemImage: "exclamationmark.triangle")
          .font(.caption)
          .foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
      } else {
        Text("Supports Apple Terminal, iTerm2, Ghostty 1.3 or later, and T3 Code.")
          .font(.caption)
          .foregroundStyle(.secondary)
      }
    }
  }

  @discardableResult
  private func selectApp(at url: URL) -> Bool {
    guard let app = TerminalApp.recognize(bundleAt: url) else {
      feedback = "Choose Apple Terminal, iTerm2, Ghostty 1.3 or later, or T3 Code."
      return false
    }

    if let issue = app.availabilityIssue {
      feedback = "\(app.name) (\(issue)). Install a supported version and try again."
      return false
    }

    selection = app
    feedback = nil
    return true
  }
}
