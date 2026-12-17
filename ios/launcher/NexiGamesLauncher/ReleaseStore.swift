import SwiftUI
import UIKit

// MARK: - Modelli della API GitHub Releases

struct GitHubAsset: Identifiable, Codable, Equatable {
    let name: String
    let size: Int64
    let url: URL
    var id: String { name }

    enum CodingKeys: String, CodingKey {
        case name, size
        case url = "browser_download_url"
    }
}

struct GitHubRelease: Codable, Equatable {
    let tagName: String
    let name: String?
    let body: String?
    let htmlURL: URL
    let publishedAt: String?
    let assets: [GitHubAsset]

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case name, body, assets
        case htmlURL = "html_url"
        case publishedAt = "published_at"
    }

    var version: String {
        var t = tagName
        while t.hasPrefix("v") { t.removeFirst() }
        return t
    }
}

// MARK: - Confronto versioni (stessa logica del launcher desktop)

func compareVersions(_ a: String, _ b: String) -> Int {
    let pa = a.split(separator: ".").map { Int($0) ?? 0 }
    let pb = b.split(separator: ".").map { Int($0) ?? 0 }
    for i in 0..<max(pa.count, pb.count) {
        let x = i < pa.count ? pa[i] : 0
        let y = i < pb.count ? pb[i] : 0
        if x != y { return x < y ? -1 : 1 }
    }
    return 0
}

// MARK: - Download a pezzi con progresso (memoria costante)

final class FileDownloader: NSObject, URLSessionDataDelegate {
    private var continuation: CheckedContinuation<URL, Error>?
    private var session: URLSession?
    private var handle: FileHandle?
    private var dest: URL?
    private var received: Int64 = 0
    private var expected: Int64 = -1
    private var lastEmit = Date.distantPast
    private var onProgress: ((Int64, Int64) -> Void)?

    func download(url: URL, to dest: URL, onProgress: @escaping (Int64, Int64) -> Void) async throws -> URL {
        try? FileManager.default.removeItem(at: dest)
        guard FileManager.default.createFile(atPath: dest.path, contents: nil) else {
            throw NSError(domain: "NexiGames", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "Non posso creare il file di destinazione."])
        }
        self.dest = dest
        self.onProgress = onProgress
        self.handle = try FileHandle(forWritingTo: dest)

        return try await withCheckedThrowingContinuation { cont in
            self.continuation = cont
            let config = URLSessionConfiguration.ephemeral
            config.timeoutIntervalForRequest = 60
            let session = URLSession(configuration: config, delegate: self, delegateQueue: nil)
            self.session = session
            var req = URLRequest(url: url)
            req.setValue("NexiGames-Launcher-iOS", forHTTPHeaderField: "User-Agent")
            session.dataTask(with: req).resume()
        }
    }

    private func emit(_ force: Bool = false) {
        let now = Date()
        guard force || now.timeIntervalSince(lastEmit) > 0.1 else { return }
        lastEmit = now
        onProgress?(received, expected)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask,
                    didReceive response: URLResponse,
                    completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        expected = response.expectedContentLength
        emit(true)
        completionHandler(.allow)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        handle?.write(data)
        received += Int64(data.count)
        emit()
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        handle?.tryClose()
        session.finishTasksAndInvalidate()
        emit(true)
        if let error = error {
            continuation?.resume(throwing: error)
        } else if received <= 0 {
            continuation?.resume(throwing: NSError(domain: "NexiGames", code: 2,
                userInfo: [NSLocalizedDescriptionKey: "Download vuoto: riprova."]))
        } else if expected > 0 && received != expected {
            continuation?.resume(throwing: NSError(domain: "NexiGames", code: 3,
                userInfo: [NSLocalizedDescriptionKey: "File incompleto (\(received)/\(expected) byte). Riprova."]))
        } else if let dest = dest {
            continuation?.resume(returning: dest)
        }
        continuation = nil
    }
}

private extension FileHandle {
    func tryClose() {
        if #available(iOS 13.0, *) { try? close() } else { closeFile() }
    }
}

// MARK: - Store: stato del launcher

@MainActor
final class ReleaseStore: ObservableObject {
    enum Phase: Equatable {
        case idle
        case checking
        case ready
        case downloading(Double)
        case downloaded
        case failed(String)
    }

    static let apiURL = URL(string: "https://api.github.com/repos/Informatibotweb/Nexibot-Caccia-alle-Orbite/releases/latest")!
    static let fallbackPage = URL(string: "https://github.com/Informatibotweb/Nexibot-Caccia-alle-Orbite/releases/latest")!

    @Published var release: GitHubRelease?
    @Published var phase: Phase = .idle
    @Published var installedVersion: String =
        UserDefaults.standard.string(forKey: "installedGameVersion") ?? ""
    @Published var downloadedIPA: URL?
    @Published var downloadedVersion: String =
        UserDefaults.standard.string(forKey: "downloadedIPAVersion") ?? ""
    @Published var shareItems: [Any] = []
    @Published var confirmInstall = false

