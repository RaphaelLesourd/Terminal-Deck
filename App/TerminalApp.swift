import AppKit
import Carbon
import Foundation
import Security

enum TerminalApp: String, CaseIterable, Identifiable {
  case terminal
  case iTerm2
  case ghostty
  case t3Code

  static let preferenceKey = "preferredTerminal"

  var id: String { rawValue }

  var name: String {
    switch self {
    case .terminal: "Apple Terminal"
    case .iTerm2: "iTerm2"
    case .ghostty: "Ghostty"
    case .t3Code: "T3 Code"
    }
  }

  private var bundleIdentifier: String {
    switch self {
    case .terminal: "com.apple.Terminal"
    case .iTerm2: "com.googlecode.iterm2"
    case .ghostty: "com.mitchellh.ghostty"
    case .t3Code: "com.t3tools.t3code"
    }
  }

  var availabilityIssue: String? {
    if self == .t3Code { return nil }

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

    var commands = tile.commands
      .replacingOccurrences(of: "\r\n", with: "\n")
      .replacingOccurrences(of: "\r", with: "\n")
    // Each terminal handoff submits the input, so drop any final pasted line breaks.
    while commands.last == "\n" {
      commands.removeLast()
    }

    if self == .t3Code {
      let data = UserDefaults.standard.data(forKey: T3CodeDestination.preferenceKey)
      guard let destination = T3CodeDestination.decode(data) else {
        throw .t3Code("Pair Terminal Deck with T3 Code and select a terminal pane.")
      }
      do {
        try await T3CodeClient.run(commands, at: destination)
      } catch {
        throw .t3Code(error.localizedDescription)
      }
      return
    }

    if let issue = availabilityIssue {
      throw TerminalHandoffError.appUnavailable(name, issue)
    }

    let application = try await openIfNeeded()

    // Escape the AppleScript string literal without changing what the shell receives.
    let quotedCommand = commands
      .replacingOccurrences(of: "\\", with: "\\\\")
      .replacingOccurrences(of: "\"", with: "\\\"")
      .replacingOccurrences(of: "\n", with: "\\n")
      .replacingOccurrences(of: "\t", with: "\\t")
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
      end tell
      """
    case .t3Code:
      return
    }

    guard let script = NSAppleScript(source: source) else {
      throw TerminalHandoffError.handoffFailed(name, nil)
    }

    var errorInfo: NSDictionary?
    _ = script.executeAndReturnError(&errorInfo)
    if let errorInfo {
      let number = errorInfo[NSAppleScript.errorNumber] as? Int
      if let number,
         number == Int(errAEEventNotPermitted) || number == Int(errAEEventWouldRequireUserConsent) {
        if let issue = automationSigningIssue {
          throw .handoffFailed(name, issue)
        }
        throw .permissionDenied(name, number)
      }
      let message = errorInfo[NSAppleScript.errorMessage] as? String
      throw TerminalHandoffError.handoffFailed(name, message)
    }
    application.activate()
  }

  private var automationSigningIssue: String? {
    let usageDescription = Bundle.main.object(forInfoDictionaryKey: "NSAppleEventsUsageDescription") as? String
    if usageDescription?.isEmpty != false {
      return "This Terminal Deck build is missing its Automation permission description."
    }

    guard let task = SecTaskCreateFromSelf(nil) else { return nil }
    let sandboxed = SecTaskCopyValueForEntitlement(
      task,
      "com.apple.security.app-sandbox" as CFString,
      nil
    ) as? Bool == true
    guard sandboxed else { return nil }

    let appleEventsEnabled = SecTaskCopyValueForEntitlement(
      task,
      "com.apple.security.automation.apple-events" as CFString,
      nil
    ) as? Bool == true
    guard appleEventsEnabled else {
      return "This Terminal Deck build was signed without the Apple Events entitlement."
    }

    let allowedApps = SecTaskCopyValueForEntitlement(
      task,
      "com.apple.security.temporary-exception.apple-events" as CFString,
      nil
    ) as? [String] ?? []
    let scriptingTargets = SecTaskCopyValueForEntitlement(
      task,
      "com.apple.security.scripting-targets" as CFString,
      nil
    ) as? [String: [String]] ?? [:]
    guard
      allowedApps.contains(bundleIdentifier) ||
        scriptingTargets[bundleIdentifier]?.isEmpty == false
    else {
      return "This Terminal Deck build was signed without sandbox access to \(name)."
    }
    return nil
  }

  @MainActor
  private func openIfNeeded() async throws(TerminalHandoffError) -> NSRunningApplication {
    let identifier = bundleIdentifier
    if let application = NSRunningApplication.runningApplications(withBundleIdentifier: identifier).first {
      return application
    }
    guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: identifier) else {
      throw TerminalHandoffError.appUnavailable(name, "Not Installed")
    }

    let configuration = NSWorkspace.OpenConfiguration()
    configuration.activates = false
    do {
      return try await NSWorkspace.shared.openApplication(at: url, configuration: configuration)
    } catch {
      throw TerminalHandoffError.handoffFailed(name, "Couldn’t open \(name). \(error.localizedDescription)")
    }
  }
}

enum TerminalHandoffError: LocalizedError {
  case appUnavailable(String, String)
  case permissionDenied(String, Int)
  case handoffFailed(String, String?)
  case t3Code(String)

  var errorDescription: String? {
    switch self {
    case .appUnavailable(let app, let issue):
      "\(app) (\(issue)). Install a supported version or choose another terminal in Terminal Deck Settings."
    case .permissionDenied(let app, let code):
      "macOS denied the command to \(app) (Apple Events error \(code)). Check Terminal Deck under Privacy & Security → Automation."
    case .handoffFailed(let app, let message):
      message ?? "Terminal Deck couldn’t send commands to \(app)."
    case .t3Code(let message):
      message
    }
  }
}
