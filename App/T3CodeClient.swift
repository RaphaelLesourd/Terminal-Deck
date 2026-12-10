import Foundation

struct T3CodeClient {
  private static let session: URLSession = {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.timeoutIntervalForRequest = 12
    configuration.timeoutIntervalForResource = 15
    configuration.httpShouldSetCookies = false
    return URLSession(configuration: configuration, delegate: NoRedirects(), delegateQueue: nil)
  }()

  static func pair(_ link: String) async throws -> (origin: URL, token: String) {
    var components = URLComponents(string: link.trimmingCharacters(in: .whitespacesAndNewlines))
    if components?.scheme == "t3code",
       let nested = components?.queryItems?.first(where: { $0.name == "pairingUrl" })?.value {
      components = URLComponents(string: nested)
    }

    var fragment = URLComponents()
    fragment.percentEncodedQuery = components?.percentEncodedFragment
    guard
      var origin = components,
      let token = fragment.queryItems?.first(where: { $0.name == "token" })?.value,
      !token.isEmpty,
      origin.user == nil,
      origin.password == nil
    else {
      throw ConnectionError("Paste the pairing URL printed by T3 Code.")
    }
    origin.path = ""
    origin.query = nil
    origin.fragment = nil
    guard
      let url = origin.url,
      isSupportedOrigin(url)
    else {
      throw ConnectionError("Use an HTTPS pairing URL or a loopback URL for T3 Code on this Mac.")
    }

    var form = URLComponents()
    form.queryItems = [
      URLQueryItem(name: "grant_type", value: "urn:ietf:params:oauth:grant-type:token-exchange"),
      URLQueryItem(name: "subject_token", value: token),
      URLQueryItem(name: "subject_token_type", value: "urn:t3:params:oauth:token-type:environment-bootstrap"),
      URLQueryItem(name: "requested_token_type", value: "urn:ietf:params:oauth:token-type:access_token"),
      URLQueryItem(name: "scope", value: "terminal:read terminal:operate"),
      URLQueryItem(name: "client_label", value: "Terminal Deck"),
      URLQueryItem(name: "client_device_type", value: "desktop"),
      URLQueryItem(name: "client_os", value: "macOS")
    ]
    var request = URLRequest(url: url.appending(path: "/oauth/token"))
    request.httpMethod = "POST"
    request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
    request.httpBody = form.percentEncodedQuery?
      .replacingOccurrences(of: "+", with: "%2B")
      .data(using: .utf8)
    let response: AccessToken = try await requestJSON(request, step: .pairing)
    guard
      response.token_type == "Bearer",
      Set(response.scope.split(separator: " ")).isSuperset(of: ["terminal:read", "terminal:operate"])
    else {
      throw ConnectionError("Create a new pairing link with both terminal read and terminal operate access.")
    }
    return (url, response.access_token)
  }

  static func panes(at origin: URL, token: String) async throws -> [T3CodePane] {
    try await withSocket(at: origin, token: token) { socket in
      try await runningPanes(on: socket)
    }
  }

  static func run(_ commands: String, at destination: T3CodeDestination) async throws {
    guard let selectedPane = destination.pane else {
      throw ConnectionError("Choose a T3 Code terminal pane in Settings.")
    }
    let token = try T3CodeCredentials.read(for: destination.origin)
    let command = commands.replacingOccurrences(of: "\n", with: "\r") + "\r"
    guard command.utf16.count <= 65_536 else {
      throw ConnectionError("This tile is too large to send to T3 Code in one command.")
    }

    try await withSocket(at: destination.origin, token: token) { socket in
      let available = try await runningPanes(on: socket)
      guard
        let livePane = available.first(where: { $0.id == selectedPane.id }),
        let pid = livePane.pid
      else {
        throw ConnectionError("The selected T3 Code terminal has closed. Choose a running pane in Settings.")
      }
      guard !livePane.hasRunningSubprocess else {
        throw ConnectionError("The selected T3 Code terminal is busy. Wait until it returns to a shell prompt.")
      }

      try await send(
        Request(
          id: "2",
          tag: "terminal.write",
          payload: TerminalWrite(
            threadId: livePane.threadId,
            terminalId: livePane.terminalId,
            data: command,
            expectedPid: pid
          )
        ),
        on: socket
      )
      while true {
        let reply = try await receive(from: socket)
        guard reply.requestId == "2", reply.tag == "Exit" else { continue }
        guard reply.exit?.tag == "Success" else {
          throw ConnectionError("T3 Code couldn’t write to the selected terminal. Check the pane and pairing in Settings.")
        }
        return
      }
    }
  }

