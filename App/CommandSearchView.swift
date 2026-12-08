import Foundation
import SwiftUI

struct CommandSearchView: View {
  var commands: [CommandTile]
  var focusRequest: Int
  var activate: (CommandTile) -> Void
  var copy: (CommandTile) -> Void
  var close: () -> Void

  @State private var query = ""
  @State private var selection: CommandTile.ID?

  private var results: [CommandTile] {
    let search = query.trimmingCharacters(in: .whitespacesAndNewlines)
    return commands.filter { $0.matches(search) }
  }

  var body: some View {
    let results = results
    let selectedID = selectedID(in: results)

    VStack(spacing: 0) {
      HStack(spacing: 10) {
        CommandSearchField(
          text: $query,
          focusRequest: focusRequest,
          moveSelection: moveSelection,
          submit: submitSelection,
          cancel: close
        )
        .frame(height: 26)
        Button("Close Search", systemImage: "xmark", action: close)
          .labelStyle(.iconOnly)
      }
      .padding(12)

      if results.isEmpty {
        ContentUnavailableView.search(text: query)
      } else {
        ScrollViewReader { proxy in
          List(results) { command in
            Button {
              activate(command)
            } label: {
              HStack(spacing: 9) {
                TileBadge(symbolName: command.symbolName, color: command.displayColor, size: 26)
                VStack(alignment: .leading, spacing: 2) {
                  Text(command.title)
                  if let detail = command.sectionName ?? command.commandPreview {
                    Text(detail)
                      .font(.caption)
                      .foregroundStyle(.secondary)
                      .lineLimit(1)
                  }
                }
                Spacer(minLength: 0)
              }
              .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(command.id == selectedID ? .isSelected : [])
            .listRowBackground(command.id == selectedID ? Color.accentColor.opacity(0.16) : .clear)
            .contextMenu {
              if command.hasCommands {
                Button("Copy Command", systemImage: "document.on.document") { copy(command) }
              }
            }
          }
          .listStyle(.plain)
          .onChange(of: selectedID) { _, selected in
            if let selected { proxy.scrollTo(selected) }
          }
        }
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .onChange(of: query) { selection = nil }
    .onExitCommand(perform: close)
  }

  private func moveSelection(_ offset: Int) {
    let results = results
    let selectedID = selectedID(in: results)
    guard let index = results.firstIndex(where: { $0.id == selectedID }) else { return }
    let next = min(max(index + offset, 0), results.count - 1)
    selection = results[next].id
  }

  private func submitSelection() {
    let results = results
    let selectedID = selectedID(in: results)
    if let command = results.first(where: { $0.id == selectedID }) {
      activate(command)
    }
  }

  private func selectedID(in results: [CommandTile]) -> CommandTile.ID? {
    results.first { $0.id == selection }?.id ?? results.first?.id
  }
}
