# AI Connect iOS harness

**Question:** does [AI Connect](https://github.com/tensorpass/aiconnect) reach AI Wallet when a visitor opens
a site from an iOS in-app browser (Facebook, Instagram, LinkedIn, X, TikTok, Gmail …) or from
SFSafariViewController?

The SDK picks a route to AI Wallet from the user agent (`walletRouteOf` in `packages/core/src/walletRoute.ts`):

- `iphoneSafari`: Safari, where AI Wallet's Safari Web Extension connects the page;
- `iphoneBrowser`: any other iPhone browser, which hands the page over, either to Safari through
  `x-safari-https://…` (iOS 17+) or to the AI Wallet app through the universal link
  `https://tensorpass.app/open?url=…`;
- `install`, `androidApp`: computers and Android. Android web views are detected (`; wv)`) and sent to the
  wallet's page.

iOS has no web-view check, so in-app browsers get `iphoneBrowser`. This app shows which route each iOS web
container gets, and what then happens to the two hand-over links. Results are in [FINDINGS.md](FINDINGS.md).

## What is in the app

| Tab | Container | What it shows |
|---|---|---|
| WKWebView | `WKWebView` with WebKit's default user agent | Route, user agent, every navigation and delegate callback |
| In-app UA | `WKWebView` with `applicationNameForUserAgent` set like an in-app browser, or a pasted `customUserAgent` | The same, for each app's user agent |
| Safari VC | `SFSafariViewController` | Route and taps, as the page reports them |
| Log | n/a | Everything above, with timestamps; **Copy** puts it on the clipboard |

Each WKWebView tab has a **Links** switch:

- **Web view only**: WebKit's defaults, what a host app gets if it writes no link code.
- **Hand off links**: the app passes non-web schemes to `UIApplication.open` and offers https links to
  `UIApplication.open(_:options: [.universalLinksOnly: true])` first.

All tabs load the same test page by default, and any address can be typed in (for example
`https://tensorpass.app`). The app runs on iPhone and iPad; on iPad, web views send a Mac user agent.

The app also contains a Safari Web Extension, **Harness Probe**, which the page uses to check where Safari
extensions run (see below).

## The pieces, and how they talk

```
 AIConnectHarness/Web/index.html  ── <script src="aiconnect-route.js"> ── the SDK's route functions
        │  served by LocalServer.swift on http://127.0.0.1:8765/
        ▼
 WKWebView ── window.webkit.messageHandlers.harness.postMessage(…) ──▶ WKScriptMessageHandler ─┐
 SFSafariViewController ── fetch('/log', {method: 'POST'}) ──▶ LocalServer ──────────────────────┤
 WKNavigationDelegate / WKUIDelegate / SFSafariViewControllerDelegate ──────────────────────────┴▶ HarnessLog
```

- **`Web/index.html`** calls `visitorWalletRoute()` and shows the route and `navigator.userAgent`. Its four
  buttons try the two hand-over links, built by the SDK's `safariLink()` and `walletAppLink()` for
  `https://tensorpass.app/`, both in the same window (`location.href`) and as `target=_blank` links. Two
  seconds after a tap it reports one of three outcomes: the page stayed, the link loaded in this same view
  (`pagehide`, which a slow load can fire later and Back then shows), or the page went hidden without being
  left (another app, or another tab, took over).
- **`Web/aiconnect-route.js`** holds only the route functions of the published npm package, bundled by
  `tools/bundle-sdk.sh` (pinned to 0.1.24). The page works offline and needs no module loading. Run
  `./tools/bundle-sdk.sh <version>` to test another release.
- **`LocalServer.swift`** is a small `NWListener` HTTP server on the loopback address. It exists because
  SFSafariViewController only opens http(s) URLs. It also lets the page report from SFSafariViewController,
  which runs out of process and has no message handler.
- **`HarnessWebView.swift`** wraps `WKWebView` for SwiftUI. Its coordinator is the
  **`WKScriptMessageHandler`** (`"harness"`, the page-to-Swift bridge), the **`WKNavigationDelegate`**
  (`decidePolicyFor` sees every navigation, including `x-safari-https://`; failures show WebKit's error) and
  the **`WKUIDelegate`** (`createWebViewWith` is where `target=_blank` and `window.open` land).
- **`UserAgentPreset.swift`** holds the in-app user agents, with notes on where they come from.
- **`SafariView.swift`** wraps `SFSafariViewController` and logs its delegate callbacks.
- **`HarnessLog.swift`** is the shared log. It also prints each line and writes `Documents/harness.log`.
- **`HarnessExtension/`** is Harness Probe, the smallest possible Safari Web Extension: `manifest.json`
  (Manifest V3, one content script for `http://127.0.0.1/*` and `https://tensorpass.app/*`), `content.js`
  (one line that marks `<html data-harness-extension>`), and `SafariWebExtensionHandler.swift` (the native
  side the extension point requires, which does nothing here). `Config/Extension-Info.plist` declares the
  `com.apple.Safari.web-extension` point. The app target embeds the `.appex`. A content script runs in an
  isolated world but shares the DOM, so the page sees the mark and shows "ran" or "not detected".

## Run it in the Simulator

Requires Xcode 16 or later (the project uses folder-synced groups); iOS 17+ deployment target.

```bash
open AIConnectHarness.xcodeproj
```

Then pick an iPhone simulator and press Run. Or from the command line:

```bash
xcodebuild -project AIConnectHarness.xcodeproj -scheme AIConnectHarness -destination 'platform=iOS Simulator,name=iPhone 17' -derivedDataPath build build
```

```bash
xcrun simctl boot "iPhone 17"; open -a Simulator
```

```bash
xcrun simctl install booted build/Build/Products/Debug-iphonesimulator/AIConnectHarness.app && xcrun simctl launch --console booted dev.harness.aiconnect
```

For an iPad, use `name=iPad Air 11-inch (M4)` (or any iPad simulator) in both commands.

`--console` streams the log to the terminal. To read the log file afterwards:

```bash
cat "$(xcrun simctl get_app_container booted dev.harness.aiconnect data)/Documents/harness.log"
```

To inspect the page itself, open Safari ▸ Develop ▸ Simulator; the web views are `isInspectable`.

### Testing where the Safari extension runs

1. Run the app once, so iOS registers Harness Probe.
2. In the Simulator's Settings ▸ Apps ▸ Safari ▸ Extensions ▸ Harness Probe, turn on **Allow Extension** and
   set **127.0.0.1** to **Allow**.
3. Control: Safari can't reach the app's server while the app is in the background, so serve the page from
   the Mac and open it in the Simulator's Safari. The Simulator shares the Mac's network, so 127.0.0.1 is the
   Mac:

   ```bash
   python3 -m http.server 8766 --bind 127.0.0.1 --directory AIConnectHarness/Web
   ```

   ```bash
   xcrun simctl openurl booted http://127.0.0.1:8766/
   ```

   The page should say **ran**. If it doesn't, the extension isn't set up yet.
4. In the app, reload the WKWebView tab, and open SFSafariViewController on both `http://127.0.0.1:8765/` and
   `http://127.0.0.1:8766/`. Each page shows whether the extension ran.

## On a real iPhone

1. Set your team under Signing & Capabilities and run on the device. Install AI Wallet (the TensorPass app)
   to test whether the universal link opens it.
2. Repeat the three tabs (and the extension test, with AI Wallet's own extension too) and fill in the "real iPhone" columns of [FINDINGS.md](FINDINGS.md).
3. For the **real** in-app browsers, the page must be on a public https address, since those apps cannot
   reach this app's 127.0.0.1. `index.html` and `aiconnect-route.js` work as two static files on any host;
   `.github/workflows/pages.yml` publishes them to GitHub Pages once Pages is set to deploy from GitHub Actions.
   Post or message the link to yourself in each app, open it there, and note the route, the user agent and
   what each button does. (Reports to `/log` then fail silently; read the results off the screen.)

## Scope

This harness tests routing, hand-over and where a Safari Web Extension runs. It does not connect to AI Wallet or run a chat.
`walletRouteOf` is a pure function of the user agent, so the Simulator's routes match a device with the same
user agent. Whether the links actually work depends on the device, the installed apps and each host app's
code, which is what the real-iPhone columns are for.

The bundled SDK code is © TensorPass under the Apache License 2.0; its LICENSE and NOTICE are in `third_party/aiconnect/`.
