import Foundation

/// The extension's native side, which the Safari web-extension point requires (NSExtensionPrincipalClass).
/// Harness Probe sends no native messages, so it answers any request with nothing.
final class SafariWebExtensionHandler: NSObject, NSExtensionRequestHandling {
    func beginRequest(with context: NSExtensionContext) {
        context.completeRequest(returningItems: [], completionHandler: nil)
    }
}
