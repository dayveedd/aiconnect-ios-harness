// Harness Probe: the whole extension. Safari runs this content script in pages that manifest.json matches,
// in an isolated JavaScript world. The page's own scripts cannot see this world's variables, but both share
// the DOM, so the script marks the <html> element. The test page reads the mark: if it is there, a Safari
// Web Extension ran in this container (Safari, SFSafariViewController or WKWebView).
document.documentElement.dataset.harnessExtension = 'content script ran';
