import Foundation
import SwiftUI

struct LegalDocumentSheet: View {
  var kind: LegalDocument.Kind
  var document: LegalDocument?

  @Environment(\.dismiss) private var dismiss

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text(kind.title)
        .font(.title2)
        .accessibilityAddTraits(.isHeader)

      if let document {
        VStack(alignment: .leading, spacing: 4) {
          Text("Last updated \(document.lastUpdated)")
          if let notice = document.notice {
            Text(notice)
          }
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
      }

      ScrollView {
        VStack(alignment: .leading, spacing: 18) {
          if let document {
            ForEach(document.sections.indices, id: \.self) { index in
              let section = document.sections[index]
              VStack(alignment: .leading, spacing: 8) {
                Text(section.title)
                  .font(.headline)
                  .accessibilityAddTraits(.isHeader)

                ForEach(section.paragraphs.indices, id: \.self) { index in
                  let paragraph = section.paragraphs[index]
                  Text((try? AttributedString(markdown: paragraph)) ?? AttributedString(paragraph))
                }
              }
            }
          } else {
            Text("This document is unavailable. Email \(TerminalDeckSupport.email) for a copy.")
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .textSelection(.enabled)
      }

      Button("Close") { dismiss() }
        .keyboardShortcut(.cancelAction)
        .frame(maxWidth: .infinity, alignment: .trailing)
    }
    .padding(24)
    .frame(width: 475, height: 420)
  }
}
