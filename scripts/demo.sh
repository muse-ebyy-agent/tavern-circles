#!/usr/bin/env bash
# End-to-end demo of Tavern Circles against a local dev chain (gnodev).
#
# Starts gnodev, deploys the package + realm, then runs a full circle
# lifecycle with four keys:
#   1. alice creates a 4-member circle (5 GNOT/round)
#   2. bob, carol, dave join -> circle starts, alice receives pot #1
#   3. rounds 2-4: everyone contributes -> pots rotate -> circle
#      completes and bonds are returned
# Render pages are printed after each phase and saved under demo/.
# The default/catch-up path needs a passed round deadline, so it is
# covered by the unit tests (scripts/test.sh) rather than wall-clock
# waiting here.
#
# Env: GNOKEY_BIN, GNODEV_BIN (defaults: ~/go/bin), DEMO_PW.
# The default DEMO_PW is only for throwaway keys on the local dev
# chain; never fund keys created with it on a public network.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
GNOKEY="${GNOKEY_BIN:-$HOME/go/bin/gnokey}"
GNODEV="${GNODEV_BIN:-$HOME/go/bin/gnodev}"
REMOTE="http://127.0.0.1:26657"
CHAINID="dev"
DEMO_PW="${DEMO_PW:-demo-password}"
LOG="$REPO_DIR/demo/demo.log"
mkdir -p "$REPO_DIR/demo"
exec > >(tee "$LOG") 2>&1

say() { printf '\n=== %s ===\n' "$*"; }
addr_of() { "$GNOKEY" list | awk -v k="$1" '$0 ~ ("^.* " k " ") {print}' | grep -o 'g1[0-9a-z]*' | head -1; }
retry() { # run a command up to 6 times (sequence races on fast dev chain)
  local n=0
  until "$@"; do
    n=$((n+1)); [ $n -ge 6 ] && return 1
    sleep 2
  done
}
_call_once() { # key func send args...
  local key="$1" func="$2" send="$3"; shift 3
  printf '%s\n' "$DEMO_PW" | "$GNOKEY" maketx call -pkgpath "$REALM" -func "$func" "$@" \
    ${send:+-send "$send"} -gas-fee 200000ugnot -gas-wanted 100000000 \
    -insecure-password-stdin -broadcast -chainid "$CHAINID" -remote "$REMOTE" "$key" >/dev/null
}
call() { # key func send args...
  retry _call_once "$@"
  echo "  -> $2 by $1 ok"
}
_addpkg_once() { # pkgpath pkgdir
  printf '%s\n' "$DEMO_PW" | "$GNOKEY" maketx addpkg -pkgpath "$1" -pkgdir "$2" \
    -gas-fee 200000ugnot -gas-wanted 100000000 -insecure-password-stdin \
    -broadcast -chainid "$CHAINID" -remote "$REMOTE" alice >/dev/null
}
render() { # path label
  echo "--- Render(\"$1\") ---"
  "$GNOKEY" query vm/qeval -remote "$REMOTE" \
    -data "$REALM.Render(\"$1\")" 2>/dev/null | sed -n 's/^data: //p' | tee "$REPO_DIR/demo/render-$2.md" | head -50
}
balance() { # key
  local a; a="$(addr_of "$1")"
  printf '  %s (%s): ' "$1" "$a"
  "$GNOKEY" query "bank/balances/$a" -remote "$REMOTE" 2>/dev/null | sed -n 's/^data: //p'
}

say "Creating four demo keys (gnodev premines every keybase key)"
for k in alice bob carol dave; do
  if ! "$GNOKEY" list | grep -q " $k "; then
    printf '%s\n%s\n' "$DEMO_PW" "$DEMO_PW" | "$GNOKEY" add -insecure-password-stdin "$k" >/dev/null
  fi
  echo "  $k = $(addr_of "$k")"
done
DEMO_DEPLOYER="$(addr_of alice)"
REALM="gno.land/r/$DEMO_DEPLOYER/taverncircles"

say "Starting local dev chain (gnodev)"
"$GNODEV" local >"$REPO_DIR/demo/gnodev.log" 2>&1 &
GNODEV_PID=$!
trap 'kill $GNODEV_PID 2>/dev/null || true' EXIT
for i in $(seq 1 120); do
  curl -s "$REMOTE/abci_info" 2>/dev/null | grep -q '"result"' && break
  sleep 1
done
curl -s "$REMOTE/abci_info" 2>/dev/null | grep -q '"result"' || { echo "gnodev did not start"; tail -20 "$REPO_DIR/demo/gnodev.log"; exit 1; }
echo "gnodev up (pid $GNODEV_PID)"

say "Deploying circlelogic package + taverncircles realm"
WORK="$(mktemp -d)"
mkdir -p "$WORK/pkg" "$WORK/realm"
cp "$REPO_DIR/pkg/circlelogic/"*.gno "$REPO_DIR/pkg/circlelogic/gnomod.toml" "$WORK/pkg/"
cp "$REPO_DIR/realm/taverncircles/"*.gno "$REPO_DIR/realm/taverncircles/gnomod.toml" "$WORK/realm/"
sed -i "s/g1ptnql45kpx8n7cqpuq3p7k447s2947ms6c8rku/$DEMO_DEPLOYER/g" "$WORK/pkg/"* "$WORK/realm/"*
retry bash -c 'printf "%s\n" "$1" | "$2" maketx addpkg -pkgpath "$3" -pkgdir "$4" -gas-fee 200000ugnot -gas-wanted 100000000 -insecure-password-stdin -broadcast -chainid "$5" -remote "$6" alice >/dev/null' _ "$DEMO_PW" "$GNOKEY" "gno.land/p/$DEMO_DEPLOYER/circlelogic" "$WORK/pkg" "$CHAINID" "$REMOTE"
retry bash -c 'printf "%s\n" "$1" | "$2" maketx addpkg -pkgpath "$3" -pkgdir "$4" -gas-fee 200000ugnot -gas-wanted 100000000 -insecure-password-stdin -broadcast -chainid "$5" -remote "$6" alice >/dev/null' _ "$DEMO_PW" "$GNOKEY" "$REALM" "$WORK/realm" "$CHAINID" "$REMOTE"
echo "Deployed: $REALM"

say "Alice creates 'Arisan RT 05' (5 GNOT/round, 4 members, 1h rounds)"
call alice CreateCircle 10000000ugnot -args "Arisan RT 05" -args 5000000 -args 4 -args 1
render "" home-created

say "Bob, Carol, Dave join (10 GNOT each: first round + bond) -> circle starts, Alice gets pot #1"
call bob Join 10000000ugnot -args 1
call carol Join 10000000ugnot -args 1
call dave Join 10000000ugnot -args 1
render "circle/1" circle-started

say "Round 2: everyone contributes -> Bob receives the pot"
for k in alice bob carol dave; do call $k Contribute 5000000ugnot -args 1; done
render "circle/1" circle-round2

say "Round 3: everyone contributes -> Carol receives the pot"
for k in alice bob carol dave; do call $k Contribute 5000000ugnot -args 1; done

say "Round 4: everyone contributes -> Dave receives the pot, circle completes, bonds returned"
for k in alice bob carol dave; do call $k Contribute 5000000ugnot -args 1; done
render "circle/1" circle-completed
render "saver/$(addr_of alice)" saver-alice
render "leaderboard" leaderboard

say "Final balances (each member: 25 GNOT in, 20 GNOT pot + 5 GNOT bond back)"
for k in alice bob carol dave; do balance $k; done

say "Demo complete. Full log: $LOG"
