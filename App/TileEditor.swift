import AppKit
import SwiftUI

struct TileEditor: View {
  @Environment(\.dismiss) private var dismiss
  @FocusState private var titleFocused: Bool
  @State var tile: CommandTile

  var isNew: Bool
  var save: (CommandTile) -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 12) {
        TileBadge(symbolName: tile.symbolName, color: tile.displayColor, size: 44)
        Text(isNew ? "New Tile" : "Edit Tile")
          .font(.title2.weight(.semibold))
          .accessibilityAddTraits(.isHeader)
      }
      .padding(22)

      Divider()

      ScrollView {
        VStack(alignment: .leading, spacing: 18) {
          VStack(alignment: .leading, spacing: 7) {
            Text("Title").font(.subheadline.weight(.semibold))
            TextField("Title", text: $tile.title, prompt: Text("e.g. Check disk space"))
              .labelsHidden()
              .textFieldStyle(.roundedBorder)
              .focused($titleFocused)
          }
          TileAppearancePicker(
            symbol: $tile.symbol,
            customSymbol: $tile.customSymbol,
            color: $tile.color,
            customColor: $tile.customColor
          )

          VStack(alignment: .leading, spacing: 7) {
            Text("Note").font(.subheadline.weight(.semibold))
            TextField("Note", text: $tile.note, prompt: Text("Optional"), axis: .vertical)
              .labelsHidden()
              .textFieldStyle(.roundedBorder)
              .lineLimit(1...3)
          }

          VStack(alignment: .leading, spacing: 7) {
            Text("Shell Commands").font(.subheadline.weight(.semibold))
            TextEditor(text: $tile.commands)
              .font(.system(.body, design: .monospaced))
              .scrollContentBackground(.hidden)
              .padding(7)
              .frame(height: 136)
              .background(Color(nsColor: .textBackgroundColor), in: .rect(cornerRadius: 8))
              .overlay {
                RoundedRectangle(cornerRadius: 8).strokeBorder(.quaternary)
              }
              .accessibilityLabel("Shell commands")
            Text("Commands run together in zsh. Use # for shell comments.")
              .font(.caption)
              .foregroundStyle(.secondary)
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(22)
      }
      .defaultScrollAnchor(.top)

      Divider()

      HStack {
        Spacer()
        Button("Cancel", role: .cancel) { dismiss() }
          .keyboardShortcut(.cancelAction)
        Button("Save") {
          save(tile)
          dismiss()
        }
        .keyboardShortcut(.defaultAction)
        .disabled(!tile.canSave)
      }
      .padding(16)
    }
    .frame(width: 495, height: 575)
    .onAppear { titleFocused = true }
  }
}

private struct TileAppearancePicker: View {
  @Binding var symbol: TileSymbol
  @Binding var customSymbol: String?
  @Binding var color: TileColor
  @Binding var customColor: DeckColor?
  @State private var showsSymbols = false

  private var customSelection: Binding<Color> {
    Binding {
      (customColor ?? color.rgb).swatch
    } set: { selection in
      if let color = DeckColor(swatch: selection) {
        customColor = color
      }
    }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack {
        Text("Icon").font(.subheadline.weight(.semibold))
        Spacer()
        Button("Browse Symbols…", systemImage: "magnifyingglass") {
          showsSymbols = true
        }
        .popover(isPresented: $showsSymbols, arrowEdge: .bottom) {
          SystemSymbolPicker(selected: customSymbol ?? symbol.glyph) { name in
            if let preset = TileSymbol.allCases.first(where: { $0.glyph == name }) {
              symbol = preset
              customSymbol = nil
            } else {
              customSymbol = name
            }
            showsSymbols = false
          }
        }
      }
      HStack(spacing: 7) {
        ForEach(TileSymbol.allCases, id: \.self) { option in
          let selected = option == symbol && customSymbol == nil

          Button {
            symbol = option
            customSymbol = nil
          } label: {
            Label(option.name, systemImage: option.glyph)
              .labelStyle(.iconOnly)
              .font(.system(size: 13, weight: .medium))
              .frame(width: 34, height: 30)
              .background(.secondary.opacity(selected ? 0.19 : 0.09), in: .rect(cornerRadius: 6))
              .overlay {
                if selected {
                  RoundedRectangle(cornerRadius: 6).strokeBorder(.tint, lineWidth: 1.5)
                }
              }
          }
          .buttonStyle(.plain)
          .accessibilityAddTraits(selected ? .isSelected : [])
          .help(option.name)
        }
      }

      Text("Color")
        .font(.subheadline.weight(.semibold))
        .padding(.top, 3)
      HStack(spacing: 8) {
        ForEach(TileColor.allCases, id: \.self) { option in
          let selected = option == color && customColor == nil

          Button {
            color = option
            customColor = nil
          } label: {
            ZStack {
              Circle()
                .fill(option.rgb.swatch)
                .frame(width: 24, height: 24)
              if selected {
                Image(systemName: "checkmark")
                  .font(.system(size: 10, weight: .bold))
                  .foregroundStyle(option.rgb.foreground)
              }
            }
            .frame(width: 30, height: 30)
            .contentShape(.rect)
          }
          .buttonStyle(.plain)
          .accessibilityLabel(option.name)
          .accessibilityAddTraits(selected ? .isSelected : [])
          .help(option.name)
        }

        Divider().frame(height: 22)

        ColorPicker("Custom tile color", selection: customSelection, supportsOpacity: false)
          .labelsHidden()
          .fixedSize()
          .scaleEffect(1.5)
          .frame(width: 28, height: 28)
          .contentShape(.circle)
          .clipShape(.circle)
          .overlay {
            let paint = customColor ?? color.rgb

            Circle()
              .strokeBorder(.primary.opacity(customColor == nil ? 0.45 : 0.85), lineWidth: 1.5)
              .background {
                Circle()
                  .fill(paint.swatch)
              }
              .overlay {
                if customColor != nil {
                  Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(paint.foreground)
                }
              }
              .allowsHitTesting(false)
              .accessibilityHidden(true)
          }
          .frame(width: 30, height: 30)
          .accessibilityAddTraits(customColor != nil ? .isSelected : [])
      }
    }
  }
}
