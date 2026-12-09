import SwiftUI

struct CommandTileCard: View {
  var tile: CommandTile
  @Binding var isFavorite: Bool
  var edit: () -> Void
  var run: () -> Void

  static let shape = RoundedRectangle(cornerRadius: 14)

  var body: some View {
    let header = tile.displayColor.commandCardHeader
    let footer = header.commandCardFooter
    let headerForeground = header.commandCardForeground

    Button(action: tile.hasCommands ? run : edit) {
      VStack(spacing: 0) {
        HStack(spacing: 8) {
          Image(systemName: tile.symbolName)
            .font(.system(size: 16, weight: .semibold))
            .frame(width: 20)
            .layoutPriority(1)
            .accessibilityHidden(true)
          Text(tile.title)
            .font(.headline)
            .lineLimit(1)
        }
        .padding(.leading, 12)
        .padding(.trailing, 42)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .foregroundStyle(headerForeground)
        .background(header.swatch)

        Text(verbatim: tile.commands)
          .font(.system(.body, design: .monospaced))
          .lineLimit(1)
          .truncationMode(.tail)
          .padding(.horizontal, 12)
          .frame(maxWidth: .infinity, minHeight: 34, alignment: .leading)
          .foregroundStyle(footer.commandCardForeground)
          .background(footer.swatch)
      }
      .clipShape(Self.shape)
      .contentShape(Self.shape)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(tile.hasCommands ? "Run \(tile.title)" : "Edit \(tile.title)")
    .accessibilityAction(named: Text("Edit"), edit)
    .help(Text(verbatim: tile.hasCommands ? tile.commands : tile.note))
    .overlay(alignment: .topTrailing) {
      Toggle(isOn: $isFavorite) {
        Label("Favorite \(tile.title)", systemImage: isFavorite ? "heart.fill" : "heart")
          .labelStyle(.iconOnly)
          .font(.system(size: 16, weight: .semibold))
          .foregroundStyle(headerForeground)
          .frame(width: 38, height: 44)
          .contentShape(.rect)
      }
      .toggleStyle(.button)
      .buttonStyle(.plain)
      .help(isFavorite ? "Remove from Favorites" : "Add to Favorites")
      .padding(.trailing, 3)
    }
  }
}

struct TileBadge: View {
  var symbolName: String
  var color: DeckColor
  var size: CGFloat = 34

  var body: some View {
    Image(systemName: symbolName)
      .font(.system(size: size * 0.44, weight: .semibold))
      .foregroundStyle(.white)
      .frame(width: size, height: size)
      .background(color.swatch, in: .rect(cornerRadius: size * 0.26))
      .accessibilityHidden(true)
  }
}

private extension DeckColor {
  var commandCardForeground: Color {
    let whiteContrast = 1.05 / (relativeLuminance + 0.05)
    return whiteContrast >= 4.5 ? .white : .black
  }

  var commandCardHeader: DeckColor {
    let brightest = max(red, green, blue)
    let spread = brightest - min(red, green, blue)

    guard spread > 0 else {
      let gray = max(brightest, 0.36)
      return DeckColor(red: gray, green: gray, blue: gray)
    }

    let brightness = max(brightest, 0.84)
    let saturation = min(1, spread / brightest * 1.15)
    let scale = brightness * saturation / spread

    return DeckColor(
      red: brightness - (brightest - red) * scale,
      green: brightness - (brightest - green) * scale,
      blue: brightness - (brightest - blue) * scale
    )
  }

  var commandCardFooter: DeckColor {
    DeckColor(red: red * 0.43, green: green * 0.43, blue: blue * 0.43)
  }
}
