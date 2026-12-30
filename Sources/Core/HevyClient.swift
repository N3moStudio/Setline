import Foundation

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

struct HevyUploadResult {
  var created = 0
  var skipped = 0
  var createdWorkoutIDs = Set<UUID>()
}

/// One user-initiated transfer using the account holder's personal key.
/// No persisted credentials, shared cookies, redirects, analytics or background sync.
struct HevyClient {
  enum Scope: String { case routines, workouts }
  typealias Transport = (URLRequest) async throws -> (Data, Int)

  private let key: String
  private let transport: Transport

  init(apiKey: String, transport: Transport? = nil) throws {
    guard let key = apiKey.nonBlank, key.utf8.count <= 512,
      key.utf8.allSatisfy({ (33...126).contains($0) })
    else { throw TransferError("Enter your personal Hevy API key.") }
    self.key = key
    self.transport = transport ?? Self.send
  }

  private final class NoRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(
      _ session: URLSession, task: URLSessionTask,
      willPerformHTTPRedirection response: HTTPURLResponse,
      newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void
    ) {
      completionHandler(nil)
    }
  }

  private static func send(_ request: URLRequest) async throws -> (Data, Int) {
    let config = URLSessionConfiguration.ephemeral
    config.urlCache = nil
    config.httpCookieStorage = nil
    config.urlCredentialStorage = nil
    config.timeoutIntervalForRequest = 30
    config.timeoutIntervalForResource = 60
    let session = URLSession(configuration: config, delegate: NoRedirects(), delegateQueue: nil)
    defer { session.invalidateAndCancel() }
    let (body, response) = try await session.data(for: request)
    guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
    return (body, http.statusCode)
  }

  private func request(_ path: String, body: Data? = nil) async throws -> Data {
    try Task.checkCancellation()
    // Only hardcoded resource paths and integer pagination are used here.
    guard let url = URL(string: "https://api.hevyapp.com/v1/" + path) else {
      throw TransferError("Cannot open the Hevy API.")
    }
    var request = URLRequest(
      url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
    request.setValue(key, forHTTPHeaderField: "api-key")
    request.setValue("application/json", forHTTPHeaderField: "Accept")
    if let body {
      request.httpMethod = "POST"
      request.setValue("application/json", forHTTPHeaderField: "Content-Type")
      request.httpBody = body
    }
    let data: Data
    let status: Int
    do { (data, status) = try await transport(request) } catch {
      // Network errors can embed private request metadata. Never forward them to the UI.
      throw TransferError("Hevy didn’t confirm the request. Check your connection.")
    }
    switch status {
    case body == nil ? 200 : 201: return data
    case 401, 403:
      throw TransferError(
        "Hevy denied access. Check your personal key, Pro membership and account limits.")
    case 429: throw TransferError("Hevy’s request limit was reached. Try again later.")
    case 400, 422: throw TransferError("Hevy rejected the data. Check the exercises and sets.")
    default: throw TransferError("Hevy didn’t confirm the request (HTTP \(status)).")
    }
  }

  private struct Page: Decodable {
    let page: Int
    let page_count: Int
    let workouts: [HevyRecord]?
    let routines: [HevyRecord]?
    let exercise_templates: [HevyTemplate]?
  }

  private func pages<Item>(_ path: String, size: Int, read: (Page) -> [Item]?) async throws
    -> [Item]
  {
    var index = 1
    var byteCount = 0
    var records = [Item]()
    while true {
      let bytes = try await request("\(path)?page=\(index)&pageSize=\(size)")
      byteCount += bytes.count
      guard byteCount <= 32 * 1024 * 1024 else {
        throw TransferError(
          "This Hevy library is too large to transfer at once. Use a smaller file.")
      }
      guard let page = try? JSONDecoder().decode(Page.self, from: bytes),
        page.page == index, (0...1_000).contains(page.page_count),
        let items = read(page), items.count <= size,
        !items.isEmpty || (index == 1 && page.page_count <= 1)
      else { throw TransferError("Hevy returned an incomplete list. Try again before continuing.") }
      records += items
      if index >= page.page_count { return records }
      index += 1
    }
  }

  private func records(_ scope: Scope) async throws -> [HevyRecord] {
    let records = try await pages(scope.rawValue, size: 10) {
      scope == .routines ? $0.routines : $0.workouts
    }
    guard Set(records.map(\.id)).count == records.count else {
      throw TransferError("The Hevy library changed during transfer. Refresh and try again.")
    }
    return records
  }

  private func mapping(_ library: [Exercise]) async throws -> HevyMapping {
    let templates = try await pages("exercise_templates", size: 100) { $0.exercise_templates }
    return try HevyMapping(templates: templates, library: library)
  }

  func download(_ scope: Scope, library: [Exercise]) async throws -> SetlinePack {
    let items = try await records(scope)
    guard !items.isEmpty else {
      throw TransferError("There are no \(scope.rawValue) on this Hevy account.")
    }
    let mapper = try await mapping(library)
    return try mapper.unpack(items, scope: scope)
  }

  func upload(_ pack: SetlinePack, library: [Exercise] = []) async throws -> HevyUploadResult {
    try pack.validate()
    guard pack.workouts.isEmpty != pack.routines.isEmpty else {
      throw TransferError("Send either routines or completed workouts to Hevy.")
    }
    let scope: Scope = pack.workouts.isEmpty ? .routines : .workouts
    let existing = try await records(scope)
    var seen = Set(try existing.map { try $0.identity(scope) })
    var result = HevyUploadResult()
    let incoming = HevyRecord.transfers(from: pack)
    let pending = incoming.filter { seen.insert($0.identity).inserted }
    result.skipped = incoming.count - pending.count
    if pending.isEmpty { return result }
    let limit = scope == .routines ? 40 : 1_000
    guard pending.count <= limit else {
      throw TransferError(
        "Hevy limits new \(scope.rawValue) to \(limit) per \(scope == .routines ? "5 minutes" : "day"). Select a smaller batch."
      )
    }
    let mapper = try await mapping(library)
    // Preflight the entire selection before sending even one POST.
    let payloads = try pending.map { try mapper.encode($0) }
    for (item, body) in zip(pending, payloads) {
      do {
        let response = try await request(scope.rawValue, body: body)
        guard HevyRecord.confirmed(response, scope: scope) else {
          throw TransferError("Hevy didn’t confirm the new item.")
        }
        result.created += 1
        if let id = item.workoutID { result.createdWorkoutIDs.insert(id) }
      } catch {
        // A timeout may mean a write succeeded. Never retry a creation here.
        let reason = (error as? TransferError)?.errorDescription ?? "Transfer interrupted."
        throw TransferError(
          "\(result.created) of \(pending.count) new \(scope.rawValue) confirmed. \(reason) Check Hevy before retrying."
        )
      }
    }
    return result
  }
}
