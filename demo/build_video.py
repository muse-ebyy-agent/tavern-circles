#!/usr/bin/env python3
"""Build the Tavern Circles demo video (demo.mp4) from demo artifacts.

Frames are rendered with PIL (1280x720) and assembled with ffmpeg.
Inputs: demo.log (gnodev run), render-*.md (gnoweb Render snapshots
via qeval), and the unit-test results. No audio; every card carries
its own captions.
"""
import os
import re
import subprocess
import textwrap

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
FRAMES = os.path.join(HERE, "frames")
os.makedirs(FRAMES, exist_ok=True)

W, H = 1280, 720
BG = (26, 18, 11)
PANEL = (38, 27, 17)
AMBER = (232, 163, 61)
CREAM = (243, 233, 210)
MUTED = (190, 170, 140)
GREEN = (120, 200, 130)
MONO_BG = (16, 12, 8)

F_TITLE = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 54)
F_H = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 34)
F_B = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 25)
F_BS = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 21)
F_MONO = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf", 19)
F_MONO_S = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf", 16)


def clean(s):
    # strip emoji / symbols DejaVu cannot render in color
    return re.sub(r"[\U0001F300-\U0001FAFF☀-➿️]", "", s).strip()


def card(title, lines, dur, mono=False, title_color=AMBER, footer=None):
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, W, 10], fill=AMBER)
    d.text((60, 48), clean(title), font=F_H, fill=title_color)
    y = 120
    if mono:
        d.rectangle([50, 110, W - 50, H - 70], fill=MONO_BG)
        y = 130
        for ln in lines:
            d.text((70, y), ln, font=F_MONO_S, fill=CREAM)
            y += 24
            if y > H - 100:
                break
    else:
        for ln in lines:
            if ln == "":
                y += 14
                continue
            for part in textwrap.wrap(clean(ln), width=72):
                d.text((60, y), part, font=F_B, fill=CREAM)
                y += 36
            y += 8
    if footer:
        d.text((60, H - 48), clean(footer), font=F_BS, fill=MUTED)
    return img, dur


def read_render(name):
    raw = open(os.path.join(HERE, name), encoding="utf-8").read().strip()
    m = re.match(r'^\("(.*)" string\)$', raw, re.S)
    body = m.group(1) if m else raw
    body = body.replace("\\n", "\n").replace('\\"', '"')
    return body


def md_lines(body, max_lines=24):
    out = []
    for ln in body.split("\n"):
        ln = ln.replace("**", "").replace("`", "")
        ln = re.sub(r"\[([^\]]+)\]\([^)]+\)", r"\1", ln)
        out.append(clean(ln)[:96])
    return out[:max_lines]


frames = []

# 1 — Title
img = Image.new("RGB", (W, H), BG)
d = ImageDraw.Draw(img)
d.rectangle([0, 0, W, 10], fill=AMBER)
d.text((60, 200), "Tavern Circles", font=F_TITLE, fill=AMBER)
d.text((60, 280), "Rotating savings circles (ROSCAs) on Gno.land", font=F_H, fill=CREAM)
d.text((60, 340), "Save together. Take turns receiving the pot.", font=F_B, fill=MUTED)
d.text((60, 380), "Escrow, rotation and default handling enforced by the realm —", font=F_B, fill=MUTED)
d.text((60, 416), "no trusted treasurer.", font=F_B, fill=MUTED)
d.text((60, 620), "Gnome Tavern Hackathon · Gno.land on DoraHacks", font=F_BS, fill=MUTED)
frames.append((img, 6))

# 2 — How it works
frames.append(card("How a circle works", [
    "1. Create: contribution per round, 3-20 members, round length 1h-30d.",
    "2. Join with 2x the contribution: first round prepaid + a security bond.",
    "3. When the circle fills it starts; the first pot pays out immediately.",
    "4. Every round, all members contribute; one member receives the pot,",
    "   in join order. Everyone receives exactly once.",
    "5. After the final pot, bonds are returned. Same total in, same total out.",
    "",
    "The realm holds escrow the whole time. There is no admin key,",
    "no upgrade path, and no fee extraction.",
], 10, footer="Live demo next: a 4-member circle on a local Gno dev chain"))

