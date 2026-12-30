// Real connections for the Integrations page. The page asks through one message handler, "wj".
// Keys and tokens live in the Mac's Keychain. The page never gets them back: it only learns the account name and date.
import AppKit
import CryptoKit
import Network
import WebKit

struct Fail: LocalizedError { let m: String; init(_ m: String) { self.m = m }; var errorDescription: String? { m } }

struct Login { let auth: String, token: String, scopes: [String], extra: [String: String] }
let GOOGLE = Login(auth: "https://accounts.google.com/o/oauth2/v2/auth", token: "https://oauth2.googleapis.com/token", scopes: ["openid", "email"], extra: ["access_type": "offline", "prompt": "consent select_account"])
let g = "https://www.googleapis.com/auth/"
// service: which login it uses, and the one permission it needs
let LOGIN: [String: (app: String, login: Login, scopes: [String])] = [
  "googledrive": ("google", GOOGLE, [g + "drive.file"]), "googlesheets": ("google", GOOGLE, [g + "spreadsheets.readonly"]), "gmail": ("google", GOOGLE, [g + "gmail.send"]),
  "googlecalendar": ("google", GOOGLE, [g + "calendar.events.readonly"]), "googleanalytics": ("google", GOOGLE, [g + "analytics.readonly"]), "youtube": ("google", GOOGLE, [g + "youtube.readonly"]),
  "x": ("x", Login(auth: "https://x.com/i/oauth2/authorize", token: "https://api.x.com/2/oauth2/token", scopes: [], extra: [:]), ["tweet.read", "users.read", "offline.access"]),
  "dropbox": ("dropbox", Login(auth: "https://www.dropbox.com/oauth2/authorize", token: "https://api.dropboxapi.com/oauth2/token", scopes: [], extra: ["token_access_type": "offline"]), ["account_info.read", "files.metadata.read"])]

@MainActor final class Connect: NSObject, WKScriptMessageHandlerWithReply {
  static let port: UInt16 = 47821, back = "http://127.0.0.1:47821/callback"
  #if TEST
  let service = "Watermelon Jellyfish test", dir = URL(fileURLWithPath: ProcessInfo.processInfo.environment["WJ_DIR"]!)
  #else
  let service = "Watermelon Jellyfish", dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Watermelon Jellyfish")
  #endif
  struct Conn: Codable { var `as`: String, at: Double, ok: Bool }
  struct Book: Codable { var conns: [String: Conn] = [:], apps: [String: String] = [:] }  // apps: login -> client ID
  var book = Book(), wait: Waiter?
  var file: URL { dir.appendingPathComponent("connections.json") }

  override init() {
    super.init()
    if let d = try? Data(contentsOf: file), let b = try? JSONDecoder().decode(Book.self, from: d) { book = b }
  }
  func save() throws {
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    try JSONEncoder().encode(book).write(to: file, options: .atomic)
    try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
  }

