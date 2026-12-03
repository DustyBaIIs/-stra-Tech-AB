#!/usr/bin/env bash
set +e
PASS=0
FAIL=0
check() {
  label="$1"; shift
  echo
  echo "== $label =="
  if "$@"; then echo "PASS: $label"; PASS=$((PASS+1)); else echo "FAIL: $label"; FAIL=$((FAIL+1)); fi
}
all_services_running() {
  expected="$(docker compose config --services | sort)"
  actual="$(docker compose ps --services --filter status=running | sort)"
  [ "$actual" = "$expected" ]
}
container_ip() {
  docker inspect "$1" --format '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}'
}
static_ips_are_assigned() {
  [ "$(container_ip nordtech-client1-1)" = "172.28.10.11" ] &&
    [ "$(container_ip nordtech-client2-1)" = "172.28.10.12" ] &&
    [ "$(container_ip nordtech-client3-1)" = "172.28.10.13" ] &&
    [ "$(container_ip nordtech-client4-1)" = "172.28.10.14" ] &&
    [ "$(container_ip nordtech-webserver-1)" = "172.28.20.10" ] &&
    [ "$(container_ip nordtech-fileserver-1)" = "172.28.20.20" ] &&
    [ "$(container_ip nordtech-backupserver-1)" = "172.28.30.10" ] &&
    [ "$(docker inspect nt-router --format '{{(index .NetworkSettings.Networks "nordtech_nt-clients").IPAddress}}')" = "172.28.10.1" ] &&
    [ "$(docker inspect nt-router --format '{{(index .NetworkSettings.Networks "nordtech_nt-servers").IPAddress}}')" = "172.28.20.1" ] &&
    [ "$(docker inspect nt-router --format '{{(index .NetworkSettings.Networks "nordtech_nt-backup").IPAddress}}')" = "172.28.30.1" ]
}
client_ssh_to_backup_is_blocked() {
  if timeout 8 docker compose exec -T client1 sh -lc \
    'sshpass -p Student123! ssh -o StrictHostKeyChecking=no -o ConnectTimeout=3 student@172.28.30.10 true'; then
    echo "Client SSH unexpectedly reached the backup server."
    return 1
  fi
}
backup_succeeds_and_is_logged() {
  docker compose exec -T backupserver /usr/local/bin/backup.sh &&
    docker compose exec -T backupserver sh -lc \
      'grep -q "BACKUP OK" /var/log/nordtech/backup.log'
}
check "All Compose services are running" all_services_running
check "Three Docker networks exist" bash -c 'docker network inspect nordtech_nt-clients nordtech_nt-servers nordtech_nt-backup >/dev/null'
check "Static IP plan is applied" static_ips_are_assigned
check "Client reaches web server by HTTP" bash -c 'docker compose exec -T client1 curl --max-time 8 -fsS http://172.28.20.10 | grep -q "NordTech Solutions"'
check "Client reaches file server network" docker compose exec -T client1 ping -c 2 -W 2 172.28.20.20
check "Client reaches backup network by routing" docker compose exec -T client1 ping -c 2 -W 2 172.28.30.10
check "Router forwarding is enabled" docker compose exec -T router sh -lc 'test "$(sysctl -n net.ipv4.ip_forward)" = 1'
check "HTTP firewall rule is loaded" bash -c 'docker compose exec -T router nft list chain inet filter forward | grep -Fq "tcp dport 80 accept"'
check "SSH to file server works" bash -c 'timeout 8 docker compose exec -T client1 bash -lc "sshpass -p Admin123! ssh -o StrictHostKeyChecking=no -o ConnectTimeout=3 adminuser@172.28.20.20 true"'
check "Client SSH to backup server is blocked" client_ssh_to_backup_is_blocked
check "Backup Cron job is installed" docker compose exec -T backupserver sh -lc 'grep -Fq "/usr/local/bin/backup.sh" /etc/cron.d/nordtech-backup'
check "Rsync backup succeeds and is logged" backup_succeeds_and_is_logged
echo
echo "Sammanfattning: $PASS godkända kontrollkommandon, $FAIL misslyckade."
[ "$FAIL" -eq 0 ]
