---
name: squid-proxy-lockdown
description: Set up Squid proxy on an Ubuntu VM to monitor and lock down outbound network traffic from an OpenClaw agent. Use when setting up traffic monitoring (Phase 1), building an allowlist from observed traffic (Phase 2), or flipping to deny-by-default mode (Phase 3). Covers install, SSL bump config, iptables transparent proxy, telemetry blocklists, community blocklists, and allowlist management.
---

# squid-proxy-lockdown

Three-phase approach to securing outbound traffic on an OpenClaw Ubuntu VM.

- **Phase 1 — Monitor**: Install Squid, log everything, block nothing
- **Phase 2 — Blocklists**: Apply telemetry + community blocklists while still wide-open
- **Phase 3 — Deny-by-default**: Flip to allowlist-only mode

## Critical gotchas

1. **Install `squid-openssl`, not `squid`** — Ubuntu's default package lacks SSL support; ssl-bump will fail silently
2. **Set up SSH recovery before touching iptables** — a broken transparent redirect kills the agent immediately
3. **Blocklist update script must fetch as the proxy user (uid 13)** — regular user curl gets intercepted by its own iptables rules
4. **Recovery commands** if Squid breaks connectivity:
   ```bash
   sudo iptables -t nat -F OUTPUT
   sudo systemctl stop squid
   systemctl --user restart openclaw-gateway
   ```

## Phase 1: Install and monitor

```bash
bash scripts/install.sh
```

This script:
- Installs `squid-openssl`
- Generates a self-signed CA cert for SSL bump
- Writes the base squid.conf (explicit proxy on 3128, intercept on 3129/3130)
- Sets iptables rules to redirect all port 80/443 traffic through Squid
- Starts Squid and enables it on boot

After install, verify traffic is flowing through the proxy:
```bash
sudo tail -f /var/log/squid/access.log
```

To see top destinations:
```bash
sudo awk '{print $7}' /var/log/squid/access.log | sort | uniq -c | sort -rn | head -20
```

## Phase 2: Apply blocklists

Copy reference files into place and set up nightly updates:

```bash
sudo cp references/telemetry-blocklist.conf /etc/squid/telemetry-blocklist.conf
sudo squid -k reconfigure

# Set up nightly community blocklist updates (runs as root via cron)
sudo cp scripts/update-blocklists.sh /usr/local/bin/update-squid-blocklists.sh
sudo chmod +x /usr/local/bin/update-squid-blocklists.sh
sudo /usr/local/bin/update-squid-blocklists.sh   # run once immediately
echo "15 2 * * * root /usr/local/bin/update-squid-blocklists.sh" | sudo tee /etc/cron.d/squid-blocklists
```

Blocklist sources (fetched nightly):
- [Hagezi DNS Blocklists](https://github.com/hagezi/dns-blocklists) — pro tier + native OS telemetry (Apple, Microsoft, Amazon)
- [StevenBlack/hosts](https://github.com/StevenBlack/hosts) — unified ads, trackers, and malware domains

Combined output: ~460k unique domains.

## Phase 3: Deny-by-default

Build your allowlist from observed traffic, then flip the config.

1. Generate an allowlist draft from access logs:
   ```bash
   sudo awk '$9 == 200 || $9 == 301 || $9 ~ /^TCP_TUNNEL/ {print $7}' /var/log/squid/access.log \
     | grep -oP '(?<=://)[^/]+' | sort -u
   ```
2. Review and edit `/etc/squid/allowlist.txt` — see `references/allowlist.txt` for a starting point covering common OpenClaw domains
3. Enable deny-by-default in squid.conf — the reference config already has these ACLs commented in; just remove the `#` from the deny-all line

Monitor the deny log after flipping:
```bash
sudo grep DENIED /var/log/squid/access.log | tail -50
```

## Config files

- `references/squid.conf` — full working config with ssl-bump, ACLs, and logging
- `references/telemetry-blocklist.conf` — hand-curated list: Datadog, Sentry, Segment, Mixpanel, etc.
- `references/allowlist.txt` — common OpenClaw domains (Anthropic, Telegram, GitHub, Google, npm, etc.)
