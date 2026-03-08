# squid-proxy-lockdown

An OpenClaw skill for setting up Squid proxy on an Ubuntu VM to monitor and lock down your AI agent's outbound network traffic.

Your OpenClaw machine has your emails, keys, files, and credentials in one place. Your agent touches all of it — and it's making network calls you've never seen or approved. This skill fixes that.

## What's included

- `scripts/install.sh` — Full Squid install on Ubuntu (squid-openssl, SSL bump, iptables transparent proxy)
- `scripts/update-blocklists.sh` — Nightly community blocklist updater (Hagezi + StevenBlack, ~460k domains)
- `references/squid.conf` — Working Phase 3 config (deny-by-default with allowlist)
- `references/telemetry-blocklist.conf` — Hand-curated telemetry blocklist (Datadog, Sentry, Segment, etc.)
- `references/allowlist.txt` — Common OpenClaw domains to approve (Anthropic, Telegram, GitHub, Google, npm, etc.)

## Three-phase approach

**Phase 1 — Monitor**: Install Squid, log everything, block nothing. Watch what your agent actually calls.

**Phase 2 — Blocklists**: Apply telemetry + community blocklists while still wide-open. Safe to enable immediately.

**Phase 3 — Deny-by-default**: Flip to allowlist-only mode. Anything not on the list doesn't leave.

## Quick start

```bash
bash scripts/install.sh
sudo tail -f /var/log/squid/access.log
```

## Install as an OpenClaw skill

Download `squid-proxy-lockdown.skill` from [Releases](../../releases) and install via the OpenClaw CLI:

```bash
openclaw skills install squid-proxy-lockdown.skill
```

## Background

Built while setting up network monitoring for an OpenClaw VM. Full writeup: [Locking down your AI agent's network traffic with Squid](#)

## Recovery

If something breaks connectivity:

```bash
sudo iptables -t nat -F OUTPUT && sudo systemctl stop squid
```
