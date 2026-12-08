import AppKit
import Foundation
import SwiftUI

struct SystemSymbolPicker: View {
  var selected: String
  var choose: (String) -> Void

  @FocusState private var searchFocused: Bool
  @State private var search = ""

  private var matches: [String] {
    let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !query.isEmpty else { return Self.catalog }

    let terms = query.split(whereSeparator: \.isWhitespace)
    let matches = Self.catalog.filter { name in
      terms.allSatisfy { name.localizedStandardContains(String($0)) }
    }

    if !matches.contains(query), Self.isAvailable(query) {
      return [query] + matches
    }
    return matches
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      TextField("Search SF Symbols", text: $search)
        .textFieldStyle(.roundedBorder)
        .focused($searchFocused)

      let matches = matches
      if matches.isEmpty {
        ContentUnavailableView.search
      } else {
        ScrollView {
          LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 34), spacing: 5)],
            spacing: 5
          ) {
            ForEach(matches, id: \.self) { name in
              if Self.isAvailable(name) {
                Button {
                  choose(name)
                } label: {
                  Image(systemName: name)
                    .font(.system(size: 17))
                    .frame(maxWidth: .infinity, minHeight: 34)
                    .background(.tint.opacity(name == selected ? 0.22 : 0.06), in: .rect(cornerRadius: 6))
                    .contentShape(.rect(cornerRadius: 6))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(name)
                .accessibilityAddTraits(name == selected ? .isSelected : [])
                .help(name)
              }
            }
          }
        }
        .defaultScrollAnchor(.top)
      }
    }
    .padding(14)
    .frame(width: 415, height: 330)
    .onAppear { searchFocused = true }
  }

  private static func isAvailable(_ name: String) -> Bool {
    NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil
  }

  private static let catalog: [String] = {
    let url = Bundle.main.url(forResource: "SystemSymbols", withExtension: "txt")
      ?? Bundle.main.url(forResource: "SystemSymbols", withExtension: "txt", subdirectory: "Resources")
    guard
      let url,
      let list = try? String(contentsOf: url, encoding: .utf8)
    else {
      return TileSymbol.allCases.map(\.glyph)
    }
    return list.split(whereSeparator: \.isNewline).map(String.init)
  }()
}
