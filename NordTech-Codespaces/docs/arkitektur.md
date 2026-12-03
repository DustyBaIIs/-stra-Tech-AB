

Varje Docker bridge-nätverk är ett separat L2-nätverkssegment. I den här laborationen används de som virtuella switchar:
- `nt-clients`: klientdatorerna
- `nt-servers`: webbserver och filserver
- `nt-backup`: backupserver

Docker skapar nätverksbryggorna på Codespaces-värden. Routern är ansluten till alla tre segmenten och vidarebefordrar IP-paket mellan dem.

## Routing

Containrarna får statiska IP-adresser genom `ipv4_address` i Compose-filen. Vid start lägger startskripten in statiska rutter med `ip route replace`. Routern har `net.ipv4.ip_forward=1`.

Docker lägger även till värdregler som blockerar trafik adresserad till en
container i ett annat bridge-nät innan paketet når routern. Efter att Compose-
nätverken har startats körs `scripts/configure-docker-routing.sh` som root. Det
lägger in idempotenta undantag i värdens `raw/PREROUTING`, begränsade till de
tre NordTech-subnäten och respektive bridge-interface. Routerns nftables-
forwardkedja fortsätter att tillämpa tjänsternas åtkomstregler.

## Brandvägg

nftables körs i routercontainern. Forward-kedjan har standardpolicy `drop`, vilket betyder att trafik mellan nätverken blockeras om den inte uttryckligen tillåts. Tillåtna tjänster är HTTP från klienter till webbservern, SSH från klienter till filservern och SSH från backupservern till filservern.

## Backup

Backupserverns Cron kör Bash-skriptet varje minut. Skriptet använder rsync över SSH för att kopiera filserverns delade katalog. Varje körning får en tidsstämplad katalog, och `/backups/latest` pekar innehållsmässigt på den senaste kopian. Loggen sparas i `/var/log/nordtech/backup.log`.
