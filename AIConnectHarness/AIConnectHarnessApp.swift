import SwiftUI

/// Opens one AI Connect test page in the ways an iOS app can show a web page, to see which route to AI Wallet
/// the SDK picks in each and whether its hand-over links get anywhere. README.md explains the setup.
@main
struct AIConnectHarnessApp: App {
    init() {
        LocalServer.shared.start()
    }

    var body: some Scene {
        WindowGroup {
            TabView {
                WebTab(title: "WKWebView", presets: [.webKitDefault])
                    .tabItem { Label("WKWebView", systemImage: "globe") }
                WebTab(title: "In-app UA", presets: UserAgentPreset.inAppBrowsers + [WebTab.custom])
                    .tabItem { Label("In-app UA", systemImage: "person.crop.square") }
                SafariTab()
                    .tabItem { Label("Safari VC", systemImage: "safari") }
                LogTab()
                    .tabItem { Label("Log", systemImage: "list.bullet.rectangle") }
            }
        }
    }
}

/// A WKWebView with an address bar, a user agent picker and the host app's link policy.
struct WebTab: View {
    /// The "paste a full user agent" choice, which sets `customUserAgent`.
    static let custom = UserAgentPreset(id: "custom", name: "Custom (customUserAgent)")

    let title: String
    let presets: [UserAgentPreset]

    @State private var presetID = UserAgentPreset.webKitDefault.id
    @State private var customUserAgent = ""
    @State private var policy = HandOffPolicy.webViewOnly
    @State private var address = LocalServer.shared.baseURL.absoluteString
    @State private var url = LocalServer.shared.baseURL
    @State private var loads = 0

    private var preset: UserAgentPreset {
        if presetID == Self.custom.id {
            return UserAgentPreset(id: "custom:\(customUserAgent)", name: "Custom", customUserAgent: customUserAgent)
        }
        return presets.first { $0.id == presetID } ?? .webKitDefault
    }

    var body: some View {
        VStack(spacing: 8) {
            if presets.count > 1 {
                Picker("User agent", selection: $presetID) {
                    ForEach(presets) { Text($0.name).tag($0.id) }
                }
                if presetID == Self.custom.id {
                    TextField("Paste a full user agent", text: $customUserAgent)
                        .textFieldStyle(.roundedBorder).autocorrectionDisabled().textInputAutocapitalization(.never)
                }
            }
            Picker("Links", selection: $policy) {
                ForEach(HandOffPolicy.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            AddressBar(address: $address) { newURL in
                url = newURL
                loads += 1
            }
            HarnessWebView(url: url, preset: preset, policy: policy)
                // A new web view for each choice: the user agent is fixed once a WKWebView exists.
                .id("\(preset.id)|\(policy.id)|\(loads)")
        }
        .padding(.horizontal)
    }
}

/// Opens the address in SFSafariViewController.
struct SafariTab: View {
    private struct Page: Identifiable {
        let url: URL
        var id: String { url.absoluteString }
    }

    @State private var address = LocalServer.shared.baseURL.absoluteString
    @State private var page: Page?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            AddressBar(address: $address, button: "Open") { page = Page(url: $0) }
            Text("""
                SFSafariViewController runs out of process: the app cannot see the page or its navigations. \
                The test page reports its route and taps itself, by POSTing to the app's server (Log tab). \
                Watch the screen for what each hand-over link does.
                """)
                .font(.footnote).foregroundStyle(.secondary)
            Spacer()
        }
        .padding()
        .fullScreenCover(item: $page) { SafariView(url: $0.url).ignoresSafeArea() }
    }
}

struct AddressBar: View {
    @Binding var address: String
    var button = "Load"
    let open: (URL) -> Void

    var body: some View {
        HStack {
            TextField("Address", text: $address)
                .textFieldStyle(.roundedBorder).keyboardType(.URL)
                .autocorrectionDisabled().textInputAutocapitalization(.never)
                .onSubmit(submit)
            Button(button, action: submit).buttonStyle(.borderedProminent)
        }
    }

    private func submit() {
        if let url = URL(string: address), url.scheme != nil { open(url) }
    }
}

/// Everything logged so far, newest last, with a button to copy it all.
struct LogTab: View {
    private var log = HarnessLog.shared

    var body: some View {
        NavigationStack {
            List(log.entries) { entry in
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.source).font(.caption.bold())
                    Text(entry.text).font(.caption.monospaced()).textSelection(.enabled)
                }
            }
            .navigationTitle("Log")
            .toolbar {
                Button("Copy") { UIPasteboard.general.string = log.text }
                Button("Clear", role: .destructive) { log.clear() }
            }
        }
    }
}
