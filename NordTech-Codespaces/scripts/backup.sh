#!/usr/bin/env bash
set -u
SOURCE="backupuser@172.28.20.20:/srv/share/"
BASE="/backups"
STAMP="$(date +%Y%m%d-%H%M%S)"
DEST="$BASE/$STAMP"
LOG="/var/log/nordtech/backup.log"
mkdir -p "$DEST" "$BASE"
echo "[$(date '+%F %T')] BACKUP START $STAMP" >> "$LOG"
if sshpass -p 'Backup123!' rsync -a -e "ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null" "$SOURCE" "$DEST/" >> "$LOG" 2>&1; then
  rm -rf "$BASE/latest"
  mkdir -p "$BASE/latest"
  cp -a "$DEST/." "$BASE/latest/"
  echo "[$(date '+%F %T')] BACKUP OK $DEST" >> "$LOG"
  # Behåll de senaste 14 daterade kopiorna.
  ls -1dt "$BASE"/20* 2>/dev/null | tail -n +15 | xargs -r rm -rf
else
  echo "[$(date '+%F %T')] BACKUP FAILED" >> "$LOG"
  exit 1
fi
