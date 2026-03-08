---
name: squid-proxy-lockdown
description: Set up Squid proxy on an Ubuntu VM to monitor and lock down outbound network traffic from an OpenClaw agent. Use when setting up traffic monitoring, reviewing daily traffic reports, enabling blocklists, or flipping to deny-by-default mode. Default install is fully transparent — logs everything, blocks nothing. User explicitly enables blocking after reviewing reports.
---

# squid-proxy-lockdown

Monitors and optionally locks down outbound network traffic from an OpenClaw VM using Squid.

**Default behavior: fully transparent. Nothing is blocked. All traffic is logged.**

The workflow is:
1. Install (monitor mode — log everything, block nothing)
2. Run `daily-report.sh` for a few days to see what your agent actually calls
3. When ready, run `enable-blocking.sh` to activate telemetry + community blocklists
4. Optionally: flip to full deny-by-default using `references/squid.conf`

## Critical gotchas

1. **Install `squid-openssl`, not `squid`** — Ubuntu's default package lacks SSL support; ssl-bump fails silently
2. **Have SSH recovery ready before touching iptables** — a broken transparent redirect kills the agent immediately
3. **Blocklist fetch script must run as proxy user (uid 13)** — regular curl gets intercepted by its own iptables rules
4. **Recovery if connectivity breaks:**
   ```bash
   sudo iptables -t nat -F OUTPUT
   sudo systemctl stop squid
   systemctl --user restart openclaw-gateway
   ```

## Step 1: Install (monitor mode)

```bash
sudo bash scripts/install.sh
```

After install, Squid is running in fully transparent monitor mode. **Nothing is blocked.** All outbound HTTP/HTTPS traffic is logged to `/var/log/squid/access.log`.

Confirm it's working:
```bash
sudo tail -f /var/log/squid/access.log
```

## Step 2: Review daily reports

Run this each morning for a few days to see where your agent is calling:

```bash
bash scripts/daily-report.sh
```

The report shows the top 30 destinations, request counts, and result codes. Every report ends with a reminder that nothing is blocked and instructions for when you're ready to enable blocking.

Set up a daily cron to deliver the report automatically:
```bash
echo "0 7 * * * root bash /path/to/scripts/daily-report.sh >> /var/log/squid/daily-report.log 2>&1" | sudo tee /etc/cron.d/squid-daily-report
```

## Step 3: Enable blocking (when ready)

After reviewing a few days of reports:

```bash
sudo bash scripts/enable-blocking.sh
```

This enables:
- **Telemetry blocklist** (`telemetry-blocklist.conf`) — Datadog, Sentry, Segment, Mixpanel, and ~20 other known telemetry services
- **Community blocklist** (~460k domains from Hagezi + StevenBlack) — ads, trackers, malware

Everything else remains **allowed**. This is not deny-by-default — it's a blocklist layer on top of an otherwise open proxy.

Monitor what's being blocked:
```bash
sudo grep DENIED /var/log/squid/access.log | tail -20
```

## Step 4: Deny-by-default (optional, advanced)

If you want to allow only known-good domains and block everything else:

1. Build an allowlist from observed traffic:
   ```bash
   sudo awk '$9 == 200 {print $7}' /var/log/squid/access.log \
     | grep -oP '(?<=://)[^/]+' | sort -u
   ```
2. Edit `/etc/squid/allowlist.txt` — use `references/allowlist.txt` as a starting point
3. Replace `/etc/squid/squid.conf` with `references/squid.conf` (Phase 3 config)
4. `sudo systemctl restart squid`

## Community blocklists

Updated nightly via cron (installed by `enable-blocking.sh`):
- [Hagezi DNS Blocklists](https://github.com/hagezi/dns-blocklists) — pro tier + native OS telemetry (Apple, Microsoft, Amazon)
- [StevenBlack/hosts](https://github.com/StevenBlack/hosts) — unified ads, trackers, malware (~100k stars)

Combined: ~460k unique domains. Run manually anytime:
```bash
sudo bash scripts/update-blocklists.sh
```

## Reference files

- `references/squid.conf` — Phase 3 deny-by-default config
- `references/telemetry-blocklist.conf` — hand-curated telemetry blocklist
- `references/allowlist.txt` — common OpenClaw domains (Anthropic, Telegram, GitHub, Google, npm, etc.)