  private static func runningPanes(on socket: URLSessionWebSocketTask) async throws -> [T3CodePane] {
    try await send(Request(id: "1", tag: "subscribeTerminalMetadata", payload: EmptyPayload()), on: socket)
    while true {
      let reply = try await receive(from: socket)
      guard reply.requestId == "1" else { continue }
      if let snapshot = reply.values?.first(where: { $0.type == "snapshot" }) {
        return snapshot.terminals.filter { $0.status == "running" && $0.pid != nil }
      }
      if reply.tag == "Exit" {
        throw ConnectionError("T3 Code couldn’t list terminals. Check the pairing or update T3 Code.")
      }
    }
  }

  private static func withSocket<T>(
    at origin: URL,
    token: String,
    operation: (URLSessionWebSocketTask) async throws -> T
  ) async throws -> T {
    guard
      isSupportedOrigin(origin),
      var components = URLComponents(url: origin, resolvingAgainstBaseURL: false)
    else {
      throw ConnectionError("The T3 Code address must use HTTPS or a loopback address.")
    }

    let ticket = try await socketTicket(at: origin, token: token)

    components.scheme = components.scheme == "https" ? "wss" : "ws"
    components.path = "/ws"
    components.queryItems = [
      URLQueryItem(name: "orchestrationProtocol", value: "2"),
      URLQueryItem(name: "wsTicket", value: ticket.ticket)
    ]
    guard let url = components.url else {
      throw ConnectionError("Couldn’t open the T3 Code connection.")
    }

    let socket = session.webSocketTask(with: url)
    socket.resume()
    let deadline = Task {
      try await Task.sleep(for: .seconds(15))
      socket.cancel(with: .goingAway, reason: nil)
    }
    defer {
      deadline.cancel()
      socket.cancel(with: .normalClosure, reason: nil)
    }
    do {
      return try await operation(socket)
    } catch let error as ConnectionError {
      throw error
    } catch {
      throw ConnectionError("Couldn’t complete the connection to T3 Code. Check that the host is running and the pairing is current.")
    }
  }

  private static func send(_ message: some Encodable, on socket: URLSessionWebSocketTask) async throws {
    let encoded = try JSONEncoder().encode(message)
    try await socket.send(.string(String(decoding: encoded, as: UTF8.self)))
  }

  private static func receive(from socket: URLSessionWebSocketTask) async throws -> Reply {
    let data: Data
    switch try await socket.receive() {
    case .data(let bytes):
      data = bytes
    case .string(let text):
      data = Data(text.utf8)
    @unknown default:
      throw ConnectionError("T3 Code sent an unsupported response.")
    }
    return try JSONDecoder().decode(Reply.self, from: data)
  }

  private static func socketTicket(at origin: URL, token: String) async throws -> SocketTicket {
    let legacyURL = origin.appending(path: "/api/auth/websocket-ticket")
    var request = URLRequest(url: legacyURL.appending(path: "rpc"))
    request.httpMethod = "POST"
    request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
    do {
      return try await requestJSON(request, step: .terminalConnection)
    } catch let error as ConnectionError where error.status == 404 {
      // Older T3 Code hosts issue RPC tickets at the original endpoint.
      request.url = legacyURL
      return try await requestJSON(request, step: .terminalConnection)
    }
  }

