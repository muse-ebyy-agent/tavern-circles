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


## Live demo state (Onyx, verified 17 Dec 2026)

The realm is not an empty board — three circles tell the whole story:

- **#1 "Arisan Demo Tavern"** — full happy-path lifecycle: 4 members, 1 GNOT/round, 4 pots, 16 GNOT paid out, 0 defaults, **Completed**.
- **#2 "Default-Proof Circle"** — the failure mode, live: a member defaulted in round 2, `CloseRound` paid the short 3 GNOT pot and flagged 1 GNOT arrears + 10% penalty, then `CatchUp` (1.1 GNOT) compensated the shorted recipient and seeded the relief pool. Rounds 3–4 completed the circle; bonds returned. **Completed**.
- **#3 "Tavern Open Circle"** — open right now (2/5 members, 1 GNOT/round). Judges: join it from gnoweb and watch escrow, rotation and reputation work end to end.

[circle #1](https://onyx.testnets.gno.land/r/g1ptnql45kpx8n7cqpuq3p7k447s2947ms6c8rku/taverncircles:circle/1) · [circle #2](https://onyx.testnets.gno.land/r/g1ptnql45kpx8n7cqpuq3p7k447s2947ms6c8rku/taverncircles:circle/2) · [circle #3 (join)](https://onyx.testnets.gno.land/r/g1ptnql45kpx8n7cqpuq3p7k447s2947ms6c8rku/taverncircles:circle/3) · [leaderboard](https://onyx.testnets.gno.land/r/g1ptnql45kpx8n7cqpuq3p7k447s2947ms6c8rku/taverncircles:leaderboard)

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
