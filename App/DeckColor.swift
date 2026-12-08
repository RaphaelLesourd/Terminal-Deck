import AppKit
import Foundation
import SwiftUI

struct DeckColor: Codable {
  static let tintPreferenceKey = "appTint"

  var red: Double
  var green: Double
  var blue: Double

  var relativeLuminance: Double {
    0.2126 * linearComponent(red)
      + 0.7152 * linearComponent(green)
      + 0.0722 * linearComponent(blue)
  }

  private func linearComponent(_ value: Double) -> Double {
    if value <= 0.04045 {
      return value / 12.92
    }
    return pow((value + 0.055) / 1.055, 2.4)
  }
}

extension DeckColor {
  init?(swatch: Color) {
    guard let rgb = NSColor(swatch).usingColorSpace(.sRGB) else { return nil }
    self.init(red: rgb.redComponent, green: rgb.greenComponent, blue: rgb.blueComponent)
  }

  init?(hex: String) {
    guard hex.count == 6, let value = UInt32(hex, radix: 16) else { return nil }
    self.init(
      red: Double((value >> 16) & 255) / 255,
      green: Double((value >> 8) & 255) / 255,
      blue: Double(value & 255) / 255
    )
  }

  var hex: String {
    let channels = [red, green, blue].map { Int((min(max($0, 0), 1) * 255).rounded()) }
    return String(format: "%02X%02X%02X", channels[0], channels[1], channels[2])
  }

  var swatch: Color {
    Color(.sRGB, red: red, green: green, blue: blue)
  }

  var foreground: Color {
    // At this luminance the contrast ratios for black and white meet.
    relativeLuminance >= 0.179 ? .black : .white
  }

  var playGlyph: Color {
    guard relativeLuminance > 0.30 else { return swatch }

    // Keep the hue while capping brightness for contrast against white.
    let scale = 0.58 / max(red, green, blue)
    return Color(.sRGB, red: red * scale, green: green * scale, blue: blue * scale)
  }
}