  // ---- messages from the page
  func userContentController(_ u: WKUserContentController, didReceive m: WKScriptMessage, replyHandler: @escaping (Any?, String?) -> Void) {
    guard m.frameInfo.isMainFrame, m.frameInfo.request.url?.isFileURL == true, let b = m.body as? [String: Any], let what = b["do"] as? String else { return replyHandler(nil, "Not allowed.") }
    let client = b["client"] as? String ?? "", svc = b["svc"] as? String ?? "", f = (b["fields"] as? [String: String] ?? [:]).mapValues { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
    Task { do { try await run(what, client, svc, f); replyHandler(state(), nil) } catch { replyHandler(nil, Self.words(error)) } }
  }
  func state() -> [String: Any] { ["conns": book.conns.mapValues { ["as": $0.as, "at": $0.at * 1000, "ok": $0.ok] as [String: Any] }, "apps": book.apps.mapValues { _ in true }] }
  static func words(_ e: Error) -> String {
    if let f = e as? Fail { return f.m }
    if let u = e as? URLError {
      switch u.code {
      case .notConnectedToInternet, .networkConnectionLost: return "This Mac is offline. Connect to the internet and try again."
      case .timedOut: return "The service took too long to answer. Try again."
      case .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed: return "That address could not be reached. Check the spelling."
      default: return "The connection failed: \(u.localizedDescription)" }
    }
    return e.localizedDescription
  }
  func run(_ what: String, _ client: String, _ svc: String, _ f: [String: String]) async throws {
    let key = client + "|" + svc
    switch what {
    case "list": return
    case "cancel": wait?.stop(Fail("Cancelled.")); return
    case "app":
      guard ["google", "x", "dropbox"].contains(svc), let id = f["id"], !id.isEmpty else { throw Fail("Paste the client ID first.") }
      if let s = f["secret"], !s.isEmpty { try put("app|" + svc, ["secret": s]) } else { try drop("app|" + svc) }
      book.apps[svc] = id; try save(); return
    case "unapp": try drop("app|" + svc); book.apps[svc] = nil; try save(); return
    case "disconnect": try drop(key); book.conns[key] = nil; try save(); return
    default: break }
    guard !client.isEmpty else { throw Fail("Choose a client first.") }
    switch what {
    case "connect":
      let name = LOGIN[svc] == nil ? try await identify(svc, f) : nil
      if let name { try put(key, f); book.conns[key] = Conn(as: name, at: Date().timeIntervalSince1970, ok: true) }
      else { let t = try await signIn(svc), who = try await identify(svc, t); try put(key, t); book.conns[key] = Conn(as: who, at: Date().timeIntervalSince1970, ok: true) }
      try save()
    case "check":
      guard var c = book.conns[key] else { throw Fail("This is not connected.") }
      do {
        var k = try get(key)
        if let l = LOGIN[svc] { k = try await refresh(l.app, l.login, k); try put(key, k) }
        c.as = try await identify(svc, k); c.ok = true; c.at = Date().timeIntervalSince1970; book.conns[key] = c; try save()
      } catch let e as Refused { c.ok = false; book.conns[key] = c; try save(); throw Fail(e.m) }
    default: throw Fail("Unknown request.") }
  }

  // ---- one small read per service proves the key works and tells us whose it is
  struct Refused: LocalizedError { let m: String; var errorDescription: String? { m } }
  func identify(_ svc: String, _ f: [String: String]) async throws -> String {
    let k = f["key"] ?? "", t = f["access_token"] ?? "", b = ["Authorization": "Bearer " + (k.isEmpty ? t : k)]
    if LOGIN[svc] == nil, k.isEmpty { throw Fail("Paste the key first.") }
    guard !f.values.contains(where: { $0.contains(where: \.isNewline) }) else { throw Fail("That key has a line break in it. Copy it again.") }
    func s(_ j: Any?, _ path: Any...) -> String? { var v = j; for p in path { if let p = p as? String { v = (v as? [String: Any])?[p] } else if let p = p as? Int, let a = v as? [Any], a.count > p { v = a[p] } else { return nil } }; return (v as? String).flatMap { $0.isEmpty ? nil : $0 } }
    switch svc {
    case "notion": let j = try await call("https://api.notion.com/v1/users/me", b.merging(["Notion-Version": "2026-03-11"]) { a, _ in a }); return s(j, "bot", "workspace_name") ?? s(j, "name") ?? "Notion workspace"
    case "slack":
      let j = try await call("https://slack.com/api/auth.test", b, post: Data())
      guard (j as? [String: Any])?["ok"] as? Bool == true else { throw Refused(m: "Slack did not accept that token. Copy the Bot User OAuth Token again.") }
      return s(j, "team") ?? "Slack workspace"
    case "mailchimp":
      let dc = k.split(separator: "-").last.map(String.init) ?? ""
      guard k.contains("-"), dc.range(of: "^[a-z]{2}[0-9]{1,3}$", options: .regularExpression) != nil else { throw Fail("A Mailchimp key ends with a dash and a code such as -us21. Copy the whole key.") }
      return s(try await call("https://\(dc).api.mailchimp.com/3.0/", b), "account_name") ?? "Mailchimp account"
    case "kit": let j = try await call("https://api.kit.com/v4/account", ["X-Kit-Api-Key": k]); return s(j, "account", "name") ?? s(j, "account", "primary_email_address") ?? "Kit account"
    case "beehiiv": return s(try await call("https://api.beehiiv.com/v2/publications", b), "data", 0, "name") ?? "beehiiv workspace"
    case "klaviyo": return s(try await call("https://a.klaviyo.com/api/accounts", ["Authorization": "Klaviyo-API-Key " + k, "revision": "2026-10-15", "accept": "application/vnd.api+json"]), "data", 0, "attributes", "contact_information", "organization_name") ?? "Klaviyo account"
    case "webflow": let j = try await call("https://api.webflow.com/v2/sites", b); return s(j, "sites", 0, "displayName") ?? "Webflow site"
    case "bluesky":
      guard let u = f["user"], !u.isEmpty else { throw Fail("Add the handle first.") }
      let h = u.hasPrefix("@") ? String(u.dropFirst()) : u
      return "@" + (s(try await call("https://bsky.social/xrpc/com.atproto.server.createSession", ["Content-Type": "application/json"], post: try JSONSerialization.data(withJSONObject: ["identifier": h, "password": k])), "handle") ?? h)
    case "wordpress":
      guard let u = f["user"], !u.isEmpty, var site = f["site"], !site.isEmpty else { throw Fail("Fill in all three boxes.") }
      if !site.contains("://") { site = "https://" + site }
      guard let c = URLComponents(string: site), c.scheme == "https", let host = c.host, c.user == nil else { throw Fail("The site address must start with https://") }
      let root = "https://" + host + (c.port.map { ":\($0)" } ?? "") + (c.path.hasSuffix("/") ? String(c.path.dropLast()) : c.path)
      let j = try await call(root + "/wp-json/wp/v2/users/me", ["Authorization": "Basic " + Data("\(u):\(k)".utf8).base64EncodedString()])
      guard let n = s(j, "name") else { throw Fail("That address did not answer like a WordPress site.") }
      return n + ", " + host
    case "dropbox": return s(try await call("https://api.dropboxapi.com/2/users/get_current_account", b, post: Data()), "name", "display_name") ?? "Dropbox account"
    case "x": return "X account"  // asking X for the name would spend API credit
    default:
      guard LOGIN[svc]?.app == "google" else { throw Fail("This one can't be connected yet.") }
      return s(try await call("https://openidconnect.googleapis.com/v1/userinfo", b), "email") ?? "Google account" }
  }

  // ---- sign in with the browser: a one-time code comes back to this Mac only
  func signIn(_ svc: String) async throws -> [String: String] {
    guard let l = LOGIN[svc], let id = book.apps[l.app] else { throw Fail("Do the one-time setup first.") }
    wait?.stop(Fail("Cancelled."))
    let verifier = Self.random(), state = Self.random(), sha = Self.b64(Data(SHA256.hash(data: Data(verifier.utf8))))
    let w = Waiter(state: state); wait = w
    defer { if wait === w { wait = nil } }
    var c = URLComponents(string: l.login.auth)!
    var q = ["response_type": "code", "client_id": id, "redirect_uri": Self.back, "scope": (l.login.scopes + l.scopes).joined(separator: " "), "state": state, "code_challenge": sha, "code_challenge_method": "S256"]
    q.merge(l.login.extra) { a, _ in a }
    c.percentEncodedQuery = Self.form(q)
    let code = try await w.code { Self.browse(c.url!) }
    NSApp.activate(ignoringOtherApps: true)
    let t = try await token(l.app, l.login, ["grant_type": "authorization_code", "code": code, "redirect_uri": Self.back, "code_verifier": verifier])
    if l.app == "google", let got = t["scope"]?.split(separator: " ").map(String.init), !l.scopes.allSatisfy(got.contains) { throw Fail("Google signed you in, but the permission box was not ticked. Try again and tick it.") }
    return t
  }
  func refresh(_ app: String, _ l: Login, _ old: [String: String]) async throws -> [String: String] {
    guard let r = old["refresh_token"] else { throw Refused(m: "This sign-in has ended. Connect it again.") }
    return old.merging(try await token(app, l, ["grant_type": "refresh_token", "refresh_token": r])) { _, new in new }
  }
  func token(_ app: String, _ l: Login, _ q: [String: String]) async throws -> [String: String] {
    guard let id = book.apps[app] else { throw Fail("Do the one-time setup first.") }
    var q = q; q["client_id"] = id
    if app == "google", let s = try? get("app|google")["secret"] { q["client_secret"] = s }
    let j = try await call(l.token, ["Content-Type": "application/x-www-form-urlencoded"], post: Data(Self.form(q).utf8)) as? [String: Any] ?? [:]
    let t = j.compactMapValues { $0 as? String }
    guard t["access_token"] != nil else { throw Fail("The service did not finish the sign-in. Try again.") }
    return t
  }

  // ---- network: never follows a redirect, so a key can't travel to another address
  final class Stay: NSObject, URLSessionTaskDelegate { func urlSession(_ s: URLSession, task: URLSessionTask, willPerformHTTPRedirection r: HTTPURLResponse, newRequest n: URLRequest) async -> URLRequest? { nil } }
  let net: URLSession = { let c = URLSessionConfiguration.ephemeral; c.timeoutIntervalForRequest = 20; return URLSession(configuration: c, delegate: Stay(), delegateQueue: nil) }()
  func call(_ url: String, _ head: [String: String], post: Data? = nil) async throws -> Any? {
    guard let u = URL(string: Self.reroute(url)) else { throw Fail("That address does not look right.") }
    var r = URLRequest(url: u); r.httpMethod = post == nil ? "GET" : "POST"; r.httpBody = post
    for (k, v) in head { r.setValue(v, forHTTPHeaderField: k) }
    let (d, a) = try await net.data(for: r), h = a as! HTTPURLResponse, j = try? JSONSerialization.jsonObject(with: d)
    switch h.statusCode {
    case 200..<300: return j
    case 300..<400: throw Fail("That address forwards to \(h.value(forHTTPHeaderField: "Location").flatMap { URL(string: $0)?.host } ?? "another page"). Use that address instead.")
    case 400 where url.contains("token"), 401, 403:
      let e = (j as? [String: Any])?["error"] as? String
      throw Refused(m: e == "invalid_client" ? "The client ID or secret was not accepted. Check the one-time setup." : e == "invalid_grant" ? "This sign-in has ended. Connect it again." : "That was not accepted. Copy it again and check it has not been deleted.")
    case 404: throw Fail("Nothing answered at that address. Check it and try again.")
    case 429: throw Fail("Too many tries. Wait a minute and try again.")
    default: throw Fail("The service answered with an error (\(h.statusCode)). Try again later.") }
  }
  static func reroute(_ u: String) -> String {
    #if TEST
    return u.replacingOccurrences(of: "https://", with: ProcessInfo.processInfo.environment["WJ_BASE"]! + "/")
    #else
    return u
    #endif
  }
  static func browse(_ u: URL) {
    #if TEST
    URLSession.shared.dataTask(with: URL(string: reroute(u.absoluteString))!).resume()
    #else
    NSWorkspace.shared.open(u)
    #endif
  }
  static func form(_ q: [String: String]) -> String {
    let ok = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
    return q.map { $0.key + "=" + $0.value.addingPercentEncoding(withAllowedCharacters: ok)! }.joined(separator: "&")
  }
  static func b64(_ d: Data) -> String { d.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "") }
  static func random() -> String { b64(SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) }) }

  // ---- Keychain
  func item(_ a: String) -> [CFString: Any] { [kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecAttrAccount: a] }
  func put(_ a: String, _ v: [String: String]) throws {
    let d = try JSONEncoder().encode(v); var s = SecItemUpdate(item(a) as CFDictionary, [kSecValueData: d] as CFDictionary)
    if s == errSecItemNotFound { var q = item(a); q[kSecValueData] = d; s = SecItemAdd(q as CFDictionary, nil) }
    guard s == errSecSuccess else { throw Fail("The Mac's Keychain did not save the key. Unlock it and try again.") }
  }
  func get(_ a: String) throws -> [String: String] {
    var q = item(a), o: CFTypeRef?; q[kSecReturnData] = true
    guard SecItemCopyMatching(q as CFDictionary, &o) == errSecSuccess, let d = o as? Data else { throw Fail("The saved key could not be read from the Keychain. Connect it again.") }
    return try JSONDecoder().decode([String: String].self, from: d)
  }
  func drop(_ a: String) throws {
    let s = SecItemDelete(item(a) as CFDictionary)
    guard s == errSecSuccess || s == errSecItemNotFound else { throw Fail("The Mac's Keychain did not remove the key. Unlock it and try again.") }
  }
}

