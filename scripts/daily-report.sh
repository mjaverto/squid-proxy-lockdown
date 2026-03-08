#!/bin/bash
# squid-proxy-lockdown: daily traffic report
# Shows top destinations from the last 24 hours of Squid logs.
# Run this for a few days before deciding to enable blocking.
# Usage: bash scripts/daily-report.sh [hours=24]

HOURS=${1:-24}
LOG=/var/log/squid/access.log
SINCE=$(date -d "$HOURS hours ago" +%s)

echo "=================================================="
echo " Squid Traffic Report — last ${HOURS}h"
echo " $(date '+%Y-%m-%d %H:%M')"
echo "=================================================="

if [ ! -f "$LOG" ]; then
  echo "No log file found at $LOG"
  exit 1
fi

# Filter to last N hours
RECENT=$(awk -v since="$SINCE" '$1 >= since' "$LOG")

TOTAL=$(echo "$RECENT" | grep -c "." || true)
echo ""
echo "Total requests: $TOTAL"
echo ""

echo "-- Top 30 destinations --"
echo "$RECENT" \
  | awk '{
      # Extract hostname from URL or CONNECT
      if ($7 ~ /CONNECT/) { host=$7; sub(/:.*/, "", host) }
      else { host=$7; sub(/https?:\/\//, "", host); sub(/\/.*/, "", host); sub(/:.*/, "", host) }
      print host
    }' \
  | grep -v "^-$\|^$" \
  | sort | uniq -c | sort -rn \
  | head -30 \
  | awk '{printf "  %6d  %s\n", $1, $2}'

echo ""
echo "-- By result code --"
echo "$RECENT" \
  | awk '{print $9}' \
  | sort | uniq -c | sort -rn \
  | awk '{printf "  %6d  %s\n", $1, $2}'

echo ""
echo "=================================================="
echo " Nothing is being blocked. This is monitor mode."
echo " Review the destinations above for a few days."
echo " When ready to enable blocking, run:"
echo "   sudo bash scripts/enable-blocking.sh"
echo "=================================================="
