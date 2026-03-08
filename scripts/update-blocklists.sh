#!/bin/bash
# squid-proxy-lockdown: nightly community blocklist update
# Fetches Hagezi + StevenBlack, deduplicates, hot-reloads Squid
# Run as root (or via sudo cron). Fetches via proxy user to bypass iptables redirect.
set -euo pipefail

LOG=/var/log/squid/blocklist-update.log
DEST=/etc/squid/community-blocklist.txt
TMP=$(mktemp -d)
trap "rm -rf $TMP" EXIT
FETCH="sudo -u proxy curl -sf --max-time 30"

ts() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"; }
ts "Updating community blocklists..." | tee -a $LOG

ts "  Hagezi pro..." | tee -a $LOG
$FETCH "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/domains/pro.txt" -o $TMP/hagezi-pro.txt

ts "  Hagezi native trackers (Windows/Apple/Amazon)..." | tee -a $LOG
for native in winoffice apple amazon; do
  $FETCH "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/domains/native.${native}.txt" >> $TMP/hagezi-native.txt || true
done

ts "  StevenBlack unified..." | tee -a $LOG
$FETCH "https://raw.githubusercontent.com/StevenBlack/hosts/master/hosts" -o $TMP/stevenblack.txt

ts "  Merging + deduplicating..." | tee -a $LOG
{
  grep "^0\.0\.0\.0 " $TMP/stevenblack.txt | awk '{print $2}' | grep -v "^0\.0\.0\.0$\|localhost"
  grep -h "^[^#]" $TMP/hagezi-pro.txt $TMP/hagezi-native.txt 2>/dev/null | grep -v "^$"
} | sort -u | grep -v "^$" > $TMP/combined.txt

COUNT=$(wc -l < $TMP/combined.txt)
cp $TMP/combined.txt $DEST
ts "  $COUNT unique domains written to $DEST" | tee -a $LOG

if grep -q "community_blocked" /etc/squid/squid.conf 2>/dev/null && ! grep -q "^# acl community_blocked" /etc/squid/squid.conf; then
  squid -k reconfigure && ts "  Squid reloaded." | tee -a $LOG
else
  ts "  Squid not reloaded (community_blocked ACL not active yet — Phase 2+ only)." | tee -a $LOG
fi
ts "Done." | tee -a $LOG
