#!/bin/sh
# Rebuilds AIConnectHarness/Web/aiconnect-route.js from the published npm build of the AI Connect SDK.
# Only the route functions are bundled (walletRoute.js + visitorBrowser.js), so the test page works offline
# and in every container, with no CDN or module loading in the way.
#
#   ./tools/bundle-sdk.sh            # pinned version below
#   ./tools/bundle-sdk.sh 0.1.25     # another version
set -eu
VERSION="${1:-0.1.24}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

cd "$WORK"
npm pack "@tensorpass/aiconnect@$VERSION" --silent >/dev/null
tar xzf "tensorpass-aiconnect-$VERSION.tgz"
cat > entry.js <<'EOF'
export { visitorWalletRoute, walletRouteOf, iosBrowserOf, safariLink, walletAppLink } from './package/dist/walletRoute.js';
export { visitorSignals, browserOf } from './package/dist/visitorBrowser.js';
EOF
npx --yes esbuild@0.24.0 entry.js --bundle --format=iife --global-name=AiConnectRoute --outfile=bundle.js --log-level=warning

OUT="$ROOT/AIConnectHarness/Web/aiconnect-route.js"
{
  echo "// AI Connect route functions from @tensorpass/aiconnect@$VERSION (Apache-2.0, https://github.com/tensorpass/aiconnect),"
  echo "// bundled by tools/bundle-sdk.sh. Exposes window.AiConnectRoute. Do not edit; rebuild instead."
  cat bundle.js
} > "$OUT"
echo "Wrote $OUT"
