#!/usr/bin/env bash
# Deploy Tavern Circles to the Gno.land Onyx testnet (chain onyx-1).
#
# Prerequisites:
#   - gnokey on PATH (or GNOKEY_BIN set)
#   - a gnokey key funded from https://faucet.gno.land (Onyx, 100 GNOT/claim;
#     the faucet needs an hCaptcha solve in a browser)
#
# Usage: KEY=<gnokey key name> ./scripts/deploy.sh
# Optional: REMOTE=<rpc url> overrides the Onyx RPC endpoint (use a
#   local relay URL such as http://127.0.0.1:26657 when gnokey cannot
#   reach the public RPC directly, e.g. behind an egress proxy).
# Optional: GNOPW_FILE=<file containing the key password on a line
#   "Password: <pw>"> to sign non-interactively via stdin.
# The script substitutes the deployer address into a scratch copy,
# deploys the pure package first, then the realm, and prints the
# gnoweb URL. New packages on Onyx start inert and are enabled by the
# chain's package approver (GPAS) after review — expect a wait before
# the realm becomes callable.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
GNOKEY="${GNOKEY_BIN:-gnokey}"
KEY="${KEY:?set KEY to your gnokey key name}"
REMOTE="${REMOTE:-https://rpc.onyx.testnets.gno.land:443}"
CHAINID="onyx-1"
# Measured on a dev chain: realm addpkg needs ~62M gas; the chain
# requires fee >= 1ugnot per 1000 gas-wanted.
GAS_FEE="${GAS_FEE:-200000ugnot}"
GAS_WANTED="${GAS_WANTED:-100000000}"
SRC_ADDR="g1ptnql45kpx8n7cqpuq3p7k447s2947ms6c8rku"

ADDR="$("$GNOKEY" list | awk -v k="$KEY" '$0 ~ (" " k " ") {print}' | grep -o 'g1[0-9a-z]*' | head -1)"
[ -n "$ADDR" ] || { echo "could not resolve address for key $KEY"; exit 1; }
echo "Deployer: $ADDR"

echo "Balance:"
BALANCE_OUT="$("$GNOKEY" query "bank/balances/$ADDR" -remote "$REMOTE")"
echo "$BALANCE_OUT"
if echo "$BALANCE_OUT" | grep -q 'data: ""'; then
  echo "Deployer has no testnet balance yet. Fund $ADDR at https://faucet.gno.land (Onyx), then re-run."
  exit 1
fi

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/pkg" "$WORK/realm"
cp "$REPO_DIR/pkg/circlelogic/"*.gno "$REPO_DIR/pkg/circlelogic/gnomod.toml" "$WORK/pkg/"
cp "$REPO_DIR/realm/taverncircles/"*.gno "$REPO_DIR/realm/taverncircles/gnomod.toml" "$WORK/realm/"
sed -i "s/$SRC_ADDR/$ADDR/g" "$WORK/pkg/"* "$WORK/realm/"*

sign() { # run gnokey with the key password if GNOPW_FILE is set
  if [ -n "${GNOPW_FILE:-}" ]; then
    local pw
    pw="$(sed -n 's/^Password: //p' "$GNOPW_FILE" | head -1)"
    printf '%s\n' "$pw" | "$GNOKEY" "$@" -insecure-password-stdin
  else
    "$GNOKEY" "$@"
  fi
}
retry() { # sequence races: re-sign with a fresh sequence on failure
  local n=0
  until "$@"; do
    n=$((n+1)); [ $n -ge 6 ] && return 1
    sleep 3
  done
}
addpkg() { # pkgpath pkgdir
  sign maketx addpkg -pkgpath "$1" -pkgdir "$2" \
    -gas-fee "$GAS_FEE" -gas-wanted "$GAS_WANTED" \
    -broadcast -chainid "$CHAINID" -remote "$REMOTE" "$KEY"
}

echo "== Deploying package gno.land/p/$ADDR/circlelogic =="
retry addpkg "gno.land/p/$ADDR/circlelogic" "$WORK/pkg"

echo "== Deploying realm gno.land/r/$ADDR/taverncircles =="
retry addpkg "gno.land/r/$ADDR/taverncircles" "$WORK/realm"

echo
echo "Realm:  gno.land/r/$ADDR/taverncircles"
echo "gnoweb: https://onyx.testnets.gno.land/r/$ADDR/taverncircles"
echo "Note: packages start inert on Onyx until the GPAS approver enables them."
echo "Verify with:"
echo "  gnokey query vm/qeval -remote $REMOTE -data \"gno.land/r/$ADDR/taverncircles.Render(\\\"\\\")\""
