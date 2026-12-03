# NordTech Solutions AB – nätverkslab i GitHub Codespaces

Varje klient/server är en separat Linux-container. De tre Docker bridge-nätverken fungerar som tre separata virtuella nätverkssegment/switchar.


## Innehåll

- 4 klienter: `client1`–`client4`
- 3 separata nätverk: `nt-clients`, `nt-servers`, `nt-backup`
- Linuxrouter med tre nätverkskort och IP-forwarding
- Webbserver med intern Nginx-webbplats
- Filserver med SSH och separata användarbehörigheter
- Backupserver med rsync, Bash, Cron och loggning
- nftables-brandvägg med flera regler
- testskript, felövningar och dokumentation

## 1. Starta i Codespaces

Öppna GitHub-repot i Codespaces. I terminalen, gå till projektmappen och kör:

```bash
docker compose build
docker compose up -d
docker compose ps
```

Vänta cirka 20–40 sekunder första gången medan containrarna startar.

Docker blockerar som standard paket som är adresserade till containrar i ett
annat bridge-nät. Lägg till de snäva undantag som behövs för att paketen ska nå
Linuxroutern:

```bash
sudo bash scripts/configure-docker-routing.sh
```

Undantagen gäller endast NordTech-subnäten; routerns nftables-regler styr
fortfarande trafiken mellan tjänsterna. Kör kommandot igen efter att Docker-
nätverken har skapats om (till exempel efter `docker compose down`). Skriptet är
idempotent.

Visa loggar:

```bash
docker compose logs -f
```

Avsluta loggvisningen med `Ctrl+C`. Det stoppar inte containrarna.

## 2. Nätverksplan

| Nätverk / virtuell switch | Subnät | Router-IP | Användning |
|---|---|---|---|
| `nt-clients` | `172.28.10.0/24` | `172.28.10.1` | Fyra klienter |
| `nt-servers` | `172.28.20.0/24` | `172.28.20.1` | Webb- och filserver |
| `nt-backup` | `172.28.30.0/24` | `172.28.30.1` | Backupserver |

| Enhet | Fast IP |
|---|---|
| router (klientnät) | `172.28.10.1` |
| router (servernät) | `172.28.20.1` |
| router (backupnät) | `172.28.30.1` |
| client1 | `172.28.10.11` |
| client2 | `172.28.10.12` |
| client3 | `172.28.10.13` |
| client4 | `172.28.10.14` |
| webserver | `172.28.20.10` |
| fileserver | `172.28.20.20` |
| backupserver | `172.28.30.10` |

Alla klienter och servrar har statiska adresser i `compose.yaml`. Rutterna till de andra subnäten läggs in vid containerstart via Linux-kommandot `ip route`.

## 3. Kontrollera att allt fungerar

Kör testskriptet:

```bash
bash scripts/test-all.sh
```

Testa webbplatsen från client1:

```bash
docker compose exec client1 curl -I http://172.28.20.10
docker compose exec client1 curl http://172.28.20.10
```

Testa routing från client1:

```bash
docker compose exec client1 ping -c 3 172.28.20.10
docker compose exec client1 ping -c 3 172.28.30.10
```

Testa SSH från client1 till filservern:

```bash
docker compose exec client1 ssh -o StrictHostKeyChecking=no adminuser@172.28.20.20
```

Lösenord i denna övningsmiljö: `Admin123!`
Avsluta SSH-sessionen med `exit`.

Klientnätet får avsiktligt inte SSH-ansluta direkt till backupservern. Den åtkomsten blockeras av brandväggen; backupservern ansluter i stället till filservern.

## 4. Användarkonton och behörigheter

På filservern finns:
- `adminuser` – administratör med sudo och skrivbehörighet till `/srv/share`
- `readuser` – läsbehörighet till `/srv/public`
- `backupuser` – används av backupservern för att läsa `/srv/share`

Lösenord för labben:
- `adminuser`: `Admin123!`
- `readuser`: `ReadOnly123!`
- `backupuser`: `Backup123!`

Det här är testlösenord. Använd aldrig dessa lösenord i ett riktigt system.

Testa:

```bash
docker compose exec fileserver bash -lc "id adminuser; id readuser; id backupuser; ls -ld /srv/share /srv/public"
docker compose exec fileserver su -s /bin/bash -c "touch /srv/share/testfil.txt" adminuser
docker compose exec fileserver su -s /bin/bash -c "cat /srv/public/info.txt" readuser
```

`readuser` ska inte kunna skriva i `/srv/public`.

## 5. Brandvägg

Brandväggen körs på Linuxroutern med nftables. Reglerna finns i `config/router.nft`.