    /// Serve aggiornare se non c'è ancora un IPA scaricato per la versione corrente.
    var serveDownload: Bool {
        guard let rel = release, iosGameIPA != nil else { return false }
        if downloadedIPA == nil { return true }
        return downloadedVersion != rel.version
    }

    private var downloader: FileDownloader?

    var versioneLauncher: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0"
    }

    /// L'IPA del gioco per iOS pubblicato nella release (es. `…-iOS.ipa`).
    var iosGameIPA: GitHubAsset? {
        release?.assets.first { asset in
            let n = asset.name.lowercased()
            return n.hasSuffix(".ipa") && n.contains("ios") && !n.contains("launcher")
        }
    }

    /// Eventuale IPA del launcher (serve solo a dire "c'è una nuova versione").
    var iosLauncherIPA: GitHubAsset? {
        release?.assets.first { asset in
            let n = asset.name.lowercased()
            return n.hasSuffix(".ipa") && n.contains("launcher")
        }
    }

    var aggiornamentoDisponibile: Bool {
        guard let rel = release, let ipa = iosGameIPA else { return false }
        guard !installedVersion.isEmpty else { return true }
        return compareVersions(installedVersion, rel.version) < 0 && ipa.size > 0
    }

    var notaRelease: String {
        guard let body = release?.body, !body.isEmpty else { return "Nessuna nota di rilascio." }
        var text = body
            .replacingOccurrences(of: "!\\[[^\\]]*\\]\\([^)]*\\)", with: "", options: .regularExpression)
            .replacingOccurrences(of: "\\[([^\\]]+)\\]\\([^)]*\\)", with: "$1", options: .regularExpression)
            .replacingOccurrences(of: "^#{1,6}\\s*", with: "", options: [.regularExpression, .anchorsMatchLines])
            .replacingOccurrences(of: "\\*\\*([^*]+)\\*\\*", with: "$1", options: .regularExpression)
            .replacingOccurrences(of: "`([^`]+)`", with: "$1", options: .regularExpression)
            .replacingOccurrences(of: "\r\n", with: "\n")
        if text.count > 1200 { text = String(text.prefix(1200)) + "…" }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: controllo aggiornamenti

    func check() async {
        phase = .checking
        do {
            var req = URLRequest(url: Self.apiURL)
            req.setValue("NexiGames-Launcher-iOS", forHTTPHeaderField: "User-Agent")
            req.cachePolicy = .reloadIgnoringLocalCacheData
            let (data, response) = try await URLSession.shared.data(for: req)
            if let http = response as? HTTPURLResponse, http.statusCode != 200 {
                throw NSError(domain: "NexiGames", code: http.statusCode,
                    userInfo: [NSLocalizedDescriptionKey: "GitHub ha risposto \(http.statusCode)."])
            }
            let rel = try JSONDecoder().decode(GitHubRelease.self, from: data)
            release = rel
            restoreDownloadedIPA(named: UserDefaults.standard.string(forKey: "downloadedIPAName"))
            phase = .ready
        } catch {
            phase = .failed(messaggioErrore(error))
        }
    }

    private func restoreDownloadedIPA(named name: String?) {
        guard let name = name, !name.isEmpty else { return }
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(name)
        if FileManager.default.fileExists(atPath: url.path) { downloadedIPA = url }
    }

    private func messaggioErrore(_ error: Error) -> String {
        let text = error.localizedDescription
        let offline = ["offline", "internet", "network", "timed out", "connection"]
        if offline.contains(where: { text.localizedCaseInsensitiveContains($0) }) {
            return "Impossibile controllare gli aggiornamenti (sei offline?)."
        }
        return text
    }

    // MARK: download

    func download() async {
        guard let asset = iosGameIPA else {
            phase = .failed("In questa release non c'è ancora un pacchetto iOS.")
            return
        }
        phase = .downloading(0)
        let dest = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(asset.name)
        let dl = FileDownloader()
        downloader = dl
        do {
            let url = try await dl.download(url: asset.url, to: dest) { [weak self] done, total in
                let pct = total > 0 ? Double(done) / Double(total) : 0
                Task { @MainActor in
                    guard let self = self else { return }
                    if case .downloading = self.phase { self.phase = .downloading(pct) }
                }
            }
            downloadedIPA = url
            downloadedVersion = release?.version ?? ""
            UserDefaults.standard.set(asset.name, forKey: "downloadedIPAName")
            UserDefaults.standard.set(downloadedVersion, forKey: "downloadedIPAVersion")
            phase = .downloaded
        } catch {
            phase = .failed("Download non riuscito: \(messaggioErrore(error))")
        }
    }

    // MARK: azioni

    func installShare() {
        guard let url = downloadedIPA else { return }
        shareItems = [url]
    }

    func confermaInstallazione() {
        guard let rel = release else { return }
        installedVersion = rel.version
        UserDefaults.standard.set(rel.version, forKey: "installedGameVersion")
        confirmInstall = false
    }

    func openReleasePage() {
        let url = release?.htmlURL ?? Self.fallbackPage
        UIApplication.shared.open(url)
    }

    func reset() {
        phase = .idle
        release = nil
        downloadedIPA = nil
    }
}
