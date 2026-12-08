import SwiftUI

struct CommandTileCard: View {
  var tile: CommandTile
  @Binding var isFavorite: Bool
  var edit: () -> Void
  var run: () -> Void

  private let cardShape = RoundedRectangle(cornerRadius: 24)

  var body: some View {
    let paint = tile.displayColor

    Button(action: tile.hasCommands ? run : edit) {
      VStack(alignment: .leading, spacing: 8) {
        Image(systemName: tile.symbolName)
          .font(.system(size: 19, weight: .semibold))
          .accessibilityHidden(true)
        Spacer(minLength: 0)
        Text(tile.title)
          .font(.headline)
          .lineLimit(2)
          .multilineTextAlignment(.leading)
      }
      .foregroundStyle(.white)
      .padding(15)
      .frame(maxWidth: .infinity, alignment: .leading)
      .frame(height: 117)
      .background(paint.swatch, in: cardShape)
      .contentShape(cardShape)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(tile.hasCommands ? "Run \(tile.title)" : "Edit \(tile.title)")
    .accessibilityAction(named: Text("Edit"), edit)
    .help(tile.note.isEmpty ? tile.commandPreview ?? tile.title : tile.note)
    .overlay(alignment: .topTrailing) {
      Toggle(isOn: $isFavorite) {
        Label("Favorite \(tile.title)", systemImage: "heart.fill")
          .labelStyle(.iconOnly)
          .font(.system(size: 20, weight: .semibold))
          .foregroundStyle(Color.white.opacity(isFavorite ? 1 : 0.55))
          .frame(width: 38, height: 38)
          .contentShape(.rect)
      }
      .toggleStyle(.button)
      .buttonStyle(.plain)
      .help(isFavorite ? "Remove from Favorites" : "Add to Favorites")
      .padding(8)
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
