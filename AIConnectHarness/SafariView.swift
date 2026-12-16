import SafariServices
import SwiftUI

/// SFSafariViewController in SwiftUI. It runs Safari in a separate process: the app sees neither the page
/// nor its navigations, only the few delegate callbacks below. The test page reports the rest itself, by
/// POSTing to the app's local server.
struct SafariView: UIViewControllerRepresentable {
    let url: URL

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let controller = SFSafariViewController(url: url)
        controller.delegate = context.coordinator
        harnessLog(Coordinator.source, "present \(url.absoluteString)")
        return controller
    }

    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}

    final class Coordinator: NSObject, SFSafariViewControllerDelegate {
        static let source = "SFSafariViewController"

        func safariViewController(_ controller: SFSafariViewController, didCompleteInitialLoad didLoadSuccessfully: Bool) {
            harnessLog(Self.source, "initial load \(didLoadSuccessfully ? "succeeded" : "failed")")
        }

        func safariViewController(_ controller: SFSafariViewController, initialLoadDidRedirectTo url: URL) {
            harnessLog(Self.source, "initial load redirected to \(url.absoluteString)")
        }

        func safariViewControllerWillOpenInBrowser(_ controller: SFSafariViewController) {
            harnessLog(Self.source, "visitor chose Open in Safari")
        }

        func safariViewControllerDidFinish(_ controller: SFSafariViewController) {
            harnessLog(Self.source, "closed")
        }
    }
}
