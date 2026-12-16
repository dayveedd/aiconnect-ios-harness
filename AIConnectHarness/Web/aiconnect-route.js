// AI Connect route functions from @tensorpass/aiconnect@0.1.24 (Apache-2.0, https://github.com/tensorpass/aiconnect),
// bundled by tools/bundle-sdk.sh. Exposes window.AiConnectRoute. Do not edit; rebuild instead.
var AiConnectRoute = (() => {
  var __defProp = Object.defineProperty;
  var __getOwnPropDesc = Object.getOwnPropertyDescriptor;
  var __getOwnPropNames = Object.getOwnPropertyNames;
  var __hasOwnProp = Object.prototype.hasOwnProperty;
  var __export = (target, all) => {
    for (var name in all)
      __defProp(target, name, { get: all[name], enumerable: true });
  };
  var __copyProps = (to, from, except, desc) => {
    if (from && typeof from === "object" || typeof from === "function") {
      for (let key of __getOwnPropNames(from))
        if (!__hasOwnProp.call(to, key) && key !== except)
          __defProp(to, key, { get: () => from[key], enumerable: !(desc = __getOwnPropDesc(from, key)) || desc.enumerable });
    }
    return to;
  };
  var __toCommonJS = (mod) => __copyProps(__defProp({}, "__esModule", { value: true }), mod);

  // entry.js
  var entry_exports = {};
  __export(entry_exports, {
    browserOf: () => browserOf,
    iosBrowserOf: () => iosBrowserOf,
    safariLink: () => safariLink,
    visitorSignals: () => visitorSignals,
    visitorWalletRoute: () => visitorWalletRoute,
    walletAppLink: () => walletAppLink,
    walletRouteOf: () => walletRouteOf
  });

  // package/dist/visitorBrowser.js
  var WALLET_PAGE = "https://tensorpass.app/wallet";
  var WALLET_STORES = {
    chromeWebStore: {
      name: "Chrome Web Store",
      url: "https://chromewebstore.google.com/detail/ai-wallet/gkmgamdkmlidbjfmheeghkcjdofdafge"
    },
    firefoxAddOns: { name: "Firefox Add-ons", url: "https://addons.mozilla.org/en-US/firefox/addon/ai-wallet/" }
  };
  var STORE_OF = {
    chrome: WALLET_STORES.chromeWebStore,
    edge: WALLET_STORES.chromeWebStore,
    brave: WALLET_STORES.chromeWebStore,
    opera: WALLET_STORES.chromeWebStore,
    firefox: WALLET_STORES.firefoxAddOns
  };
  var MOBILE = /Mobi|Android|iPhone|iPad|iPod/;
  var ANDROID_PLATFORM = "Linux armv81";
  var SAFARI = /\bVersion\/[\d.]+.*\bSafari\//;
  var NOT_SAFARI = /\b(Chrome|Chromium|CriOS|FxiOS|EdgiOS|OPiOS)\/|\bAndroid\b/;
  var CHROMIUM = [
    { browser: "edge", brand: "Microsoft Edge", token: /\bEdg\// },
    { browser: "opera", brand: "Opera", token: /\bOPR\// },
    { browser: "brave", brand: "Brave", token: /\bBrave\// }
  ];
  function browserOf({ userAgent, brands, brave, mobile, platform }) {
    if (!brave && SAFARI.test(userAgent) && !NOT_SAFARI.test(userAgent)) {
      return "safari";
    }
    if (mobile || MOBILE.test(userAgent) || platform === ANDROID_PLATFORM) {
      return "other";
    }
    if (brave) {
      return "brave";
    }
    const chromium = CHROMIUM.find(({ brand, token }) => brands.includes(brand) || token.test(userAgent));
    if (chromium) {
      return chromium.browser;
    }
    if (brands.includes("Google Chrome") || brands.includes("Chromium") || /\bChrome\//.test(userAgent)) {
      return /\b(Vivaldi|YaBrowser|SamsungBrowser)\//.test(userAgent) ? "other" : "chrome";
    }
    if (/\bFirefox\//.test(userAgent)) {
      return "firefox";
    }
    return "other";
  }
  function visitorSignals() {
    const nav = globalThis.navigator;
    if (!nav?.userAgent) {
      return null;
    }
    return {
      userAgent: nav.userAgent,
      brands: nav.userAgentData?.brands?.map((entry) => entry.brand) ?? [],
      brave: nav.brave !== void 0,
      mobile: nav.userAgentData?.mobile === true,
      touchPoints: nav.maxTouchPoints ?? 0,
      platform: nav.platform ?? ""
    };
  }
  function walletStore(browser) {
    return STORE_OF[browser] ?? null;
  }
  function walletInstallUrl(browser) {
    const store = walletStore(browser);
    if (store) {
      return store.url;
    }
    return browser === "other" ? WALLET_PAGE : `${WALLET_PAGE}?browser=${browser}`;
  }

  // package/dist/walletRoute.js
  var APP_LINK = "https://tensorpass.app/open";
  var SAFARI_SCHEME_SINCE = 17;
  var IOS_DEVICE = /\b(iPhone|iPad|iPod)\b/;
  var MAC = /\bMacintosh\b/;
  var IOS_VERSION = /\bOS (\d+)_\d+/;
  var OTHER_IOS_BROWSER = /\b(CriOS|FxiOS|EdgiOS|OPiOS|OPT|GSA|DuckDuckGo|Ddg|YaBrowser|Focus)\/|\bBrave\b/;
  var ANDROID = /\bAndroid\b/;
  var ANDROID_WEBVIEW = /;\s*wv\)/;
  function androidBrowserOf(userAgent, platform = "") {
    if (!ANDROID.test(userAgent) && platform !== ANDROID_PLATFORM) {
      return null;
    }
    if (/\bFirefox\//.test(userAgent)) {
      return "firefox";
    }
    if (ANDROID_WEBVIEW.test(userAgent)) {
      return "webview";
    }
    return /\bChrome\/\d/.test(userAgent) ? "chromium" : "other";
  }
  function androidRoute(android) {
    if (android === "chromium") {
      return { kind: "androidApp" };
    }
    const browser = android === "firefox" ? "firefox" : "other";
    return { kind: "install", browser, url: walletInstallUrl(browser) };
  }
  function iosBrowserOf(userAgent, touchPoints = 0, brave = false) {
    const ipadAsMac = MAC.test(userAgent) && touchPoints > 1;
    if (!IOS_DEVICE.test(userAgent) && !ipadAsMac) {
      return null;
    }
    const version = ipadAsMac ? 0 : Number(IOS_VERSION.exec(userAgent)?.[1] ?? 0);
    const safari = !brave && /\bVersion\/[\d.]+.*\bSafari\//.test(userAgent) && !OTHER_IOS_BROWSER.test(userAgent);
    return { safari, version };
  }
  function walletAppLink(pageUrl) {
    return `${APP_LINK}?url=${encodeURIComponent(pageUrl)}`;
  }
  function safariLink(pageUrl) {
    return /^https?:\/\//.test(pageUrl) ? `x-safari-${pageUrl}` : null;
  }
  function walletRouteOf(signals, pageUrl) {
    const android = androidBrowserOf(signals.userAgent, signals.platform);
    if (android) {
      return androidRoute(android);
    }
    const ios = iosBrowserOf(signals.userAgent, signals.touchPoints, signals.brave);
    if (!ios) {
      const browser = browserOf(signals);
      return { kind: "install", browser, url: walletInstallUrl(browser) };
    }
    if (ios.safari) {
      return {
        kind: "iphoneSafari",
        appUrl: walletInstallUrl("safari"),
        ...MAC.test(signals.userAgent) ? { appBrowserUrl: walletAppLink(pageUrl) } : {}
      };
    }
    const safariUrl = ios.version >= SAFARI_SCHEME_SINCE ? safariLink(pageUrl) : null;
    return { kind: "iphoneBrowser", safariUrl, appUrl: walletAppLink(pageUrl) };
  }
  function visitorWalletRoute() {
    const signals = visitorSignals();
    if (!signals) {
      return { kind: "install", browser: "other", url: walletInstallUrl("other") };
    }
    const pageUrl = globalThis.location?.href ?? "";
    return walletRouteOf(signals, pageUrl);
  }
  return __toCommonJS(entry_exports);
})();
