import Foundation
import Security

enum T3CodeCredentials {
  static func read(for origin: URL) throws -> String {
    var query = key(for: origin)
    query[kSecReturnData as String] = true
    var result: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &result)
    guard status != errSecItemNotFound else {
      throw T3CodeClient.ConnectionError("Pair Terminal Deck with T3 Code in Settings.")
    }
    guard
      status == errSecSuccess,
      let data = result as? Data,
      let token = String(data: data, encoding: .utf8)
    else {
      throw T3CodeClient.ConnectionError("Couldn’t read the T3 Code connection from Keychain.")
    }
    return token
  }

  static func save(_ token: String, for origin: URL) throws {
    let query = key(for: origin)
    let value = [kSecValueData as String: Data(token.utf8)]
    var status = SecItemUpdate(query as CFDictionary, value as CFDictionary)
    if status == errSecItemNotFound {
      status = SecItemAdd(query.merging(value) { _, value in value } as CFDictionary, nil)
    }
    guard status == errSecSuccess else {
      throw T3CodeClient.ConnectionError("Couldn’t save the T3 Code connection in Keychain.")
    }
  }

  static func remove(for origin: URL) throws {
    let status = SecItemDelete(key(for: origin) as CFDictionary)
    guard status == errSecSuccess || status == errSecItemNotFound else {
      throw T3CodeClient.ConnectionError("Couldn’t remove the T3 Code connection from Keychain.")
    }
  }

  private static func key(for origin: URL) -> [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: "com.birkyboy.terminal-deck.t3-code",
      kSecAttrAccount as String: origin.absoluteString
    ]
  }
}
