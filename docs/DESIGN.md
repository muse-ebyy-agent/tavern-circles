# Tavern Circles — design notes

## Problem

Rotating savings circles (ROSCAs) are among the most-used savings
technologies in the world, but off-chain they depend on a treasurer
holding everyone's money and on social pressure to keep early recipients
paying. Both fail regularly. A realm can hold the escrow, enforce the
rotation, and price default risk explicitly.

## State machine

```
            CreateCircle            Join (fills)
   (none) ──────────────► OPEN ──────────────────► ACTIVE ──► COMPLETED
                            │                        │  ▲
                            │ CancelCircle           │  │ Contribute (all paid)
                            ▼                        │  │ CloseRound (deadline)
                         CANCELLED                   └──┘ payPot advances round
```

- **OPEN**: members join (prepay round 1 + bond) or leave (full refund).
  Creator may cancel (full refunds).
- **ACTIVE**: exactly `memberCap` rounds. Round *r* pays member *r*
  (join order). A round ends when everyone paid (`Contribute` triggers
  payout) or when anyone calls `CloseRound` after the deadline.
- **COMPLETED**: final pot paid; bonds slashed/returned; relief pool
  distributed.

## Money rules

- Join cost = 2 × contribution (round-1 prepay + bond). The bond is the
  anti-default mechanism: it equals one full contribution, so a single
  missed round is always fully covered.
- Pot = contribution × members. Round 0 is prepaid at join, so the
  first pot pays the moment the circle fills.
- Short round: recipient gets `collected + min(reliefPool, shortfall)`;
  the rest is recorded as `owed[recipient]`. Defaulters' `arrears`
  increase by one contribution each.
- Catch-up due = arrears + ceil(10% × arrears). Payment compensates
  `owed` members in join order; leftover penalty feeds the relief pool.
- Completion: bonds slash against arrears+penalty (compensating `owed`
  first), remaining bonds return, relief pool splits equally among
  members who never defaulted (remainder to the first of them).

### Accounting invariant

At every point: `Σ received == paidOut + Σ bond + collected + reliefPool`
where received counts join costs, contributions, and catch-ups. The
default-scenario test balances to the ugnot (100,500,000 in == out).

### Known edge cases

- **Recipient defaults in their own round**: they receive the short pot,
  owe arrears, and are owed the shortfall — their catch-up/bond settles
  both sides. No special-casing needed.
- **Arrears exceed bond** (multiple defaults): slash covers what it can;
  the excess is written off at completion and recorded in reputation.
  The bond sizing (one contribution) bounds single-round exposure.
- **Everyone defaults in a round**: collected may be 0; pot pays 0,
  owed records the full pot; bonds settle at completion.
- **Integer dust**: penalty rounds up; relief splits give the remainder
  to the first clean member. No ugnot is stranded by truncation.

## Security decisions

- `IsUserCall` guard on every payable function: `OriginSend` is only
  meaningful for direct EOA calls; `maketx run` envelopes can otherwise
  fake receipt (see Gno effective-gno guide, "Verifying inbound Coin
  payments").
- Exact-amount payments (catch-up accepts overpayment with refund):
  removes amount-confusion bugs entirely.
- Single denom (`ugnot`) enforced; `GetCoin` never `GetCoins`.
- No admin functions at all. There is no code path that sends realm
  funds anywhere except the rule-driven payouts above.
- Render treats path and names as attacker-controlled: names go through
  `sanitize.InlineText`; IDs are parsed with error handling; saver
  pages validate the address shape before lookup.
- Loops are bounded by memberCap ≤ 20 and list renders cap at 20 rows.

## Why a separate pure package

`circlelogic` isolates every arithmetic decision (penalty rounding,
rotation index, equal splits, formatting) from realm state, so the math
is unit-tested without a chain and other realms can reuse it. The realm
file then reads as pure state-machine + money movement.
