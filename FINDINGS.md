# Findings: AI Connect's wallet route inside iOS web containers

SDK: `@tensorpass/aiconnect@0.1.24` (npm build), route code `packages/core/src/walletRoute.ts` at commit
`4e1408d`. Test page: `AIConnectHarness/Web/index.html`. Hand-over target: `https://tensorpass.app/`, so the
links tested are the SDK's own:

- Safari link, `safariLink(TARGET)`: `x-safari-https://tensorpass.app/`
- Universal link, `walletAppLink(TARGET)`: `https://tensorpass.app/open?url=https%3A%2F%2Ftensorpass.app%2F`

**Simulator:** iPhone 17, iOS 26.4 (Xcode 27.3), 16 December 2026. AI Wallet is not installed (no App Store in
the Simulator), so no universal link can open the app there.
**Real iPhone:** to be filled in by David: model, iOS version, AI Wallet installed (yes/no).

"Web view only" is WebKit's default behavior, with no link code in the host app. "Hand off links" is the
harness's own policy: non-web schemes go to `UIApplication.open`, https links go to
`UIApplication.open(_:options: [.universalLinksOnly: true])` first (see `HarnessWebView.swift`).

## 1. Route the SDK picks

| Container | User agent (after `AppleWebKit/605.1.15 (KHTML, like Gecko)`) | Route (Simulator) | Route (real iPhone) |
|---|---|---|---|
| WKWebView, default UA | `Mobile/15E148` | `iphoneBrowser` | |
| WKWebView as Facebook | `Mobile/15E148 [FBAN/FBIOS;FBAV/493…]` | `iphoneBrowser` | |
| WKWebView as Instagram | `Mobile/15E148 Instagram 357.0.0.25.101 (…)` | `iphoneBrowser` | |
| WKWebView as LinkedIn | `Mobile/15E148 [LinkedInApp]/9.30.1856` | `iphoneBrowser` | |
| WKWebView as X / Twitter | `Mobile/15E148 Twitter for iPhone/10.70` | `iphoneBrowser` | |
| WKWebView as TikTok | `Mobile/15E148 musical_ly_37.5.0 … BytedanceWebview/…` | `iphoneBrowser` | |
| WKWebView as Google app / Gmail | `GSA/350.0.698229192 Mobile/15E148 Safari/604.1` | `iphoneBrowser` | |
| WKWebView with Safari's tokens (control) | `Version/18.1 Mobile/15E148 Safari/604.1` | `iphoneSafari` | |
| SFSafariViewController | `Version/26.4 Mobile/15E148 Safari/604.1` | `iphoneSafari` | |
| Real Facebook app (open the page's public URL there) | | n/a | |
| Real Instagram app | | n/a | |
| Real LinkedIn app | | n/a | |
| Real X app | | n/a | |
| Real TikTok app | | n/a | |
| Real Gmail / Google app | | n/a | |
| Safari (baseline) | | n/a | |

All Simulator user agents begin `Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X)`: on iOS 26.4 WebKit
reports a frozen `18_7`, in WKWebView and SFSafariViewController alike. The SDK's `x-safari` check
(`version >= 17`) still passes.

## 2. What happens to the hand-over links

Tapped in the default WKWebView and in SFSafariViewController. WebKit's link handling does not depend on the
user agent, so the in-app UA presets were checked for their route only.

| Container | Link | How the page opens it | Simulator result | Real iPhone result |
|---|---|---|---|---|
| WKWebView, web view only | x-safari | `location.href` | **Blocked.** `didFailProvisionalNavigation`: `NSURLErrorDomain -1002 unsupported URL`. Page stays. | |
| WKWebView, web view only | x-safari | `<a target=_blank>` | **No effect.** `createWebViewWith` called; returning nil drops it. | |
| WKWebView, web view only | universal link | `location.href` | **Stays in the web view.** Loads tensorpass.app's "Continue in AI Wallet … app is not installed" page. | |
| WKWebView, web view only | universal link | `<a target=_blank>` | **No effect.** `createWebViewWith` called; returning nil drops it. | |
| WKWebView, hand off links | x-safari | `location.href` | **Opened externally.** `UIApplication.open` → true; Safari opens tensorpass.app. | |
| WKWebView, hand off links | universal link | `<a target=_blank>` | `UIApplication.open(universalLinksOnly)` → false (no app claims it); loads the "Continue in AI Wallet" page in the web view. | |
| SFSafariViewController | x-safari | `location.href` | **Opened externally.** Safari opens tensorpass.app, no prompt. | |
| SFSafariViewController | x-safari | `<a target=_blank>` | iOS asks **"Open in "Safari"?"** (Cancel / Open). Cancelled in this run. | |
| SFSafariViewController | universal link | `location.href` | Stays in SFSafariViewController; loads the "Continue in AI Wallet" page. | |
| SFSafariViewController | universal link | `<a target=_blank>` | Same page, in SFSafariViewController. | |
| SFSafariViewController | `iphoneSafari` route: does the AI Wallet extension reach the page? | n/a | Not testable in the Simulator (no AI Wallet). | |

On a real iPhone with AI Wallet installed, the open questions are: does the universal link open the app from
each real in-app browser and from SFSafariViewController? Does each real app pass `x-safari-https://` on to
iOS? Does tensorpass.app's fallback page say "not installed" even when the app is installed but the
container would not open it?

## 3. What this shows so far

1. **Every in-app WKWebView user agent tested gets `iphoneBrowser`,** as the hypothesis said: none has
   `Version/… Safari/`. The SDK's header comment says a web view "can neither hand the page over nor take an
   extension", but only Android checks for one (`; wv)`). iOS has no web-view check.
2. **In a WKWebView whose app wrote no link code, neither link of that route gets anywhere.** The Safari link
   fails as an unsupported URL. The universal link loads tensorpass.app's fallback page inside the web view,
   which tells the visitor the app is not installed. That page is shown whether the app is installed or not:
   WebKit never opens universal links. `target=_blank` links do nothing at all.
3. **Both links work only when the host app forwards them** (`UIApplication.open`). Whether Facebook,
   Instagram, LinkedIn, X, TikTok and Gmail do is the real-iPhone part of this table.
4. **SFSafariViewController gets `iphoneSafari`** because it sends Safari's exact user agent. The route then
   relies on AI Wallet's Safari Web Extension. Whether that extension runs in SFSafariViewController needs a
   real iPhone. If it does not, the `iphoneSafari` route asks the visitor to install an app they may already
   have, with nothing pointing them back to Safari. In the Simulator, the Safari link did leave
   SFSafariViewController for Safari.
5. **The user agent is the only signal.** A WKWebView that copies Safari's tokens (the control row) gets
   `iphoneSafari` too.

## 4. Draft issue (for David to edit before filing)

> **iOS in-app browsers (WKWebView) get the `iphoneBrowser` route, whose hand-over links do nothing there by default**
>
> `walletRouteOf` detects Android web views (`; wv)`) and sends them to the wallet's page, but on iOS any user
> agent without `Version/… Safari/` gets `iphoneBrowser`. In-app browsers built on WKWebView (Facebook,
> Instagram, LinkedIn, X, TikTok …) lack that token. In a WKWebView with WebKit's default link handling:
> `x-safari-https://…` fails with `NSURLErrorDomain -1002`, the `tensorpass.app/open` universal link loads its
> "app not installed" fallback inside the web view, and `target=_blank` links do nothing. SFSafariViewController
> sends Safari's exact user agent and gets `iphoneSafari`. Evidence and a reproducible harness: <link>.
> Real-iPhone results: <table>. Question for maintainers: should iOS web views get their own route (for
> example "Open in Safari" instructions or a copy-link fallback), and which signal would you accept for
> detecting them (for example `Mobile/` with no `Safari/` token)?

## Raw log

The full Simulator log of these runs, as the app's Log tab wrote it, is
[`results/simulator-iphone17-ios26.4.log`](results/simulator-iphone17-ios26.4.log). To reproduce, follow
README.md.
