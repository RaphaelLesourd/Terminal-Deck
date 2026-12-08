import AppKit
import Dispatch
import Foundation
import SwiftUI

struct CommandSearchField: NSViewRepresentable {
  @Binding var text: String
  var focusRequest: Int
  var moveSelection: (Int) -> Void
  var submit: () -> Void
  var cancel: () -> Void

  func makeNSView(context: Context) -> NSSearchField {
    let field = NSSearchField()
    field.placeholderString = "Search commands"
    field.setAccessibilityLabel("Search commands")
    field.delegate = context.coordinator
    field.target = context.coordinator
    field.action = #selector(Coordinator.updateText(_:))
    return field
  }

  func updateNSView(_ field: NSSearchField, context: Context) {
    let coordinator = context.coordinator
    coordinator.parent = self
    if field.stringValue != text { field.stringValue = text }

    if coordinator.focusRequest != focusRequest {
      coordinator.focusRequest = focusRequest
      DispatchQueue.main.async { [weak field] in
        guard let field, let window = field.window else { return }
        window.makeFirstResponder(field)
        field.selectText(nil)
      }
    }
  }

  func makeCoordinator() -> Coordinator {
    Coordinator(parent: self)
  }

  final class Coordinator: NSObject, NSSearchFieldDelegate {
    var parent: CommandSearchField
    var focusRequest: Int?

    init(parent: CommandSearchField) {
      self.parent = parent
    }

    @objc func updateText(_ field: NSSearchField) {
      parent.text = field.stringValue
    }

    func controlTextDidChange(_ notification: Notification) {
      if let field = notification.object as? NSSearchField { updateText(field) }
    }

    func control(
      _ control: NSControl,
      textView: NSTextView,
      doCommandBy commandSelector: Selector
    ) -> Bool {
      guard !textView.hasMarkedText() else { return false }
      switch commandSelector {
      case #selector(NSResponder.moveUp(_:)):
        parent.moveSelection(-1)
      case #selector(NSResponder.moveDown(_:)):
        parent.moveSelection(1)
      case #selector(NSResponder.insertNewline(_:)):
        parent.submit()
      case #selector(NSResponder.cancelOperation(_:)):
        parent.cancel()
      default:
        return false
      }
      return true
    }
  }
}
