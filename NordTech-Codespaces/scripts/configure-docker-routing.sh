#!/usr/bin/env bash
set -euo pipefail

if [[ "$EUID" -ne 0 ]]; then
  echo "Kör skriptet som root: sudo bash scripts/configure-docker-routing.sh" >&2
  exit 1
fi

command -v docker >/dev/null
command -v iptables >/dev/null
command -v ip >/dev/null

declare -A BRIDGES
declare -A SUBNETS=(
  [clients]="172.28.10.0/24"
  [servers]="172.28.20.0/24"
  [backup]="172.28.30.0/24"
)

for network in clients servers backup; do
  network_id="$(docker network inspect --format '{{.Id}}' "nordtech_nt-$network")"
  bridge="br-${network_id:0:12}"
  ip link show "$bridge" >/dev/null
  BRIDGES["$network"]="$bridge"
done

chain=NORDTECH_DOCKER_ROUTING
if ! iptables -t raw -L "$chain" -n >/dev/null 2>&1; then
  iptables -t raw -N "$chain"
fi
iptables -t raw -F "$chain"

while iptables -t raw -D PREROUTING -j "$chain" 2>/dev/null; do
  :
done
iptables -t raw -I PREROUTING 1 -j "$chain"

for source in clients servers backup; do
  for destination in clients servers backup; do
    [[ "$source" == "$destination" ]] && continue

    source_bridge="${BRIDGES[$source]}"
    source_subnet="${SUBNETS[$source]}"
    destination_subnet="${SUBNETS[$destination]}"
    rule=(-i "$source_bridge" -s "$source_subnet" -d "$destination_subnet" -j ACCEPT)

    while iptables -t raw -D PREROUTING "${rule[@]}" 2>/dev/null; do
      :
    done
    iptables -t raw -A "$chain" "${rule[@]}"
  done
done

echo "Docker-värden tillåter nu routad trafik mellan NordTech-näten."
echo "nftables på routern avgör fortfarande vilka anslutningar som tillåts."