  private static func requestJSON<T: Decodable>(
    _ request: URLRequest,
    step: ConnectionStep
  ) async throws -> T {
    let data: Data
    let response: URLResponse
    do {
      (data, response) = try await session.data(for: request)
    } catch {
      throw ConnectionError("Couldn’t reach the T3 Code host. Check the address and make sure T3 Code is running.")
    }
    guard let status = (response as? HTTPURLResponse)?.statusCode else {
      throw ConnectionError("The T3 Code host sent an invalid response.")
    }
    switch status {
    case 200..<300:
      do {
        return try JSONDecoder().decode(T.self, from: data)
      } catch {
        throw ConnectionError("The T3 Code host sent a response this version of Terminal Deck doesn’t support.")
      }
    case 400, 401, 403:
      if step == .pairing {
        throw ConnectionError("T3 Code rejected the pairing link (HTTP \(status)). Create a fresh link with terminal read and operate access.")
      }
      throw ConnectionError("T3 Code rejected the saved session (HTTP \(status)). Create a fresh pairing link and pair again.")
    case 404:
      throw ConnectionError(
        "The T3 Code host is missing the \(step.endpointName) (HTTP 404). Check the host address and update T3 Code.",
        status: status
      )
    default:
      throw ConnectionError("The T3 Code \(step.endpointName) returned HTTP \(status).")
    }
  }

  private static func isSupportedOrigin(_ url: URL) -> Bool {
    guard
      let host = url.host(percentEncoded: false)?.lowercased(),
      !host.isEmpty,
      url.user == nil,
      url.password == nil
    else { return false }
    return url.scheme == "https" ||
      (url.scheme == "http" && ["localhost", "127.0.0.1", "::1", "[::1]"].contains(host))
  }

  struct ConnectionError: LocalizedError {
    var message: String
    var status: Int?

    init(_ message: String, status: Int? = nil) {
      self.message = message
      self.status = status
    }

    var errorDescription: String? { message }
  }
}

private extension T3CodeClient {
  enum ConnectionStep {
    case pairing
    case terminalConnection

    var endpointName: String {
      switch self {
      case .pairing: "pairing endpoint"
      case .terminalConnection: "terminal ticket endpoint"
      }
    }
  }

  final class NoRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(
      _ session: URLSession,
      task: URLSessionTask,
      willPerformHTTPRedirection response: HTTPURLResponse,
      newRequest request: URLRequest,
      completionHandler: @escaping @Sendable (URLRequest?) -> Void
    ) {
      completionHandler(nil)
    }
  }

  struct AccessToken: Decodable {
    var access_token: String
    var token_type: String
    var scope: String
  }

  struct SocketTicket: Decodable {
    var ticket: String
  }

  struct EmptyPayload: Encodable {}

  struct Request<Payload: Encodable>: Encodable {
    let _tag = "Request"
    var id: String
    var tag: String
    var payload: Payload
    let headers: [[String]] = []
  }

  struct TerminalWrite: Encodable {
    var threadId: String
    var terminalId: String
    var data: String
    var expectedPid: Int
  }

  struct Reply: Decodable {
    var tag: String
    var requestId: String?
    var values: [Snapshot]?
    var exit: Exit?

    enum CodingKeys: String, CodingKey {
      case tag = "_tag"
      case requestId, values, exit
    }

    struct Exit: Decodable {
      var tag: String

      enum CodingKeys: String, CodingKey {
        case tag = "_tag"
      }
    }

    struct Snapshot: Decodable {
      var type: String
      var terminals: [T3CodePane]

      enum CodingKeys: CodingKey {
        case type, terminals
      }

      init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        type = try values.decode(String.self, forKey: .type)
        terminals = try values.decodeIfPresent([T3CodePane].self, forKey: .terminals) ?? []
      }
    }
  }
}
