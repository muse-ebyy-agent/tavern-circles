#!/usr/bin/env bash
# Run the Tavern Circles unit tests.
#
# `gno test` resolves imports from a local gno checkout, so this script
# copies the package + realm into the checkout's examples tree (with the
# g1ptnql45kpx8n7cqpuq3p7k447s2947ms6c8rku placeholder replaced by a test namespace), runs the tests, and
# cleans up.
#
# Env:
#   GNO_SRC   path to a gnolang/gno checkout (default: ~/workspace/tools/gno-src)
#   GNO_BIN   path to the gno binary (default: $GNO_SRC/build/gno, else `gno` on PATH)
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
GNO_SRC="${GNO_SRC:-$HOME/workspace/tools/gno-src}"
GNO_BIN="${GNO_BIN:-$GNO_SRC/build/gno}"
[ -x "$GNO_BIN" ] || GNO_BIN="$(command -v gno)"

PKG_DST="$GNO_SRC/examples/gno.land/p/test/circlelogic"
RLM_DST="$GNO_SRC/examples/gno.land/r/test/taverncircles"

cleanup() { rm -rf "$PKG_DST" "$RLM_DST"; }
trap cleanup EXIT
cleanup

mkdir -p "$PKG_DST" "$RLM_DST"
cp "$REPO_DIR/pkg/circlelogic/"*.gno "$REPO_DIR/pkg/circlelogic/gnomod.toml" "$PKG_DST/"
cp "$REPO_DIR/realm/taverncircles/"*.gno "$REPO_DIR/realm/taverncircles/gnomod.toml" "$RLM_DST/"
sed -i 's/g1ptnql45kpx8n7cqpuq3p7k447s2947ms6c8rku/test/g' "$PKG_DST/"* "$RLM_DST/"*

echo "== circlelogic tests =="
(cd "$PKG_DST" && "$GNO_BIN" test -v .)
echo "== taverncircles tests =="
(cd "$RLM_DST" && "$GNO_BIN" test -v .)
echo "ALL TESTS PASSED"
