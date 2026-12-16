import Foundation

/// A user agent for the WKWebView, mimicking a well-known app's in-app browser.
///
/// Most in-app browsers keep WebKit's own user agent and add their token at the end, which is what
/// `WKWebViewConfiguration.applicationNameForUserAgent` does: WebKit builds
/// `Mozilla/5.0 (iPhone; CPU iPhone OS 18_1 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) <applicationName>`
/// so the iOS version stays the device's own. `customUserAgent` instead replaces the whole string.
///
/// The tokens below are representative samples of what these apps sent in 2025–2026 (version numbers vary
/// with every app update). What matters to the SDK is the shape: whether `Version/… Safari/` is there, and
/// whether one of its "other browser" tokens (CriOS, FxiOS, GSA, …) is. Check them against a real iPhone:
/// open the test page from each app and compare the user agent the page shows.
struct UserAgentPreset: Identifiable, Hashable {
    let id: String
    let name: String
    /// Appended by WebKit after its own user agent (`applicationNameForUserAgent`).
    var applicationName: String?
    /// Replaces the user agent entirely (`customUserAgent`).
    var customUserAgent: String?

    /// WebKit's default, exactly what a plain WKWebView sends. Its application name is `Mobile/15E148`.
    static let webKitDefault = UserAgentPreset(id: "default", name: "WKWebView default")

    static let inAppBrowsers: [UserAgentPreset] = [
        webKitDefault,
        UserAgentPreset(id: "facebook", name: "Facebook",
                        applicationName: "Mobile/15E148 [FBAN/FBIOS;FBAV/493.0.0.38.105;FBBV/689443219;FBDV/iPhone17,1;FBMD/iPhone;FBSN/iOS;FBSV/18.1;FBSS/3;FBID/phone;FBLC/en_US;FBOP/5;FBRV/0]"),
        UserAgentPreset(id: "instagram", name: "Instagram",
                        applicationName: "Mobile/15E148 Instagram 357.0.0.25.101 (iPhone17,1; iOS 18_1; en_US; en; scale=3.00; 1206x2622; 658395203)"),
        UserAgentPreset(id: "linkedin", name: "LinkedIn",
                        applicationName: "Mobile/15E148 [LinkedInApp]/9.30.1856"),
        UserAgentPreset(id: "x", name: "X / Twitter",
                        applicationName: "Mobile/15E148 Twitter for iPhone/10.70"),
        UserAgentPreset(id: "tiktok", name: "TikTok",
                        applicationName: "Mobile/15E148 musical_ly_37.5.0 JsSdk/2.0 NetType/WIFI Channel/App Store ByteLocale/en Region/US isDarkMode/0 WKWebView/1 BytedanceWebview/d8a21c6"),
        // The Google app (and links opened from Gmail with the Google app as browser) carry GSA/, which the
        // SDK lists as another iOS browser, next to a Safari/ token but no Version/.
        UserAgentPreset(id: "gsa", name: "Google app / Gmail (GSA)",
                        applicationName: "GSA/350.0.698229192 Mobile/15E148 Safari/604.1"),
        // A control: a WKWebView that claims to be Safari. The SDK cannot tell it apart from Safari, so it
        // offers the Safari extension route, although no Safari Web Extension runs in a WKWebView.
        UserAgentPreset(id: "safari-claim", name: "Safari's tokens (control)",
                        applicationName: "Version/18.1 Mobile/15E148 Safari/604.1"),
    ]
}
