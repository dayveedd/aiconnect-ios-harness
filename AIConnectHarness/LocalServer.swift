import Foundation
import Network

/// A tiny HTTP server on the loopback address that serves the bundled test page.
///
/// Why not `loadFileURL`? SFSafariViewController only opens http and https addresses, and every container
/// should load the very same page. Serving it on 127.0.0.1 also works on a real iPhone, offline.
///
/// It answers two things:
/// - `GET /` and `GET /<file>` for the files in `files` below, from the app bundle;
/// - `POST /log`, through which the page reports back when it has no `WKScriptMessageHandler`, which is the
///   case in SFSafariViewController (a separate process the app cannot inject into).
final class LocalServer: @unchecked Sendable {
    static let shared = LocalServer()

    let port: UInt16 = 8765
    var baseURL: URL { URL(string: "http://127.0.0.1:\(port)/")! }

    private let files = [
        "index.html": "text/html; charset=utf-8",
        "aiconnect-route.js": "text/javascript; charset=utf-8",
    ]
    private let queue = DispatchQueue(label: "LocalServer")
    private var listener: NWListener?

    func start() {
        guard listener == nil else { return }
        let parameters = NWParameters.tcp
        // Loopback only: the page is for this device, not for the Wi-Fi network.
        parameters.requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback), port: NWEndpoint.Port(rawValue: port)!)
        parameters.allowLocalEndpointReuse = true
        do {
            let listener = try NWListener(using: parameters)
            listener.newConnectionHandler = { [weak self] connection in self?.serve(connection) }
            listener.stateUpdateHandler = { [baseURL] state in
                if case .ready = state { harnessLog("server", "serving the test page at \(baseURL)") }
                if case .failed(let error) = state { harnessLog("server", "failed: \(error)") }
            }
            listener.start(queue: queue)
            self.listener = listener
        } catch {
            harnessLog("server", "could not start: \(error)")
        }
    }

    // MARK: - HTTP, just enough of it

    private struct Request {
        let method: String
        let path: String
        let body: Data

        /// Parses a complete request, or returns nil while headers or body are still arriving.
        init?(_ data: Data) {
            guard let end = data.range(of: Data("\r\n\r\n".utf8)),
                  let head = String(data: data[..<end.lowerBound], encoding: .utf8) else { return nil }
            let lines = head.components(separatedBy: "\r\n")
            let requestLine = lines[0].split(separator: " ")
            guard requestLine.count >= 2 else { return nil }
            let length = lines.dropFirst()
                .first { $0.lowercased().hasPrefix("content-length:") }
                .flatMap { Int($0.split(separator: ":")[1].trimmingCharacters(in: .whitespaces)) } ?? 0
            let body = data[end.upperBound...]
            guard body.count >= length else { return nil }
            method = String(requestLine[0])
            path = String(requestLine[1].split(separator: "?")[0])
            self.body = Data(body.prefix(length))
        }
    }

    private func serve(_ connection: NWConnection) {
        connection.start(queue: queue)
        receive(on: connection, buffer: Data())
    }

    private func receive(on connection: NWConnection, buffer: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { [self] data, _, isComplete, error in
            let buffer = buffer + (data ?? Data())
            if let request = Request(buffer) {
                respond(to: request, on: connection)
            } else if isComplete || error != nil {
                connection.cancel()
            } else {
                receive(on: connection, buffer: buffer)
            }
        }
    }

    private func respond(to request: Request, on connection: NWConnection) {
        switch (request.method, request.path) {
        case ("POST", "/log"):
            logFromPage(request.body)
            send(status: "204 No Content", type: nil, body: Data(), on: connection)
        case ("GET", _):
            let name = request.path == "/" ? "index.html" : String(request.path.dropFirst())
            if let type = files[name],
               let url = Bundle.main.url(forResource: name, withExtension: nil),
               let body = try? Data(contentsOf: url) {
                send(status: "200 OK", type: type, body: body, on: connection)
            } else {
                send(status: "404 Not Found", type: "text/plain", body: Data("not found".utf8), on: connection)
            }
        default:
            send(status: "405 Method Not Allowed", type: "text/plain", body: Data(), on: connection)
        }
    }

    private func send(status: String, type: String?, body: Data, on connection: NWConnection) {
        var head = "HTTP/1.1 \(status)\r\nContent-Length: \(body.count)\r\nCache-Control: no-store\r\nConnection: close\r\n"
        if let type { head += "Content-Type: \(type)\r\n" }
        connection.send(content: Data((head + "\r\n").utf8) + body, completion: .contentProcessed { _ in connection.cancel() })
    }

    /// The page's report from a container without a message handler: in this app, SFSafariViewController.
    private func logFromPage(_ body: Data) {
        let text = String(data: body, encoding: .utf8) ?? "<\(body.count) bytes>"
        harnessLog("SFSafariViewController · page", text)
    }
}
