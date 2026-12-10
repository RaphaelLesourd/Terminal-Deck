import AppKit
import Foundation
import SwiftUI

struct T3CodeSettingsView: View {
  private static let pairingCommand = "t3 pair --scope terminal:read --scope terminal:operate"

  @AppStorage(T3CodeDestination.preferenceKey) private var destinationData = Data()
  @State private var copiedPairingCommand = false
  @State private var pairingLink = ""
  @State private var panes: [T3CodePane] = []
  @State private var isWorking = false
  @State private var error: String?

  private var destination: T3CodeDestination? {
    T3CodeDestination.decode(destinationData)
  }

  private var selection: Binding<T3CodePane.ID?> {
    Binding {
      destination?.pane?.id
    } set: { id in
      guard var current = destination else { return }
      current.pane = panes.first { $0.id == id }
      do {
        try current.save()
      } catch {
        self.error = error.localizedDescription
      }
    }
  }

  var body: some View {
    Section {
      if let destination {
        LabeledContent("Connected Host", value: destination.origin.absoluteString)
          .textSelection(.enabled)

        if !panes.isEmpty || destination.pane != nil {
          Picker("Terminal Pane", selection: selection) {
            Text("Choose a Pane").tag(nil as T3CodePane.ID?)
            if let saved = destination.pane, !panes.contains(where: { $0.id == saved.id }) {
              Text(saved.title).tag(Optional(saved.id))
            }
            ForEach(panes) { pane in
              Text(pane.title).tag(Optional(pane.id))
            }
          }
          .disabled(isWorking)
        }

        HStack {
          Button("Refresh Panes", action: refresh)
          Button("Disconnect", role: .destructive, action: disconnect)
        }
        .disabled(isWorking)

        DisclosureGroup("How to Pair") {
          pairingInstructions
        }
      } else {
        pairingInstructions
      }

      SecureField("Pairing URL", text: $pairingLink)
        .disabled(isWorking)

      Button(destination == nil ? "Pair with T3 Code" : "Pair Again", action: pair)
        .disabled(isWorking || pairingLink.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

      if isWorking {
        ProgressView()
          .controlSize(.small)
          .accessibilityLabel("Connecting to T3 Code")
      }

      if let error {
        Text(error)
          .foregroundStyle(.secondary)
      }
    } header: {
      Text("T3 Code")
    }
    .onAppear {
      if destination?.pane == nil {
        refresh()
      }
    }
  }

  private var pairingInstructions: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text("Pair Terminal Deck with T3 Code")
        .font(.headline)
      Text("1. Open a terminal pane in a T3 Code thread. Run this command in a shell on the machine hosting T3 Code.")
      Text(Self.pairingCommand)
        .font(.system(.body, design: .monospaced))
        .textSelection(.enabled)
      Button(
        copiedPairingCommand ? "Command Copied" : "Copy Pairing Command",
        systemImage: copiedPairingCommand ? "checkmark" : "doc.on.doc"
      ) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        copiedPairingCommand = pasteboard.setString(Self.pairingCommand, forType: .string)
      }
      Text("2. Copy the Pairing URL from the command output. Paste it into the Pairing URL field and click \(destination == nil ? "Pair with T3 Code" : "Pair Again").")
      Text("3. Terminal Deck selects an open pane automatically. You can change it under Terminal Pane or click Refresh Panes to find newly opened panes.")
    }
    .fixedSize(horizontal: false, vertical: true)
  }

  private func pair() {
    let link = pairingLink
    pairingLink = ""
    isWorking = true
    error = nil

    Task { @MainActor in
      defer { isWorking = false }
      do {
        let connection = try await T3CodeClient.pair(link)
        let oldDestination = destination
        let previousPane = oldDestination?.origin == connection.origin ? oldDestination?.pane : nil
        let next = T3CodeDestination(origin: connection.origin, pane: previousPane)

        try T3CodeCredentials.save(connection.token, for: connection.origin)
        try next.save()
        panes = []
        if let oldDestination, oldDestination.origin != connection.origin {
          try T3CodeCredentials.remove(for: oldDestination.origin)
        }
        try await loadPanes(for: next, token: connection.token)
      } catch {
        self.error = error.localizedDescription
      }
    }
  }

  private func refresh() {
    guard
      !isWorking,
      let destination
    else {
      return
    }
    isWorking = true
    error = nil

    Task { @MainActor in
      defer { isWorking = false }
      do {
        let token = try T3CodeCredentials.read(for: destination.origin)
        try await loadPanes(for: destination, token: token)
      } catch {
        self.error = error.localizedDescription
      }
    }
  }

  @MainActor
  private func loadPanes(for destination: T3CodeDestination, token: String) async throws {
    panes = try await T3CodeClient.panes(at: destination.origin, token: token)
    var updated = destination
    updated.selectPane(from: panes)
    if updated.pane != nil || destination.pane != nil {
      try updated.save()
    }
    if panes.isEmpty {
      error = "Open a terminal pane in a T3 Code thread, then refresh."
    }
  }

  private func disconnect() {
    guard let destination else { return }
    do {
      try T3CodeCredentials.remove(for: destination.origin)
      destinationData = Data()
      panes = []
      error = nil
    } catch {
      self.error = error.localizedDescription
    }
  }
}
