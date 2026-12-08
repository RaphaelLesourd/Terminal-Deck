import SwiftUI

struct CommandTileCard: View {
  var tile: CommandTile
  var edit: () -> Void
  var run: () -> Void

  private let cardShape = RoundedRectangle(cornerRadius: 24)

  var body: some View {
    let paint = tile.displayColor

    Button(action: tile.hasCommands ? run : edit) {
      ZStack(alignment: .topTrailing) {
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

        if tile.hasCommands {
          Image(systemName: "play.fill")
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(paint.playGlyph)
            .frame(width: 30, height: 30)
            .background(.white, in: .circle)
            .padding(12)
            .accessibilityHidden(true)
        }
      }
    }
    .buttonStyle(.plain)
    .accessibilityLabel(tile.hasCommands ? "Run \(tile.title)" : "Edit \(tile.title)")
    .accessibilityAction(named: Text("Edit"), edit)
    .help(tile.note.isEmpty ? tile.commandPreview ?? tile.title : tile.note)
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
