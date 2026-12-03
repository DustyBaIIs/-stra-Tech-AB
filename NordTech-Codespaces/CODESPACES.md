# Publicera och starta projektet i GitHub Codespaces

1. Skapa ett nytt tomt GitHub-repository.
2. Ladda upp hela innehållet i den här projektmappen, inklusive `compose.yaml`.
3. Öppna repot och välj **Code → Codespaces → Create codespace on main**.
4. När terminalen öppnas, kör:

```bash
docker compose build
docker compose up -d
docker compose ps
```

5. Kör testerna:

```bash
bash scripts/test-all.sh
```

Om Codespaces visar att Docker inte är tillgängligt, kontrollera att Codespace har startat färdigt och kör `docker version`. Om Docker-kommandot saknas eller daemon inte är tillgänglig behöver Codespaces-miljön startas om eller använda en miljö där Docker-in-Docker stöds.
