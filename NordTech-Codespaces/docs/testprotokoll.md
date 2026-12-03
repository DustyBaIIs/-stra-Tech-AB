# Testprotokoll

Testat 2026-12-03 i projektets Docker/Codespaces-miljö efter att
`docker compose up -d --force-recreate` körts och Docker-värdens routingregler
konfigurerats med `sudo bash scripts/configure-docker-routing.sh`.

## Resultat

| Krav/test | Resultat | Verifiering |
|---|---|---|
| Fyra klienter | Godkänt | `client1`–`client4` kör med adresserna `172.28.10.11`–`172.28.10.14`. |
| Tre nätverk/switchar | Godkänt | Bridge-näten `nt-clients`, `nt-servers` och `nt-backup` finns. |
| Router och servrar | Godkänt | Router, webbserver, filserver och backupserver är igång. |
| Statiska IP-adresser | Godkänt | `docker inspect` visar adresser enligt IP-planen. |
| Routing | Godkänt | client1 når filservern och backupservern; båda pingtesterna lyckades. |
| Brandvägg | Godkänt | nftables-reglerna är laddade. HTTP och tillåten SSH fungerar; klient-SSH till backupservern blockeras. |
| SSH och konton | Godkänt | client1 SSH:ar till filservern; `adminuser` kan skriva och `readuser` kan läsa men inte skriva. |
| Intern webbplats | Godkänt | client1 hämtar webbplatsen från `172.28.20.10`. |
| Automatiserad backup | Godkänt | Cron-jobbet finns och rsync-backup körs manuellt utan fel. |
| Backup-logg | Godkänt | Lyckade körningar loggas i `/var/log/nordtech/backup.log`. |
| Återställning | Godkänt | En testfil säkerhetskopierades, togs bort och återställdes från `/backups/latest`. |
| Nätverksfel 1 | Godkänt | När klientens route tas bort fallerar ping; efter återställning fungerar ping igen. |
| Nätverksfel 2 | Godkänt | När routerns IP-forwarding stängs av fallerar ping; efter återställning fungerar ping igen. |

`bash scripts/test-all.sh` rapporterade **12 godkända och 0 misslyckade
kontroller**. `bash scripts/test-network-failures.sh` verifierade båda
felsimuleringarna och återställde nätet.

## Felsökning

Routingfelet orsakades av Docker-värdens automatiskt skapade
`iptables`-regler i `raw/PREROUTING`. Reglerna kastade paket med mål-IP i ett
annat Docker-nät redan på källnätets bridge, innan paketet nådde Linuxroutern.
Det berörde klienttrafik till webb- och filservern samt backupserverns trafik
till filservern.

`scripts/configure-docker-routing.sh` skapar en hanterad regelkedja med snäva
undantag för trafik mellan de tre NordTech-subnäten och deras bridge-interface.
Den öppnar inte tjänster direkt: routerns nftables-regler fortsätter att styra
vilken trafik som får routas. Skriptet är idempotent och ska köras efter att
Compose-nätverken startats, samt igen om nätverken skapas om.

Cron kan köras medan ett avsiktligt nätverksfel simuleras. En sådan körning
loggas som misslyckad; nästa normala Cron-körning lyckades efter att routningen
återställts.
