#!/bin/bash
# squid-proxy-lockdown: enable Phase 2 blocking
# Run this after reviewing a few days of daily-report.sh output.
# Enables telemetry + community blocklists. Does NOT flip to deny-by-default.
# For full deny-by-default (Phase 3), see references/squid.conf.
set -euo pipefail

CONF=/etc/squid/squid.conf
TELEMETRY=/etc/squid/telemetry-blocklist.conf
COMMUNITY=/etc/squid/community-blocklist.txt

echo "==> Checking prerequisites..."

if [ ! -f "$TELEMETRY" ]; then
  echo "ERROR: $TELEMETRY not found."
  echo "Copy it first: sudo cp references/telemetry-blocklist.conf $TELEMETRY"
  exit 1
fi

if [ ! -f "$COMMUNITY" ]; then
  echo "  Community blocklist not found — running update now..."
  bash "$(dirname "$0")/update-blocklists.sh"
fi

echo "==> Enabling telemetry blocklist in squid.conf..."
sudo sed -i 's|^# include /etc/squid/telemetry-blocklist.conf|include /etc/squid/telemetry-blocklist.conf|' "$CONF"
sudo sed -i 's|^# acl community_blocked dstdomain|acl community_blocked dstdomain|' "$CONF"

echo "==> Enabling community blocklist ACL in access rules..."
# Replace the Phase 1 allow-all with Phase 2 rules
sudo sed -i 's|^http_access allow all$|# Phase 1 allow-all disabled — blocking active\nhttp_access deny telemetry_blocked\nhttp_access deny community_blocked\nhttp_access allow all|' "$CONF"

echo "==> Reloading Squid..."
sudo squid -k reconfigure
sleep 1
sudo systemctl is-active squid

echo ""
echo "Done. Blocking is now active:"
echo "  - Telemetry domains (Datadog, Sentry, Segment, etc.): BLOCKED"
echo "  - Community blocklist (~460k ad/tracker domains): BLOCKED"
echo "  - Everything else: still ALLOWED (not deny-by-default yet)"
echo ""
echo "Monitor denials: sudo grep DENIED /var/log/squid/access.log | tail -20"
echo "For full deny-by-default (Phase 3), see: references/squid.conf"
