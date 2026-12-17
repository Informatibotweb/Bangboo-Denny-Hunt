import Foundation
import Network
import UniformTypeIdentifiers

/// Server HTTP minimale su 127.0.0.1: serve i contenuti del gioco (cartella `web/`)
/// con un vero origin http, così funzionano localStorage, fetch, moduli ES e WebAudio.
/// Nessuna dipendenza esterna: solo Network.framework.
final class LocalServer {
    private let root: URL
    private var listener: NWListener?
    private let queue = DispatchQueue(label: "nexibot.localserver", qos: .userInitiated)

    init(root: URL) {
        self.root = root
    }

    /// Avvia il server e ritorna l'URL di partenza (`http://127.0.0.1:<porta>/index.html`).
    func start() throws -> URL {
        let params = NWParameters.tcp
        params.allowLocalEndpointReuse = true

        let listener: NWListener
        do {
            listener = try NWListener(using: params)
        } catch {
            throw error
        }
        listener.newConnectionHandler = { [weak self] conn in
            self?.handle(conn)
        }
        listener.stateUpdateHandler = { state in
            if case .failed(let err) = state {
                NSLog("Nexibot server: \(err.localizedDescription)")
            }
        }
        listener.start(queue: queue)

        // Attende (al massimo 2 s) che il sistema assegni la porta.
        let deadline = Date().addingTimeInterval(2.0)
        while Date() < deadline {
            if case .ready = listener.state { break }
            Thread.sleep(forTimeInterval: 0.01)
        }
        let port: UInt16?
        if case .ready = listener.state { port = listener.port?.rawValue } else { port = nil }
        guard let port = port else {
            listener.cancel()
            throw NSError(domain: "NexibotServer", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "Porta locale non disponibile."])
        }
        self.listener = listener
        return URL(string: "http://127.0.0.1:\(port)/index.html")!
    }

    // MARK: - Connessioni

    private func handle(_ conn: NWConnection) {
        conn.start(queue: queue)
        var buffer = Data()

        func receive() {
            conn.receive(minimumIncompleteLength: 1, maximumLength: 32 * 1024) { [weak self] data, _, isComplete, error in
                if let data = data, !data.isEmpty { buffer.append(data) }
                if let end = buffer.range(of: Data([0x0D, 0x0A, 0x0D, 0x0A])) {
                    let head = String(data: buffer.subdata(in: buffer.startIndex..<end.lowerBound),
                                      encoding: .isoLatin1) ?? ""
                    self?.respond(to: head, conn: conn)
                } else if error != nil || isComplete || buffer.count > 32 * 1024 {
                    conn.cancel()
                } else {
                    receive()
                }
            }
        }
        receive()
    }

    private func respond(to header: String, conn: NWConnection) {
        let lines = header.components(separatedBy: "\r\n")
        guard let requestLine = lines.first else { return sendSimple(400, conn) }
        let parts = requestLine.components(separatedBy: " ")
        guard parts.count >= 2 else { return sendSimple(400, conn) }
        let method = parts[0]
        guard method == "GET" || method == "HEAD" else { return sendSimple(405, conn) }

        var path = parts[1]
        if let q = path.firstIndex(of: "?") { path = String(path[..<q]) }
        if let h = path.firstIndex(of: "#") { path = String(path[..<h]) }
        path = path.removingPercentEncoding ?? path
        if path.hasSuffix("/") { path += "index.html" }
        let relative = path.hasPrefix("/") ? String(path.dropFirst()) : path

        guard !relative.isEmpty, !relative.contains(".."), !relative.hasPrefix("/") else {
            return sendSimple(403, conn)
        }
        let fileURL = root.appendingPathComponent(relative)
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: fileURL.path, isDirectory: &isDir), !isDir.boolValue else {
            return sendSimple(404, conn)
        }
        guard let body = try? Data(contentsOf: fileURL, options: .mappedIfSafe) else {
            return sendSimple(500, conn)
        }

        let mime = Self.mime(forExtension: fileURL.pathExtension)
        let head = "HTTP/1.1 200 OK\r\n" +
            "Content-Type: \(mime)\r\n" +
            "Content-Length: \(body.count)\r\n" +
            "Connection: close\r\n" +
            "Cache-Control: no-cache\r\n" +
            "Access-Control-Allow-Origin: *\r\n" +
            "\r\n"
        var payload = Data(head.utf8)
        if method == "GET" { payload.append(body) }
        send(payload, on: conn)
    }

    /// Invia in blocchi da 256 KB per non tenere file grandi in memoria due volte.
    private func send(_ data: Data, on conn: NWConnection, from index: Data.Index = 0) {
        let chunkSize = 256 * 1024
        let end = data.index(index, offsetBy: chunkSize, limitedBy: data.endIndex) ?? data.endIndex
        let chunk = data.subdata(in: index..<end)
        conn.send(content: chunk, completion: .contentProcessed { [weak self] error in
            if let error = error {
                NSLog("Nexibot server: invio non riuscito (\(error.localizedDescription))")
                conn.cancel()
                return
            }
            if end < data.endIndex {
                self?.send(data, on: conn, from: end)
            } else {
                conn.cancel()
            }
        })
    }

    private func sendSimple(_ code: Int, _ conn: NWConnection) {
        let reason = [200: "OK", 400: "Bad Request", 403: "Forbidden", 404: "Not Found",
                      405: "Method Not Allowed", 500: "Internal Server Error"][code] ?? "Error"
        let body = "Nexibot: \(code) \(reason)"
        let head = "HTTP/1.1 \(code) \(reason)\r\n" +
            "Content-Type: text/plain; charset=utf-8\r\n" +
            "Content-Length: \(body.utf8.count)\r\n" +
            "Connection: close\r\n\r\n"
        send(Data((head + body).utf8), on: conn)
    }

    private static func mime(forExtension ext: String) -> String {
        switch ext.lowercased() {
        case "html", "htm": return "text/html; charset=utf-8"
        case "js", "mjs": return "text/javascript; charset=utf-8"
        case "css": return "text/css; charset=utf-8"
        case "json", "map": return "application/json; charset=utf-8"
        case "svg": return "image/svg+xml"
        case "png": return "image/png"
        case "jpg", "jpeg": return "image/jpeg"
        case "webp": return "image/webp"
        case "gif": return "image/gif"
        case "ico": return "image/x-icon"
        case "mp3": return "audio/mpeg"
        case "wav": return "audio/wav"
        case "ogg", "oga": return "audio/ogg"
        case "m4a": return "audio/mp4"
        case "mp4": return "video/mp4"
        case "webm": return "video/webm"
        case "woff": return "font/woff"
        case "woff2": return "font/woff2"
        case "ttf": return "font/ttf"
        case "txt", "md": return "text/plain; charset=utf-8"
        case "wasm": return "application/wasm"
        case "bin", "dat": return "application/octet-stream"
        default:
            if let ut = UTType(filenameExtension: ext), let preferred = ut.preferredMIMEType {
                return preferred
            }
            return "application/octet-stream"
        }
    }
}
