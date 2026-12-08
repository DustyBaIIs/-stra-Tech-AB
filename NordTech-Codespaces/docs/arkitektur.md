# Så fungerar nätverket

Labben har tre separata nätverk:

- **Klientnätet** – fyra klientdatorer
- **Servernätet** – webbserver och filserver
- **Backupnätet** – backupserver

En Linuxrouter kopplar ihop nätverken. Routerns brandvägg släpper bara igenom
trafik som behövs, till exempel webbtrafik till webbservern och SSH till
filservern. Övrig trafik blockeras.

Alla datorer har fasta IP-adresser. Docker behöver också en särskild
routingregel på värden för att trafiken ska nå routern. Kör
`sudo bash scripts/configure-docker-routing.sh` när Compose-nätverken har
startats.

Backupservern kör en backup varje minut. Den kopierar filserverns delade filer
med rsync över SSH. Kopior och loggar sparas på backupservern.
