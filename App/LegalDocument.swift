import Foundation

struct LegalDocument: Decodable {
  var lastUpdated: String
  var notice: String?
  var sections: [DocumentSection]

  struct DocumentSection: Decodable {
    var title: String
    var paragraphs: [String]
  }

  enum Kind: String, Identifiable {
    case privacyPolicy = "PrivacyPolicy"
    case termsAndConditions = "TermsAndConditions"

    var id: Self { self }

    var title: String {
      switch self {
      case .privacyPolicy: "Privacy Policy"
      case .termsAndConditions: "Terms and Conditions"
      }
    }

    func load(in bundle: Bundle = .main) -> LegalDocument? {
      let resources = bundle.urls(forResourcesWithExtension: "json", subdirectory: nil) ?? []
      let nestedResources = bundle.urls(forResourcesWithExtension: "json", subdirectory: "Resources") ?? []
      let filenamePattern = "^\(rawValue)-[0-9]{4}-[0-9]{2}-[0-9]{2}\\.json$"
      let revisions = (resources + nestedResources).filter {
        $0.lastPathComponent.range(of: filenamePattern, options: .regularExpression) != nil
      }

      // ISO dates in the filenames sort in revision order.
      guard
        let latest = revisions.max(by: { $0.lastPathComponent < $1.lastPathComponent }),
        let data = try? Data(contentsOf: latest),
        let document = try? JSONDecoder().decode(LegalDocument.self, from: data),
        !document.sections.isEmpty
      else {
        return nil
      }
      return document
    }
  }
}
