# Findings: AI Connect's wallet route inside iOS web containers

SDK: `@tensorpass/aiconnect@0.1.24` (npm build), route code `packages/core/src/walletRoute.ts` at commit
`4e1408d`. Test page: `AIConnectHarness/Web/index.html`. Hand-over target: `https://tensorpass.app/`, so the
links tested are the SDK's own:

- Safari link, `safariLink(TARGET)`: `x-safari-https://tensorpass.app/`
- Universal link, `walletAppLink(TARGET)`: `https://tensorpass.app/open?url=https%3A%2F%2Ftensorpass.app%2F`

**Simulator:** iPhone 17, iOS 26.4 (Xcode 27.3), 16 December 2026. The Safari Web Extension test (§3) on the
same iPhone 17 and the iPad runs (§4, iPad Air 11-inch M4, iOS 26.4) are from 18 December 2026. AI Wallet is
not installed (no App Store in the Simulator), so no universal link can open the app there.
**Real iPhone:** iPhone 12 Pro (`iPhone13,3`), iOS 27.0, Instagram 459.0.0.32.64's in-app browser, 18
December 2026, opened from an Instagram DM at the hosted test page
(`https://dayveedd.github.io/aiconnect-ios-harness/`). The TensorPass app (AI Wallet) was **not installed**, and could not be: it needs iOS 27.2 or later
(tensorpass/aiconnect#711).
Every other real-app row is still empty.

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
| Real Instagram app (iPhone 12 Pro, iOS 27.0) | `Mobile/24A437 Instagram 459.0.0.32.64 (iPhone13,3; iOS 27_0; en_US; en; scale=3.00; 1170x2532; IABMV/1; 1137873095) Safari/604.1` | n/a | **`iphoneBrowser`**, with both links (`safariUrl` present) |
| Real LinkedIn app | | n/a | |
| Real X app | | n/a | |
| Real TikTok app | | n/a | |
| Real Gmail / Google app | | n/a | |
| Safari (baseline) | Safari's own (not recorded on iPhone; see §4 for iPad) | `iphoneSafari` | |

All Simulator user agents begin `Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X)`: on iOS 26.4 WebKit
reports a frozen `18_7`, in WKWebView and SFSafariViewController alike. The SDK's `x-safari` check
(`version >= 17`) still passes. The real Instagram browser on iOS 27.0 reported `iPhone OS 27_0`, not a frozen
version.

The real Instagram user agent ends in **`Safari/604.1`** but has no `Version/…` token. The SDK requires
`Version/… Safari/` for Safari, so it correctly sends Instagram to `iphoneBrowser`; a check on `Safari/` alone
would misclassify it as Safari. On the same page `window.webkit.messageHandlers` exists ("messageHandlers yes"):
Instagram registers its own JavaScript-to-native handlers. In Safari and SFSafariViewController it does not
exist (the test page shows "messageHandlers no" there), which makes it a candidate signal for detecting app
web views, though only for apps that register a handler.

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
| SFSafariViewController | `iphoneSafari` route: does a Safari Web Extension reach the page? | n/a | **No.** See §3: the harness's own test extension runs in Safari but not here. | |

**Real Instagram app**, tapped on the hosted page (no harness app, so results come from the page and the
screen):

| Link | How the page opens it | Real-device result |
|---|---|---|
| x-safari | `location.href` | **No effect.** The page reports "page still visible: no hand-over seen". Instagram does not pass `x-safari-https://` on to iOS. |
| x-safari | `<a target=_blank>` | **No effect**, the same. |
| universal link | `location.href` | **Stays in Instagram.** Opens tensorpass.app's "Continue in AI Wallet" page inside Instagram's browser. Expected here, since the app was not installed. |
| universal link | `<a target=_blank>` | **Stays in Instagram**, the same page. Instagram loads `_blank` links in place. |

Because the TensorPass app was not installed, the universal-link rows show only the fallback.

**With the app installed, the universal link works from Instagram.** GitHub user achikuprashvili tapped the same
four links on the same hosted page, on an iPhone 15 Pro with iOS 27.2.1, Instagram 457.0.0.34.70 and TensorPass
0.2.6, and [reported the result with
screenshots](https://github.com/tensorpass/aiconnect/pull/806#issuecomment-8062806219) on 25 December 2026: both
x-safari links did nothing, and both universal links opened the page in the TensorPass app's Browser tab. This
is their test, not one of this repository's own runs.

Instagram's own toolbar can open the page elsewhere, but that is Instagram's feature, not either of the
SDK's links.

On a real iPhone with AI Wallet installed, the open questions are: does the universal link open the app from
in-app browsers other than Instagram's, and from SFSafariViewController? Does each of those apps pass
`x-safari-https://` on to iOS? Does tensorpass.app's fallback page say "not installed" even when the app is
installed but the container would not open it?

## 3. Where a Safari Web Extension runs

AI Wallet can't be installed in the Simulator, so the harness ships its own Safari Web Extension, **Harness
Probe** (`HarnessExtension/`). Its content script runs on `http://127.0.0.1/*` and marks the page's `<html>`
element. The test page reports whether the mark is there. Probe was turned on in Settings ▸ Apps ▸ Safari ▸
Extensions, with 127.0.0.1 set to Allow. AI Wallet's extension may do much more, but it reaches pages through
the same content-script mechanism.

| Container | Page | Route | Extension | Real iPhone |
|---|---|---|---|---|
| Safari (control) | `http://127.0.0.1:8766/` (Mac-side server) | `iphoneSafari` | **ran** | |
| SFSafariViewController | `http://127.0.0.1:8766/` (the same URL as Safari) | `iphoneSafari` | **not detected** | |
| SFSafariViewController | `http://127.0.0.1:8765/` (the app's server) | `iphoneSafari` | **not detected** | |
| WKWebView, default UA (reloaded after enabling) | `http://127.0.0.1:8765/` | `iphoneBrowser` | **not detected** | |

The control row rules out a misconfigured extension, and the second row rules out a different URL or port.
In this Simulator, a Safari Web Extension runs in Safari only. SFSafariViewController, the one container the
SDK sends to the extension route besides Safari, does not run it. Confirm on a real iPhone with AI Wallet if
possible.

## 4. iPad

iPadOS shows the desktop site by default, so web views send a **Mac** user agent. The SDK handles this case:
`iosBrowserOf` treats a Mac user agent with more than one touch point as an iPad. But it gives such an iPad
iOS version 0, because a Mac user agent carries no iOS version.

| Container | User agent | Route | Notes |
|---|---|---|---|
| WKWebView, default UA | `Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko)` · touch points 5 | `iphoneBrowser`, **`safariUrl: null`** | No Safari token, so not Safari. Version 0 < 17, so no Safari link either: the only hand-over left is the universal link. |
| SFSafariViewController | `… (KHTML, like Gecko) Version/26.4 Safari/605.1.15` | `iphoneSafari` + `appBrowserUrl` | Same user agent as iPad Safari. |
| Safari (baseline) | `… (KHTML, like Gecko) Version/26.4 Safari/605.1.15` | `iphoneSafari` + `appBrowserUrl` | |

Links in the iPad WKWebView with no link code behave as on iPhone: the x-safari link fails with
`NSURLErrorDomain -1002` (tapped anyway, since the page always offers it), the universal link loads
tensorpass.app's fallback page in the web view, and a `target=_blank` universal link does nothing. So an iPad
in-app browser gets one hand-over link, and by default that link stays in the web view.

(The in-app UA presets were not run on iPad: they append iPhone tokens such as `Mobile/15E148` to the Mac user
agent, which would not match what those apps send on an iPad.)

## 5. What this shows so far

1. **Every in-app WKWebView user agent tested gets `iphoneBrowser`,** as the hypothesis said: none has
   `Version/… Safari/`. The SDK's header comment says a web view "can neither hand the page over nor take an
   extension", but only Android checks for one (`; wv)`). iOS has no web-view check.
2. **In the Simulator, in a WKWebView whose app wrote no link code, neither link leaves the web view.** The
   Safari link fails as an unsupported URL. The universal link loads tensorpass.app's fallback page inside the
   web view, which tells the visitor the app is not installed. AI Wallet can't be installed there, so these runs
   do not show what such a web view does when the app is present. `target=_blank` links do nothing at all.
3. **Instagram opens the AI Wallet app but not Safari.** In the harness, the x-safari link left the web view
   only when the app forwarded it (`UIApplication.open`). **Instagram does not forward the x-safari link** (real
   iPhone, §2): tapping it does nothing, so a visitor arriving from Instagram cannot reach Safari, and Safari's
   extension, from the page. The universal link opens the TensorPass app when it is installed (achikuprashvili's
   test, §2); without the app it loads the fallback page inside Instagram. So a fix for these visitors should
   drop the Safari link and keep the universal link. Facebook, LinkedIn, X, TikTok and Gmail are still untested.
4. **SFSafariViewController gets `iphoneSafari`, but a Safari Web Extension does not run there** (§3). It
   sends Safari's exact user agent, so the SDK cannot tell it from Safari. The route then relies on AI Wallet's
   Safari extension, which never reaches the page, and asks the visitor to install an app they may already
   have, with nothing pointing them back to Safari. The SDK's own x-safari link did leave SFSafariViewController
   for Safari, so the `iphoneBrowser` hand-over would have worked here.
5. **The user agent is the only signal.** A WKWebView that copies Safari's tokens (the control row) gets
   `iphoneSafari` too.
6. **iPad in-app browsers lose the Safari link** (§4). A WKWebView on iPad sends a Mac user agent without
   Safari's token and gets `iphoneBrowser` with `safariUrl: null`. That leaves only the universal link, which
   stayed in the web view in the Simulator, without the app.

## 6. Draft issue

Filed, in an edited form, as [tensorpass/aiconnect#802](https://github.com/tensorpass/aiconnect/issues/802). The
draft stays here for reference; §2 now answers its "installed case".

> **iOS in-app browsers (WKWebView) get the `iphoneBrowser` route, whose hand-over links do nothing there by default**
>
> `walletRouteOf` detects Android web views (`; wv)`) and sends them to the wallet's page, but on iOS any user
> agent without `Version/… Safari/` gets `iphoneBrowser`. In-app browsers built on WKWebView (Facebook,
> Instagram, LinkedIn, X, TikTok …) lack that token. In a WKWebView with WebKit's default link handling:
> `x-safari-https://…` fails with `NSURLErrorDomain -1002`, the `tensorpass.app/open` universal link loads its
> "app not installed" fallback inside the web view, and `target=_blank` links do nothing. SFSafariViewController
> sends Safari's exact user agent and gets `iphoneSafari`, yet a Safari Web Extension does not run in it: a
> test extension that runs in Safari on the same URL is absent there (iOS 26.4 Simulator). On iPad, a
> WKWebView sends a Mac user agent and gets `iphoneBrowser` with `safariUrl: null`, leaving only the universal
> link. Evidence and a reproducible harness: <link>.
> On a real iPhone, inside Instagram's in-app browser, the page gets `iphoneBrowser`. Its x-safari link does
> nothing, and its universal link opens tensorpass.app's "Continue in AI Wallet" page inside Instagram
> (iPhone 12 Pro, iOS 27.0, Instagram 459, TensorPass app not installed, so the fallback page is expected;
> the installed case is untested). Its user agent ends in `Safari/604.1` without `Version/`.
> Questions for maintainers: should iOS web views get their own route (for example "Open in Safari"
> instructions or a copy-link fallback), and which signal would you accept for detecting them (for example a
> known in-app token such as `Instagram`/`FBAN`, or `window.webkit.messageHandlers` being present)? Should
> SFSafariViewController, which cannot be told apart from Safari by its user agent, still be shown the Safari
> link as a fallback next to the install button?

## Raw log

The Simulator logs, as the app's Log tab wrote them:

- [`results/simulator-iphone17-ios26.4.log`](results/simulator-iphone17-ios26.4.log): routes and links (§1–2).
- [`results/extension-iphone17-ios26.4.log`](results/extension-iphone17-ios26.4.log): extension test (§3).
  Safari's result, and SFSafariViewController's on `:8766`, were read off the screen: those pages reported to
  the Mac-side server, not the app.
- [`results/ipad-air11-ios26.4.log`](results/ipad-air11-ios26.4.log): iPad (§4).

To reproduce, follow README.md.
