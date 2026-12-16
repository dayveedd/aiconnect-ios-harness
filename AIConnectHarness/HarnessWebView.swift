import SwiftUI
import WebKit

/// What the host app does when the page in its WKWebView tries to leave for another app.
enum HandOffPolicy: String, CaseIterable, Identifiable {
    /// WebKit's defaults: every navigation stays in the web view, `target=_blank` does nothing. A web view
    /// whose app wrote no code for links gets this.
    case webViewOnly = "Web view only"
    /// What an app can do to let links leave: non-web schemes go to `UIApplication.open`, and https links
    /// are offered to the app that claims them as universal links, if any.
    case handOff = "Hand off links"

    var id: String { rawValue }
}

/// A WKWebView that loads `url` and logs everything that happens to its navigations.
///
/// SwiftUI recreates it (see `.id` in WebTab) when the preset or policy changes, since
/// `applicationNameForUserAgent` can only be set before the web view exists.
struct HarnessWebView: UIViewRepresentable {
    let url: URL
    let preset: UserAgentPreset
    let policy: HandOffPolicy

    func makeCoordinator() -> Coordinator {
        Coordinator(source: "WKWebView · \(preset.name)", policy: policy)
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        // The bridge from page to Swift: the page calls `window.webkit.messageHandlers.harness.postMessage(…)`.
        configuration.userContentController.add(context.coordinator, name: "harness")
        if let applicationName = preset.applicationName {
            configuration.applicationNameForUserAgent = applicationName
        }

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.customUserAgent = preset.customUserAgent
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.isInspectable = true  // Safari ▸ Develop ▸ <Simulator or iPhone> to inspect the page.
        webView.load(URLRequest(url: url))
        context.coordinator.log("load \(url.absoluteString)")
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {}

    static func dismantleUIView(_ webView: WKWebView, coordinator: Coordinator) {
        // The content controller holds its handler strongly; release it with the view.
        webView.configuration.userContentController.removeScriptMessageHandler(forName: "harness")
    }

    // MARK: - Delegates

    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate, WKUIDelegate {
        let source: String
        let policy: HandOffPolicy

        init(source: String, policy: HandOffPolicy) {
            self.source = source
            self.policy = policy
        }

        func log(_ text: String) {
            harnessLog(source, text)
        }

        /// Reports from the page: its route, each tap on a hand-over link and what followed.
        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            guard let body = message.body as? [String: Any],
                  let data = try? JSONSerialization.data(withJSONObject: body, options: [.sortedKeys, .withoutEscapingSlashes]),
                  let json = String(data: data, encoding: .utf8) else { return log("page: \(message.body)") }
            log("page: \(json)")
        }

        /// Every navigation passes here first: this is where a host app decides whether a link may leave.
        @MainActor
        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
            guard let url = action.request.url else { return .allow }
            let frame = action.targetFrame.map { $0.isMainFrame ? "main frame" : "subframe" } ?? "new window"
            log("navigation (\(frame)): \(url.absoluteString)")

            guard policy == .handOff else { return .allow }
            if !["http", "https", "about", "blob", "data"].contains(url.scheme ?? "") {
                // Such as x-safari-https://, which only iOS itself understands.
                let opened = await UIApplication.shared.open(url)
                log("UIApplication.open(\(url.scheme ?? "")://…) → \(opened ? "opened externally" : "refused")")
                return .cancel
            }
            if url.host != LocalServer.shared.baseURL.host, action.targetFrame?.isMainFrame != false {
                // A universal link opens its app only when asked; WebKit itself never does it.
                let opened = await UIApplication.shared.open(url, options: [.universalLinksOnly: true])
                log("UIApplication.open(universalLinksOnly) → \(opened ? "opened the app" : "no app claims it, stays in web view")")
                if opened { return .cancel }
            }
            if action.targetFrame == nil {
                // target=_blank: like most in-app browsers, open it in this same web view.
                webView.load(action.request)
                return .cancel
            }
            return .allow
        }

        /// `target=_blank` and `window.open` land here. Returning nil without loading is WebKit's default: nothing.
        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                     for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            log("page asked for a new window: \(action.request.url?.absoluteString ?? "?") → ignored (no new web view)")
            return nil
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            log("finished: \(webView.url?.absoluteString ?? "?")")
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            let error = error as NSError
            log("failed to load: \(error.domain) \(error.code) \(error.localizedDescription) \(error.userInfo[NSURLErrorFailingURLStringErrorKey] ?? "")")
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            let error = error as NSError
            log("failed: \(error.domain) \(error.code) \(error.localizedDescription)")
        }
    }
}