// Listens on this Mac only, for one matching answer, for up to three minutes
@MainActor final class Waiter {
  let state: String; var listener: NWListener?, done: CheckedContinuation<String, Error>?
  init(state: String) { self.state = state }
  func code(_ ready: @escaping () -> Void) async throws -> String {
    let p = NWParameters.tcp; p.allowLocalEndpointReuse = true
    p.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: Connect.port)!)
    let l = try NWListener(using: p); listener = l
    return try await withCheckedThrowingContinuation { c in
      done = c; var opened = false
      l.stateUpdateHandler = { s in MainActor.assumeIsolated {
        if case .ready = s, !opened { opened = true; ready() }
        if case .failed = s { self.stop(Fail("Another program is using the sign-in port. Close it and try again.")) } } }
      l.newConnectionHandler = { n in MainActor.assumeIsolated { self.read(n) } }
      l.start(queue: .main)
      Task { try? await Task.sleep(nanoseconds: 180_000_000_000); self.stop(Fail("No answer after three minutes. Try again.")) }
    }
  }
  func stop(_ e: Error) { finish(.failure(e)) }
  func finish(_ r: Result<String, Error>) { guard let d = done else { return }; done = nil; listener?.cancel(); d.resume(with: r) }
  func read(_ n: NWConnection) {
    n.start(queue: .main)
    n.receive(minimumIncompleteLength: 1, maximumLength: 16384) { d, _, _, _ in MainActor.assumeIsolated {
      let line = d.flatMap { String(data: $0, encoding: .utf8) }?.components(separatedBy: "\r\n").first?.split(separator: " ") ?? []
      let q = line.count > 1 ? URLComponents(string: String(line[1])) : nil, v = Dictionary((q?.queryItems ?? []).map { ($0.name, $0.value ?? "") }) { a, _ in a }
      let mine = line.first == "GET" && q?.path == "/callback" && v["state"] == self.state, ok = mine && !(v["code"] ?? "").isEmpty
      let say = ok ? "Signed in. You can close this tab and go back to Watermelon Jellyfish." : mine ? "Sign-in was cancelled. You can close this tab." : "Nothing here."
      let body = "<!DOCTYPE html><meta charset=utf-8><title>Watermelon Jellyfish</title><body style='background:#0c0306;color:#fdf1de;font:20px system-ui;display:grid;place-items:center;height:100vh;margin:0'>\(say)"
      n.send(content: Data("HTTP/1.1 \(mine ? "200 OK" : "404 Not Found")\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: \(body.utf8.count)\r\nReferrer-Policy: no-referrer\r\nConnection: close\r\n\r\n\(body)".utf8), completion: .contentProcessed { _ in n.cancel() })
      if ok { self.finish(.success(v["code"]!)) } else if mine { self.finish(.failure(Fail("Sign-in was cancelled."))) } } }
  }
}
