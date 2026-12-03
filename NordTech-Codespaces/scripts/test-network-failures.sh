#!/usr/bin/env bash
set -euo pipefail

check_route() {
  docker compose exec -T client1 ping -c 1 -W 2 172.28.20.20
}

restore_network() {
  docker compose exec -T client1 ip route replace 172.28.20.0/24 via 172.28.10.1 ||
    echo "Kunde inte återställa klientens route." >&2
  docker compose exec -T router sysctl -w net.ipv4.ip_forward=1 ||
    echo "Kunde inte aktivera IP-forwarding på routern." >&2
}

trap restore_network EXIT

echo "Kontrollerar fungerande routing före felsimuleringarna."
check_route

echo "Fel 1: tar bort klientens route till servernätet."
docker compose exec -T client1 ip route del 172.28.20.0/24
if check_route; then
  echo "Fel: trafiken fungerar trots att klientens route saknas." >&2
  exit 1
fi
echo "Godkänt: trafiken fallerar när klientens route tas bort."
docker compose exec -T client1 ip route replace 172.28.20.0/24 via 172.28.10.1
check_route
echo "Godkänt: trafiken fungerar efter att klientens route återställts."

echo "Fel 2: stänger av IP-forwarding på routern."
docker compose exec -T router sysctl -w net.ipv4.ip_forward=0
if check_route; then
  echo "Fel: trafiken fungerar trots avstängd IP-forwarding." >&2
  exit 1
fi
echo "Godkänt: trafiken fallerar när IP-forwarding stängs av."
docker compose exec -T router sysctl -w net.ipv4.ip_forward=1
check_route
echo "Godkänt: trafiken fungerar efter att IP-forwarding återställts."
