#!/bin/bash
# squid-proxy-lockdown: Phase 1 install script
# Sets up Squid on Ubuntu for OpenClaw traffic monitoring
# Run as a user with sudo access. Have SSH recovery ready before running.
set -euo pipefail

echo "==> Installing squid-openssl (NOT the default squid package)"
sudo apt-get update -qq
sudo apt-get install -y squid-openssl

echo "==> Generating SSL bump CA cert"
sudo mkdir -p /etc/squid/ssl
sudo openssl req -new -newkey rsa:4096 -sha256 -days 3650 -nodes -x509 \
  -subj "/CN=Squid CA/O=OpenClaw/C=US" \
  -keyout /etc/squid/ssl/squid.key \
  -out /etc/squid/ssl/squid.pem
sudo chown proxy:proxy /etc/squid/ssl/squid.key /etc/squid/ssl/squid.pem
sudo chmod 600 /etc/squid/ssl/squid.key

echo "==> Initializing SSL cert database"
sudo /usr/lib/squid/security_file_certgen -c -s /var/spool/squid/ssl_db -M 4MB
sudo chown -R proxy:proxy /var/spool/squid/ssl_db

echo "==> Writing squid.conf"
sudo cp /etc/squid/squid.conf /etc/squid/squid.conf.bak 2>/dev/null || true
sudo tee /etc/squid/squid.conf > /dev/null << 'SQUIDCONF'
# OpenClaw Squid proxy — Phase 1 (monitor mode, block nothing)
http_port 3128
http_port 3129 intercept
https_port 3130 intercept ssl-bump \
  cert=/etc/squid/ssl/squid.pem \
  key=/etc/squid/ssl/squid.key \
  options=NO_SSLv3

sslcrtd_program /usr/lib/squid/security_file_certgen -s /var/spool/squid/ssl_db -M 4MB
sslcrtd_children 8 startup=1 idle=1

acl step1 at_step SslBump1
acl step2 at_step SslBump2
ssl_bump peek step1
ssl_bump peek step2
ssl_bump splice all

tls_outgoing_options cafile=/etc/ssl/certs/ca-certificates.crt min-version=1.2

access_log /var/log/squid/access.log squid
logfile_rotate 7
dns_nameservers 8.8.8.8 1.1.1.1

# Phase 2: uncomment once telemetry-blocklist.conf is in place
# include /etc/squid/telemetry-blocklist.conf
# acl community_blocked dstdomain "/etc/squid/community-blocklist.txt"

# Phase 3: uncomment and build allowlist.txt before enabling
# acl allowed_domains dstdomain "/etc/squid/allowlist.txt"

# Phase 1: allow everything, just log
http_access allow all

# Phase 3 rules (replace the allow all above):
# http_access deny telemetry_blocked
# http_access deny community_blocked
# http_access allow localhost
# http_access allow allowed_domains
# http_access deny all

cache_mem 64 MB
maximum_object_size 10 MB
cache_dir ufs /var/spool/squid 512 16 256
coredump_dir /var/spool/squid

forwarded_for off
via off
SQUIDCONF

echo "==> Starting Squid"
sudo systemctl enable squid
sudo systemctl restart squid
sleep 2
sudo systemctl is-active squid

echo "==> Setting iptables transparent redirect rules"
# Exclude proxy user (uid 13) from redirect — needed for blocklist fetching
sudo iptables -t nat -A OUTPUT -m owner --uid-owner proxy -j RETURN
# Redirect local HTTP/HTTPS to Squid intercept ports
sudo iptables -t nat -A OUTPUT -p tcp --dport 80 -j REDIRECT --to-port 3129
sudo iptables -t nat -A OUTPUT -p tcp --dport 443 -j REDIRECT --to-port 3130

echo "==> Persisting iptables rules"
sudo apt-get install -y iptables-persistent
sudo netfilter-persistent save

echo ""
echo "=================================================="
echo " Squid is running in MONITOR MODE."
echo " Nothing is blocked. All traffic is being logged."
echo "=================================================="
echo ""
echo "Next steps:"
echo "  1. Run daily-report.sh each morning to see what your agent calls:"
echo "       bash scripts/daily-report.sh"
echo ""
echo "  2. After a few days, enable blocking when you're ready:"
echo "       sudo bash scripts/enable-blocking.sh"
echo ""
echo "  3. Live traffic:"
echo "       sudo tail -f /var/log/squid/access.log"
echo ""
echo "RECOVERY — if connectivity breaks:"
echo "  sudo iptables -t nat -F OUTPUT && sudo systemctl stop squid"
