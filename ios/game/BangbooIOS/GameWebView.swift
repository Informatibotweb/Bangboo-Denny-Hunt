import SwiftUI
import UIKit
import WebKit

/// Il gioco (HTML/JS/WebGL) gira dentro un WKWebView puntato al server locale.
struct GameWebView: UIViewRepresentable {
    let url: URL

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.preferences.javaScriptCanOpenWindowsAutomatically = true
        config.userContentController.addUserScript(
            WKUserScript(source: Self.bridgeJS,
                         injectionTime: .atDocumentStart,
                         forMainFrameOnly: true))

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.pinchGestureRecognizer?.isEnabled = false
        webView.isOpaque = false
        webView.backgroundColor = UIColor(red: 0.043, green: 0.063, blue: 0.125, alpha: 1)
        webView.allowsBackForwardNavigationGestures = false
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        if webView.url == nil {
            webView.load(URLRequest(url: url))
        }
    }

    /// Ponte JavaScript: il gioco riconosce iOS e sa aprire il NexiGames Launcher.
    static let bridgeJS = """
    (function () {
      var bridge = {
        openLauncher: function () { window.location.href = 'nexigames://update'; },
        openExternal: function (u) { window.location.href = String(u); },
        toggleFullscreen: function () { /* su iOS l'app è già a schermo intero */ }
      };
      window.bangbooApp = Object.assign({ platform: 'ios', arch: 'arm64' }, bridge);
      window.nexiApp    = Object.assign({ platform: 'ios', arch: 'arm64' }, bridge);
    })();
    true;
    """

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        func webView(_ webView: WKWebView,
                     decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.cancel); return
            }
            let scheme = (url.scheme ?? "").lowercased()

            // Il gioco chiede di aprire il launcher: si passa all'app "NexiGames Launcher".
            if scheme == "nexigames" {
                decisionHandler(.cancel)
                let target = URL(string: "nexigames://update")!
                UIApplication.shared.open(target) { ok in
                    guard !ok else { return }   // launcher installato: stop
                    // Launcher non installato: si apre la pagina delle release.
                    if let page = URL(string: "https://github.com/Informatibotweb/Nexibot-Caccia-alle-Orbite/releases/latest") {
                        UIApplication.shared.open(page)
                    }
                }
                return
            }

            if scheme == "http" || scheme == "https" {
                let host = url.host?.lowercased() ?? ""
                let isLocal = host == "127.0.0.1" || host == "localhost"
                if isLocal {
                    decisionHandler(.allow)
                    return
                }
                // Qualsiasi link esterno esce dal gioco e si apre in Safari.
                UIApplication.shared.open(url)
                decisionHandler(.cancel)
                return
            }

            decisionHandler(.allow)
        }

        // Le finestre aperte con target="_blank" (peerjs, nostr…) escono in Safari.
        func webView(_ webView: WKWebView,
                     createWebViewWith configuration: WKWebViewConfiguration,
                     for navigationAction: WKNavigationAction,
                     windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let url = navigationAction.request.url {
                UIApplication.shared.open(url)
            }
            return nil
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
                     withError error: Error) {
            NSLog("Nexibot web: \(error.localizedDescription)")
        }
    }
}
