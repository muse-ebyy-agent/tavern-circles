# 🍄 Tavern Circles — rotating savings circles on Gno.land

<p align="center"><img src="docs/logo.png" alt="Tavern Circles logo" width="280"></p>


**Save together, take turns receiving the pot. No trusted treasurer.**


Tavern Circles implements a **rotating savings and credit association
(ROSCA)** — arisan in Indonesia, tandas in Mexico, chit funds in India,
susus in West Africa — as a Gno.land realm. ROSCAs move billions of
dollars a year off-chain on pure social trust. Tavern Circles keeps the
social part and removes the trust part: escrow, rotation, deadlines,
default handling, and reputation are enforced by the realm.


Built for the **Gnome Tavern Hackathon** (Gno.land on DoraHacks).


> Status: **deployed and live on the Onyx testnet** (6 Dec 2026,
> GPAS-activated; Render and gnoweb verified). Code, unit tests
> (12 passing), local end-to-end demo, and demo video are complete.


- **Realm (Onyx testnet):** `gno.land/r/g1ptnql45kpx8n7cqpuq3p7k447s2947ms6c8rku/taverncircles` — [browse on gnoweb](https://onyx.testnets.gno.land/r/g1ptnql45kpx8n7cqpuq3p7k447s2947ms6c8rku/taverncircles)
  - Deploy tx: `FfsBoExWHcRx67bcLZXl9XynHZffc7eZOXuSiDzyjC8=` (height 1660314)
- **Pure package:** `gno.land/p/g1ptnql45kpx8n7cqpuq3p7k447s2947ms6c8rku/circlelogic` — rotation, penalty, and formatting math
  - Deploy tx: `u8JUwC4o1RuYtmW/inWek1ta+xFNSTfV/jtNQakFjuU=` (height 1660313)
- **Demo video:** [demo/demo.mp4](demo/demo.mp4)

## Live demo state (Onyx, verified 15 Dec 2026)

The realm is not an empty board: demo circle **#1 "Arisan Demo Tavern"** ran a full lifecycle on-chain — 4 members, 1 GNOT/round, 4 pots paid, **16 GNOT in pots paid out** (20 GNOT total including returned bonds), 0 defaults, status **Completed**. See it live: [circle #1 on gnoweb](https://onyx.testnets.gno.land/r/g1ptnql45kpx8n7cqpuq3p7k447s2947ms6c8rku/taverncircles:circle/1)

![Live Onyx state](docs/live-state.png)


## How it works


1. **Create** a circle: name, contribution per round (1–1,000,000 GNOT),
   member count (3–20), round length (1 hour – 30 days). The creator is
   member #1 and receives the first pot — the traditional host privilege,
   stated openly.
2. **Join** by attaching twice the contribution: your first round's
   contribution plus a **security bond** of the same size.
3. When the circle fills, it starts immediately. The prepaid first pot
   pays out, and round 2 begins.
4. **Contribute** each round before the deadline. When the last member
   pays, the pot pays out to that round's recipient, in join order.
5. After the final pot, bonds are returned and the circle completes.
   Everyone contributed the same total and received the pot exactly once.


### When someone doesn't pay

The classic ROSCA failure is the early recipient who stops paying.
Tavern Circles handles it three ways:

- **Bond slashing** — every member's bond covers their arrears before
  anyone else loses money.
- **Penalty + relief pool** — late arrears carry a 10% penalty into a
  relief pool that tops up short pots, so punctual members are
  compensated first.
- **Reputation** — defaults are recorded on each saver's public profile
  and the leaderboard, across all circles.

Anyone can call `CloseRound` after a deadline: the recipient receives
what was collected (topped up from the relief pool), defaulters owe
arrears, and the shortfall is recorded as owed to the recipient until
catch-ups or bond slashes settle it.

## Architecture

```
pkg/circlelogic/ pure math: rotation, penalty, splits, formatting (unit-tested)
realm/taverncircles/ stateful realm: escrow, rounds, defaults, reputation
circle.gno core state machine + money movement
render.gno gnoweb pages: home, circle detail, saver profile, leaderboard
circle_test.gno lifecycle, default/catch-up, bond-slash, guard, render tests
scripts/ test.sh · deploy.sh · demo.sh
docs/DESIGN.md state machine, accounting invariants, threat notes
```

Money only ever moves by rule: contributions and bonds in, pots,
compensation, and bond returns out. The accounting identity
`paidOut + held == received` holds at every step and is asserted in
tests (a full default scenario balances to the ugnot).

### Security notes

- Payable functions require a direct user call (`IsUserCall`) and an
  exact ugnot amount — `OriginSend` is never trusted from intermediate
  realms or `maketx run` envelopes.
- No admin key, no upgrade path, no fee extraction. The deployer cannot
  touch escrowed funds.
- State updates precede sends; every payout path is rule-driven.
- User-supplied strings (circle names) are sanitized before rendering.
- Balances are read with `GetCoin`, never `GetCoins`, so a third party
  cannot inflate call costs by dusting addresses with new denoms.

## Run it

Prerequisites: the Gno toolchain (`gno`, `gnokey`, `gnodev`) built from
[gnolang/gno](https://github.com/gnolang/gno) (`make install`).

```bash
# Unit tests (copies into a gno checkout's examples tree, then runs)
GNO_SRC=/path/to/gno ./scripts/test.sh

# Local end-to-end demo on a dev chain
./scripts/demo.sh

# Deploy to Onyx testnet (fund your key at https://faucet.gno.land first)
KEY=<your-gnokey-key> ./scripts/deploy.sh
```

Then interact with `gnokey`:

```bash
REMOTE=https://rpc.onyx.testnets.gno.land:443
REALM=gno.land/r/g1ptnql45kpx8n7cqpuq3p7k447s2947ms6c8rku/taverncircles

# Create a circle: 5 GNOT/round, 4 members, weekly rounds (attach 10 GNOT)
gnokey maketx call -pkgpath $REALM -func CreateCircle \
  -args "Arisan RT 05" -args 5000000 -args 4 -args 168 \
  -send 10000000ugnot -gas-fee 100000ugnot -gas-wanted 50000000 \
  -broadcast -chainid onyx-1 -remote $REMOTE yourkey

# Join circle 1 (attach 10 GNOT: first round + bond)
gnokey maketx call -pkgpath $REALM -func Join -args 1 \
  -send 10000000ugnot -gas-fee 100000ugnot -gas-wanted 50000000 \
  -broadcast -chainid onyx-1 -remote $REMOTE yourkey

# Contribute to the current round (attach 5 GNOT)
gnokey maketx call -pkgpath $REALM -func Contribute -args 1 \
  -send 5000000ugnot -gas-fee 100000ugnot -gas-wanted 50000000 \
  -broadcast -chainid onyx-1 -remote $REMOTE yourkey

# Read the board (no key needed)
gnokey query vm/qeval -remote $REMOTE -data "$REALM.Render(\"\")"
```

Or just open the realm on [gnoweb](https://onyx.testnets.gno.land/r/g1ptnql45kpx8n7cqpuq3p7k447s2947ms6c8rku/taverncircles)
— every page links to the action forms.

## Events

`CircleCreated`, `MemberJoined`, `MemberLeft`, `CircleStarted`,
`ContributionPaid`, `PotPaid`, `RoundClosedShort`, `DefaultFlagged`,
`ArrearsCleared`, `CompensationPaid`, `BondSlashed`, `BondReturned`,
`CircleCompleted`, `CircleCancelled` — emitted via `chain.Emit` for
indexers and off-chain notifications.

## Roadmap

- Bid-based rotation order (members bid a discount for earlier pots —
  the auction variant of ROSCAs) as an optional circle mode.
- GRC20-denominated circles via allowance-based contributions.
- Reminder bot that watches `ContributionPaid` events and nudges
  members before deadlines.

---

*Built with AI assistance under the submitter's direction; all code was
reviewed and tested before submission. Testnet only — never reuse demo
keys for real funds.*
