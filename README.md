# squid-proxy-lockdown

An OpenClaw skill for monitoring and locking down your AI agent's outbound network traffic with Squid.

Your OpenClaw machine has your emails, keys, files, and credentials in one place. Your agent touches all of it — and it's making network calls you've never seen or approved. This skill fixes that.

**Default behavior: fully transparent. Nothing is blocked. All traffic is logged.**

You review daily reports for a few days, then explicitly enable blocking when you're ready.

---

## How it works

**Step 1 — Install (monitor mode)**
```bash
sudo bash scripts/install.sh
```
Squid installs and starts logging all outbound traffic. Nothing is blocked.

**Step 2 — Review daily reports**
```bash
bash scripts/daily-report.sh
```
Run this each morning. See exactly what your agent is calling, how often, and from where. Every report ends with a reminder that you're still in monitor mode and what to do next.

**Step 3 — Enable blocking when ready**
```bash
sudo bash scripts/enable-blocking.sh
```
After a few days of reviewing reports, run this to activate:
- Hand-curated telemetry blocklist (Datadog, Sentry, Segment, Mixpanel, ~20 others)
- Community blocklist (~460k domains from Hagezi + StevenBlack)

Everything else remains allowed. This is not deny-by-default — it's a blocklist layer on an otherwise open proxy.

**Step 4 — Deny-by-default (optional, advanced)**

Build an allowlist from your observed traffic logs, then swap in `references/squid.conf` for full deny-by-default mode. See SKILL.md for details.

---

## What's included

| File | Purpose |
|------|---------|
| `scripts/install.sh` | Full Ubuntu install (squid-openssl, SSL bump, iptables) |
| `scripts/daily-report.sh` | Traffic summary for the last 24h |
| `scripts/enable-blocking.sh` | Activates telemetry + community blocklists |
| `scripts/update-blocklists.sh` | Nightly blocklist updater (Hagezi + StevenBlack) |
| `references/squid.conf` | Phase 3 deny-by-default config |
| `references/telemetry-blocklist.conf` | Hand-curated telemetry blocklist |
| `references/allowlist.txt` | Common OpenClaw domains (Anthropic, Telegram, GitHub, Google, npm, etc.) |

---

## Install as an OpenClaw skill

Download `squid-proxy-lockdown.skill` from [Releases](../../releases) and install:

```bash
openclaw skills install squid-proxy-lockdown.skill
```

---

## Recovery

If Squid breaks connectivity at any point:

```bash
sudo iptables -t nat -F OUTPUT && sudo systemctl stop squid
```

---

## Background

Built while setting up network monitoring for an OpenClaw VM. Full writeup and what we actually found in the traffic logs: [link coming soon]
