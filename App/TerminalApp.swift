import AppKit
import Carbon
import Dispatch
import Foundation

enum TerminalApp: String, CaseIterable, Identifiable {
  case terminal
  case iTerm2
  case ghostty

  static let preferenceKey = "preferredTerminal"

  var id: String { rawValue }

  var name: String {
    switch self {
    case .terminal: "Apple Terminal"
    case .iTerm2: "iTerm2"
    case .ghostty: "Ghostty"
    }
  }

  private var bundleIdentifier: String {
    switch self {
    case .terminal: "com.apple.Terminal"
    case .iTerm2: "com.googlecode.iterm2"
    case .ghostty: "com.mitchellh.ghostty"
    }
  }

  var availabilityIssue: String? {
    guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) else {
      return "Not Installed"
    }

    if self == .ghostty {
      let version = Bundle(url: url)?.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
      if let version, version.compare("1.3", options: .numeric) == .orderedAscending {
        return "Requires Version 1.3 or Later"
      }
    }

    return nil
  }

  static func recognize(bundleAt url: URL) -> Self? {
    guard url.isFileURL, url.pathExtension.lowercased() == "app" else { return nil }

    let accessing = url.startAccessingSecurityScopedResource()
    defer {
      if accessing { url.stopAccessingSecurityScopedResource() }
    }

    guard let identifier = Bundle(url: url)?.bundleIdentifier else { return nil }
    return allCases.first { $0.bundleIdentifier == identifier }
  }

  @MainActor
  func run(_ tile: CommandTile) async throws(TerminalHandoffError) {
    guard tile.hasCommands else { return }

    if let issue = availabilityIssue {
      throw TerminalHandoffError.appUnavailable(name, issue)
    }

    try await requestAutomationAccess()

    let commands = tile.commands
      .replacingOccurrences(of: "\r\n", with: "\n")
      .replacingOccurrences(of: "\r", with: "\n")
    // Only the Base64 alphabet enters the script literal. The final dot preserves
    // trailing newlines through shell command substitution.
    let payload = Data(commands.utf8).base64EncodedString()
    let command = #"/bin/zsh -lc 'script=$(/usr/bin/printf %s \#(payload) | /usr/bin/base64 -D; /usr/bin/printf .); eval "${script%.}"'"#
    let quotedCommand = command.replacingOccurrences(of: "\"", with: "\\\"")
    let source: String
    switch self {
    case .terminal:
      source = """
      tell application id "\(bundleIdentifier)"
        if exists front window then
          do script "\(quotedCommand)" in selected tab of front window
        else
          do script "\(quotedCommand)"
        end if
        activate
      end tell
      """
    case .iTerm2:
      source = """
      tell application id "\(bundleIdentifier)"
        if (count of windows) > 0 then
          set commandWindow to current window
        else
          set commandWindow to (create window with default profile)
        end if
        tell current session of commandWindow
          write text "\(quotedCommand)"
        end tell
        activate
      end tell
      """
    case .ghostty:
      source = """
      tell application id "\(bundleIdentifier)"
        if (count of windows) > 0 then
          set commandTerminal to focused terminal of selected tab of front window
          input text "\(quotedCommand)" to commandTerminal
          send key "enter" to commandTerminal
        else
          set configurationRecord to new surface configuration
          set initial input of configurationRecord to "\(quotedCommand)" & return
          new window with configuration configurationRecord
        end if
        activate
      end tell
      """
    }

    guard let script = NSAppleScript(source: source) else {
      throw TerminalHandoffError.handoffFailed(name, nil)
    }

    var errorInfo: NSDictionary?
    _ = script.executeAndReturnError(&errorInfo)
    if let errorInfo {
      let number = errorInfo[NSAppleScript.errorNumber] as? Int
      if number == Int(errAEEventNotPermitted) {
        throw TerminalHandoffError.permissionDenied(name)
      }
      let message = errorInfo[NSAppleScript.errorMessage] as? String
      throw TerminalHandoffError.handoffFailed(name, message)
    }
  }

  @MainActor
  private func requestAutomationAccess() async throws(TerminalHandoffError) {
    let identifier = bundleIdentifier
    var status = await Self.automationPermission(for: identifier)
    if status == procNotFound {
      guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: identifier) else {
        throw TerminalHandoffError.appUnavailable(name, "Not Installed")
      }

      let configuration = NSWorkspace.OpenConfiguration()
      configuration.activates = false
      do {
        _ = try await NSWorkspace.shared.openApplication(at: url, configuration: configuration)
      } catch {
        throw TerminalHandoffError.handoffFailed(name, "Couldn’t open \(name). \(error.localizedDescription)")
      }

      status = await Self.automationPermission(for: identifier)
    }

    switch status {
    case OSStatus(noErr):
      return
    case OSStatus(errAEEventNotPermitted), OSStatus(errAEEventWouldRequireUserConsent):
      throw TerminalHandoffError.permissionDenied(name)
    default:
      throw TerminalHandoffError.handoffFailed(name, "Couldn’t check Automation access for \(name) (macOS error \(status)).")
    }
  }

  private static func automationPermission(for identifier: String) async -> OSStatus {
    await withCheckedContinuation { continuation in
      // The call can wait for the user to respond to the system prompt.
      DispatchQueue.global(qos: .userInitiated).async {
        let target = NSAppleEventDescriptor(bundleIdentifier: identifier)
        let status = AEDeterminePermissionToAutomateTarget(
          target.aeDesc,
          AEEventClass(typeWildCard),
          AEEventID(typeWildCard),
          true
        )
        continuation.resume(returning: status)
      }
    }
  }
}

enum TerminalHandoffError: LocalizedError {
  case appUnavailable(String, String)
  case permissionDenied(String)
  case handoffFailed(String, String?)

  var errorDescription: String? {
    switch self {
    case .appUnavailable(let app, let issue):
      "\(app) (\(issue)). Install a supported version or choose another terminal in Terminal Deck Settings."
    case .permissionDenied(let app):
      "In System Settings under Privacy & Security → Automation, expand Terminal Deck and turn on \(app). If Terminal Deck is missing, click a tile again to request access."
    case .handoffFailed(let app, let message):
      message ?? "Terminal Deck couldn’t send commands to \(app)."
    }
  }
}