Reglerna:
1. Tillåt etablerade anslutningar och loopback.
2. Tillåt klientnätet att nå webbservern på TCP-port 80.
3. Tillåt klientnätet att SSH:a till filservern på TCP-port 22.
4. Tillåt backupservern att SSH:a till filservern på TCP-port 22.
5. Tillåt SSH till själva routern från klientnätet.
6. Blockera övrig inkommande och vidarebefordrad trafik som standard.

Visa reglerna:

```bash
docker compose exec router nft list ruleset
```

Testa att webbservern kan nås:

```bash
docker compose exec client1 curl -I http://172.28.20.10
```

Testa att klientnätet inte får SSH-ansluta direkt till backupservern:

```bash
docker compose exec client1 bash -lc "timeout 4 ssh -o ConnectTimeout=3 student@172.28.30.10"
```

Det testet ska misslyckas eftersom brandväggen inte tillåter den trafiken.

## 6. Automatiserad backup med rsync, Bash och Cron

Backupservern kör `scripts/backup.sh` automatiskt varje minut via Cron. Skriptet:
- hämtar `/srv/share` från filservern med rsync över SSH
- sparar en tidsstämplad kopia under `/backups`
- uppdaterar mappen `/backups/latest`
- skriver resultat till `/var/log/nordtech/backup.log`

Visa backupkörningar:

```bash
docker compose exec backupserver tail -n 30 /var/log/nordtech/backup.log
docker compose exec backupserver ls -lah /backups
```

Kör backup manuellt:

```bash
docker compose exec backupserver /usr/local/bin/backup.sh
```

Testa återställning:

```bash
docker compose exec fileserver bash -lc "echo 'Viktig rapport' > /srv/share/rapport.txt"
docker compose exec backupserver /usr/local/bin/backup.sh
docker compose exec fileserver rm /srv/share/rapport.txt
docker compose exec fileserver test ! -f /srv/share/rapport.txt && echo "Filen är borttagen"
docker compose exec backupserver bash -lc "ls -l /backups/latest"
```

Återställ filen genom att kopiera från senaste backup till filservern:

```bash
docker compose exec backupserver bash -lc "sshpass -p 'Admin123!' scp -o StrictHostKeyChecking=no /backups/latest/rapport.txt adminuser@172.28.20.20:/tmp/rapport.txt"
docker compose exec fileserver bash -lc "sudo -u adminuser cp /tmp/rapport.txt /srv/share/rapport.txt"
docker compose exec fileserver cat /srv/share/rapport.txt
```

Om du vill återställa en annan fil byter du `rapport.txt` mot filens namn.

## 7. Simulera två nätverksfel

Felen görs medvetet och återställs direkt efter testet. Kör inte flera fel samtidigt.

### Fel 1 – ta bort klientens route till servernätet

```bash
docker compose exec client1 ip route del 172.28.20.0/24
docker compose exec client1 ping -c 2 172.28.20.10
```

Ping ska nu misslyckas. Återställ:

```bash
docker compose exec client1 ip route add 172.28.20.0/24 via 172.28.10.1
docker compose exec client1 ping -c 2 172.28.20.10
```

### Fel 2 – stäng av routing på Linuxroutern

```bash
docker compose exec router sysctl -w net.ipv4.ip_forward=0
docker compose exec client1 ping -c 2 172.28.20.10
```

Trafik mellan näten ska nu misslyckas. Återställ:

```bash
docker compose exec router sysctl -w net.ipv4.ip_forward=1
docker compose exec client1 ping -c 2 172.28.20.10
```

Kör båda simuleringarna och kontrollera att nätet återställs efter varje fel:

```bash
bash scripts/test-network-failures.sh
```

Skriptet återställer klientens route och routerns IP-forwarding även om ett test
avbryts. Dokumentera vad du såg, felorsak, felsökningskommando och lösning i
`docs/testprotokoll.md`.

## 8. Felsökning

```bash
docker compose ps
docker compose logs router
docker compose logs fileserver
docker compose logs backupserver
docker network ls
docker network inspect nordtech_nt-clients
docker compose exec client1 ip route
docker compose exec router ip addr
docker compose exec router nft list ruleset
```

Vanliga orsaker:
- Container har inte startat: kontrollera `docker compose logs <namn>`.
- Webbplatsen svarar inte: kontrollera Nginx med `docker compose logs webserver`.
- Routing fungerar inte: kontrollera `ip route` på klienten och `ip_forward` på routern.
- SSH fungerar inte: kontrollera att containern kör och att rätt brandväggsregel finns.
- Backup saknas: kontrollera SSH-inloggning, `/var/log/nordtech/backup.log` och att Cron körs.

## 9. Stäng av labben

```bash
docker compose down
```

Ta bort även volymdata (backupfiler och loggar) endast om du vill börja om helt:

```bash
docker compose down -v
```