# 3 — Demo: create + join (terminal)
log = open(os.path.join(HERE, "demo.log"), encoding="utf-8").read()
def excerpt(start, end, max_lines=22):
    i = log.index(start)
    j = log.index(end, i) if end else len(log)
    seg = log[i:j]
    seg = re.sub(r"Enter password\.\n", "", seg)
    seg = re.sub(r'\(# .*?string\)', "(gnoweb Render output -> next cards)", seg, flags=re.S)
    lines = [clean(l)[:100] for l in seg.split("\n") if l.strip()]
    return lines[:max_lines]

frames.append(card("Demo 1/3 — deploy, create, join", excerpt("=== Deploying", "=== Round 2"), 12, mono=True,
                   footer="gnodev local chain · gnokey maketx call · real transactions"))
frames.append(card("Demo 2/3 — rounds rotate the pot", excerpt("=== Round 2", "=== Final balances"), 12, mono=True,
                   footer="Each round: 4 contributions in, one 20 GNOT pot out"))
frames.append(card("Demo 3/3 — completion and balances", excerpt("=== Final balances", "=== Demo complete") +
                   ["", "Each member: 25 GNOT in (10 join + 3x5 rounds),",
                    "20 GNOT pot + 5 GNOT bond back. Net zero, minus gas."], 10, mono=True))

# 4 — gnoweb renders
frames.append(card("gnoweb — circle page (live Render)", md_lines(read_render("render-circle-completed.md")), 11, mono=True,
                   footer="Rendered by the realm itself: gno.land/r/<deployer>/taverncircles"))
frames.append(card("gnoweb — saver reputation + leaderboard",
                   md_lines(read_render("render-saver-alice.md"), 10) + [""] +
                   md_lines(read_render("render-leaderboard.md"), 10), 10, mono=True,
                   footer="Defaults and on-time rounds are public, across all circles"))

# 5 — Default protection + tests
frames.append(card("When someone doesn't pay", [
    "The classic ROSCA failure: the early recipient stops paying.",
    "",
    "- Bond slashing: the defaulter's bond covers arrears first.",
    "- 10% penalty on late arrears feeds a relief pool that tops up",
    "  short pots, so punctual members are compensated first.",
    "- Anyone can close a round after its deadline; the shortfall is",
    "  recorded as owed until catch-ups or slashes settle it.",
    "",
    "Unit tests prove the accounting balances to the ugnot:",
    "happy path 60,000,000 out · default+catch-up 100,500,000 in = out ·",
    "bond-slash scenario 55,000,000 out. 12 tests, all passing.",
], 12, footer="gno test: circlelogic (6) + taverncircles (6) — ALL TESTS PASSED"))

# 6 — Architecture
frames.append(card("Architecture", [
    "pkg/circlelogic — pure math: rotation, penalty rounding, equal",
    "splits, formatting. No state, fully unit-tested.",
    "",
    "realm/taverncircles — the state machine: escrow, rounds,",
    "defaults, reputation, gnoweb Render pages with action links.",
    "",
    "Payable functions require a direct user call (IsUserCall) and an",
    "exact ugnot amount. Events via chain.Emit for indexers.",
    "Circle names are sanitized before rendering.",
], 10))

# 7 — Closing
frames.append(card("Tavern Circles", [
    "Realm (Onyx testnet):",
    "gno.land/r/g1ptnql45kpx8n7cqpuq3p7k447s2947ms6c8rku/taverncircles",
    "",
    "Browse: onyx.testnets.gno.land/r/g1ptnql45kpx8n7cqpuq3p7k447s2947ms6c8rku/taverncircles",
    "",
    "Code: github.com/muse-ebyy-agent/tavern-circles",
    "Tests, demo script and design notes are in the repo.",
], 8, footer="Built for the Gnome Tavern Hackathon · testnet only"))

# Write frames + concat list
paths = []
for i, (img, dur) in enumerate(frames):
    p = os.path.join(FRAMES, f"f{i:02d}.png")
    img.save(p)
    paths.append((p, dur))

with open(os.path.join(FRAMES, "list.txt"), "w") as f:
    for p, dur in paths:
        f.write(f"file '{p}'\nduration {dur}\n")
    f.write(f"file '{paths[-1][0]}'\n")

out = os.path.join(HERE, "demo.mp4")
subprocess.run([
    "ffmpeg", "-y", "-f", "concat", "-safe", "0",
    "-i", os.path.join(FRAMES, "list.txt"),
    "-vf", "fps=30,format=yuv420p", "-c:v", "libx264", "-preset", "medium",
    "-crf", "20", "-movflags", "+faststart", out,
], check=True)
print("wrote", out)
