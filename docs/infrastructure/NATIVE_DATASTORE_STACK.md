# Nativní datová vrstva — provozní runbook (NATIVE_DATASTORE_STACK)

**Host**: `jetson-tx2` · Ubuntu 18.04 bionic (EOL) · aarch64 · glibc 2.27 · gcc 7.5
**Projekt**: `/home/korczis/dev/prismatic-platform`
**Poslední ověření stavu**: 2026-05-30 (čtením `systemctl status` + `--version`)
**Architektura**: tři nativní `systemd` datastores, **bez Dockeru**

> 🇨🇿 Tento dokument je **provozní runbook** datové vrstvy platformy Prismatic na stroji `jetson-tx2`.
> Popisuje, jak služby spravovat, kde leží konfigurace, jak je re-instalovat/upgradovat a jak řešit
> typické problémy specifické pro tento (EOL) hostitel. Doprovodný session-context záznam:
> [`.claude/session-context/2026-05-30-native-systemd-datastores.md`](../../.claude/session-context/2026-05-30-native-systemd-datastores.md).

---

## 1. Přehled služeb

| Služba | systemd unit | Verze | Port | Config | Data dir | Binárky |
|--------|--------------|-------|------|--------|----------|---------|
| PostgreSQL | `postgresql.service` | 16.14 | `5432` | `PGDATA=/var/lib/pgsql/16/data` (přes `Environment=`) | `/var/lib/pgsql/16/data` | `/usr/local/pgsql/bin` |
| Meilisearch | `meilisearch.service` | 1.27.0 | `127.0.0.1:7700` | `/etc/meilisearch.conf` | `/var/lib/meilisearch` | `/usr/local/bin/meilisearch` |
| Redis | `redis.service` | 8.8.0 | `127.0.0.1:6379` | `/etc/redis/redis.conf` | `/var/lib/redis` | `/usr/local/bin/redis-server`, `redis-cli` |

**Unit soubory**: všechny tři v `/etc/systemd/system/` · všechny `enabled` (start při bootu) · `Type=simple` · `Restart=on-failure`.

**Připojovací řetězce** (v `.envrc.local`, gitignored):

```
DATABASE_URL=ecto://postgres:postgres@localhost/prismatic_dev
MEILISEARCH_URL=http://localhost:7700
MEILISEARCH_MASTER_KEY=***REMOVED***
```

**Síťová expozice**: Meilisearch i Redis poslouchají pouze na `127.0.0.1` (loopback) — žádný externí přístup. PostgreSQL na `5432` dle `listen_addresses` / `pg_hba.conf`.

### PostgreSQL — role, DB, extensions

| Atribut | Hodnota |
|---------|---------|
| Role / heslo | `postgres` / `postgres` |
| Databáze | `prismatic_dev` |
| Server string | `PostgreSQL 16.14 on aarch64-unknown-linux-gnu, compiled by gcc 7.5.0` |
| Aktivní extensions | `plpgsql` (1.0) |
| TimescaleDB | **ve výstavbě** — extension dobudovává paralelní agent ze zdrojů kompatibilních s glibc 2.27; je součástí této PG instance, aktivuje se přes `shared_preload_libraries` + `CREATE EXTENSION timescaledb` |

---

## 2. Správa přes systemctl

> 🇨🇿 Mutace (`start`/`stop`/`restart`/`reload`) vyžadují `sudo`. Čtení stavu a logů `sudo` nepotřebuje.

### Status a logy (read-only)

```bash
# Stav jedné služby
systemctl status postgresql.service
systemctl status meilisearch.service
systemctl status redis.service

# Stav všech tří najednou
systemctl status postgresql meilisearch redis --no-pager

# Je služba enabled / running?
systemctl is-enabled postgresql.service
systemctl is-active  redis.service

# Logy (journald)
journalctl -u postgresql.service -n 100 --no-pager      # posledních 100 řádků
journalctl -u meilisearch.service -f                    # live tail
journalctl -u redis.service --since "today"             # od dnešní půlnoci
journalctl -u postgresql.service -p err --no-pager      # jen errory
```

### Start / Stop / Restart / Reload (mutace — `sudo`)

```bash
sudo systemctl start   postgresql.service
sudo systemctl stop    postgresql.service
sudo systemctl restart redis.service

# Reload bez výpadku (kde unit podporuje ExecReload)
sudo systemctl reload  postgresql.service     # → kill -HUP $MAINPID (re-read postgresql.conf)

# Enable / disable autostartu při bootu
sudo systemctl enable  meilisearch.service
sudo systemctl disable meilisearch.service

# Po editaci unit souboru VŽDY:
sudo systemctl daemon-reload
```

**Pořadí startu (závislosti)**: služby jsou na sobě nezávislé (`After=network-online.target`). Pro platformu je doporučené pořadí: `postgresql` → `redis` → `meilisearch` → (fáze 2) `prismatic`.

---

## 3. Umístění konfigurací a unitů

| Co | Cesta | Poznámka |
|----|-------|----------|
| PostgreSQL unit | `/etc/systemd/system/postgresql.service` | `PGDATA` přes `Environment=`, žádný EnvironmentFile |
| PostgreSQL config | `/var/lib/pgsql/16/data/postgresql.conf` | uvnitř PGDATA |
| PostgreSQL HBA | `/var/lib/pgsql/16/data/pg_hba.conf` | autentizace klientů |
| Meilisearch unit | `/etc/systemd/system/meilisearch.service` | `EnvironmentFile=/etc/meilisearch.conf` |
| Meilisearch config | `/etc/meilisearch.conf` | env-style (`MEILI_*`) |
| Redis unit | `/etc/systemd/system/redis.service` | předává config jako argument |
| Redis config | `/etc/redis/redis.conf` | klíčové: `bind 127.0.0.1 -::1`, `appendonly yes`, `supervised no` |
| Platform env | `.envrc.local` (root projektu) | gitignored, drží `DATABASE_URL` / `MEILISEARCH_*` |

### Editace configu — bezpečný postup

```bash
sudo $EDITOR /etc/redis/redis.conf          # uprav
sudo systemctl restart redis.service        # aplikuj
journalctl -u redis.service -n 30 --no-pager  # ověř, že naběhlo
```

> ⚠️ Pozn. k `meilisearch.conf`: v okamžiku ověření byl soubor prázdný — Meilisearch jede s defaulty unitu/binárky (`MEILI_ENV=production`, port `7700`, master key `***REMOVED***`).
> Pokud měníš port/env/master key, deklaruj je zde jako `MEILI_HTTP_ADDR=127.0.0.1:7700`, `MEILI_ENV=production`, `MEILI_MASTER_KEY=...` a service restartuj.

---

## 4. Re-instalace / upgrade

> 🇨🇿 **Zlaté pravidlo na tomto stroji**: každý upgrade je **source-build do `/usr/local`**, ne `apt`. PGDG bionic je 404, novější binárky padají na glibc 2.27. Vždy nejdřív zazálohuj data, pak buduj.

### PostgreSQL 16.x (source-build)

```bash
# 1) BACKUP (vždy první)
PGPASSWORD=postgres /usr/local/pgsql/bin/pg_dumpall -h localhost -U postgres > ~/pg_backup_$(date +%F).sql

# 2) Build ze zdroje (minor upgrade v rámci 16.x je in-place kompatibilní s PGDATA)
#    Stáhni postgresql-16.x.tar.gz, rozbal, pak:
./configure --prefix=/usr/local/pgsql        # gcc 7.5, glibc 2.27
make -j$(nproc) && sudo make install

# 3) Restart unitu
sudo systemctl restart postgresql.service
PGPASSWORD=postgres /usr/local/pgsql/bin/psql -h localhost -U postgres -d prismatic_dev -c "SELECT version();"
```

> ⚠️ **Major upgrade** (16 → 17) NENÍ in-place — vyžaduje `pg_upgrade` nebo dump/restore přes nové PGDATA. Na tomto stroji se drž 16.x, dokud není silný důvod.

### Meilisearch (statická binárka)

```bash
# Strop: 1.27.0 (poslední s GLIBC <= 2.27). NEUPGRADOVAT na 1.28+ na tomto hostiteli!
sudo systemctl stop meilisearch.service
sudo cp meilisearch-aarch64 /usr/local/bin/meilisearch   # nová binárka 1.27.x kompatibilní s glibc 2.27
sudo chmod +x /usr/local/bin/meilisearch
sudo systemctl start meilisearch.service
/usr/local/bin/meilisearch --version
```

### Redis (source-build)

```bash
# redis-stable ze zdroje
sudo systemctl stop redis.service
# v adresáři redis-stable:
make -j$(nproc)
sudo make install PREFIX=/usr/local      # → /usr/local/bin/redis-server, redis-cli
sudo systemctl start redis.service
/usr/local/bin/redis-server --version
```

### TimescaleDB (extension k PostgreSQL)

```bash
# Build ze zdroje kompatibilního s PG 16.14 + glibc 2.27 (probíhá paralelně).
# Po make install:
sudo $EDITOR /var/lib/pgsql/16/data/postgresql.conf
#   shared_preload_libraries = 'timescaledb'
sudo systemctl restart postgresql.service
PGPASSWORD=postgres /usr/local/pgsql/bin/psql -h localhost -U postgres -d prismatic_dev \
  -c "CREATE EXTENSION IF NOT EXISTS timescaledb;"
PGPASSWORD=postgres /usr/local/pgsql/bin/psql -h localhost -U postgres -d prismatic_dev \
  -c "SELECT extname, extversion FROM pg_extension ORDER BY 1;"
```

---

## 5. Troubleshooting

### 5.1 glibc 2.27 limity (nejčastější příčina selhání)

**Příznak**: `version 'GLIBC_2.28' not found (required by ...)` při spuštění binárky.

**Příčina**: bionic má zamrzlý glibc 2.27. Cokoliv linkované proti ≥ 2.28 nepoběží.

**Řešení**:
- Meilisearch: drž verzi **≤ 1.27.0**. Novější (1.28+) NIKDY na tomto hostiteli.
- CMake/toolchain: použij verzi ≤ ta, co cílí glibc ≤ 2.27, nebo build ze zdroje.
- Cokoliv nového: **build ze zdroje** lokálním gcc 7.5, ne stahuj hotové binárky.

**Diagnostika kompatibility binárky**:
```bash
ldd --version | head -1                         # → 2.27
objdump -T /usr/local/bin/meilisearch | grep -o 'GLIBC_[0-9.]*' | sort -u | tail -3
strings /usr/local/bin/some-binary | grep -o 'GLIBC_[0-9.]*' | sort -V | tail -1
```

### 5.2 EOL repozitáře (apt selhává)

**Příznak**: `apt-get` → 404 na PGDG / archivované mirrory.

**Příčina**: bionic je EOL, PGDG bionic odstraněn.

**Řešení**: nepoužívej apt pro datastores. **Source-build do `/usr/local`** je kanonická cesta (viz sekce 4).

### 5.3 Proč `Type=simple` a ne `Type=notify`

> 🇨🇿 Všechny tři unity používají `Type=simple` záměrně.

`Type=notify` vyžaduje, aby proces aktivně poslal `sd_notify(READY=1)` přes socket `$NOTIFY_SOCKET`. To znamená:
- buď **systemd-aware build** služby (linkovaný proti `libsystemd`), nebo
- spuštění přes wrapper, který notifikaci pošle.

Na tomto stroji jsou Redis a Meilisearch source-buildy/statické binárky **bez systemd notify integrace**, a PostgreSQL unit běží přímým `ExecStart=postgres -D ...` (ne přes `pg_ctl`). Kdyby byl `Type=notify`, systemd by čekal na notifikaci, která nikdy nepřijde → start by **timeoutoval a unit by spadl**, i když proces běží správně. Proto `Type=simple` — systemd považuje službu za běžící od okamžiku `fork()/exec()`.

**Cena**: systemd nemá přesný signál „služba je ready to serve" (jen „proces běží"). Proto je v doporučeném pořadí startu rozumné dát mezi datastores a fázi-2 `prismatic.service` health-check / `After=` + krátký readiness probe.

### 5.4 Služba nenaběhne — diagnostický postup

```bash
systemctl status <svc>.service --no-pager        # Active stav + poslední řádky
journalctl -u <svc>.service -n 50 --no-pager     # detail chyby
# Permission denied na datadir?
ls -ld /var/lib/pgsql/16/data /var/lib/meilisearch /var/lib/redis   # vlastník == User unitu?
# Hardening blokuje zápis? (ProtectSystem=strict)
systemctl cat <svc>.service | grep ReadWritePaths   # cesta pro zápis musí být uvedena
sudo systemctl daemon-reload                        # po každé editaci unitu
```

**Časté příčiny**:
- **Permission denied** na datadir → vlastník adresáře neodpovídá `User=` v unitu.
- **Zápis selhává i s právy** → `ProtectSystem=strict` + chybějící cesta v `ReadWritePaths`.
- **Port obsazen** → `ss -ltnp | grep -E ':(5432|6379|7700)'`.

### 5.5 Rychlé connectivity checks

```bash
# PostgreSQL
PGPASSWORD=postgres /usr/local/pgsql/bin/psql -h localhost -U postgres -d prismatic_dev -c "SELECT 1;"
# Redis
/usr/local/bin/redis-cli -p 6379 ping            # → PONG
# Meilisearch
curl -s -H "Authorization: Bearer ***REMOVED***" http://127.0.0.1:7700/health   # → {"status":"available"}
```

---

## 6. Co dál: Elixir release (fáze 2)

> 🇨🇿 Datová vrstva (tato fáze) je hotová a stabilní. **Fáze 2** zabalí samotnou Elixir/Phoenix platformu jako nativní `systemd` release unit, který se na tuto datovou vrstvu napojí přes `.envrc.local`.

**Co je připraveno (staged, ne aktivováno)** v `rel/systemd/`:

| Artefakt | Účel |
|----------|------|
| `rel/systemd/prismatic.service` | hlavní release unit Elixir platformy |
| `rel/systemd/prismatic.socket` | socket activation |
| `rel/systemd/prismatic.env.template` | šablona env (mapuje na `.envrc.local`) |
| `rel/systemd/prismatic-health-check.service` + `.timer` | periodický health-check |
| `rel/systemd/prismatic-start-stop.sh` | orchestrace start/stop |

**Plán fáze 2**:
1. `mix release` → samostatný release artefakt (BEAM + aplikace).
2. Nasadit `prismatic.service` s `After=postgresql.service redis.service meilisearch.service` a readiness probe (kompenzace za `Type=simple` datastores — viz 5.3).
3. Předat connection stringy z `.envrc.local` (`DATABASE_URL`, `MEILISEARCH_URL`, `MEILISEARCH_MASTER_KEY`).
4. **Dotáhnout hardening `postgresql.service`** — přidat `ProtectSystem=strict` + `ReadWritePaths` pro PGDATA/socket/WAL (Meili a Redis hardening už mají).
5. Aktivovat TimescaleDB v `prismatic_dev`, jakmile paralelní build extension dokončí.
6. Zapojit `prismatic-health-check.timer` do monitoringu.

**Referenční dokumentace fáze 2**: `rel/systemd/README.md`, `rel/systemd/SYSTEMD_DEPLOYMENT.md`, `rel/systemd/SECURITY_HARDENING.md`.

---

*Runbook ověřen čtením živého stavu 2026-05-30 (`systemctl status`, `--version`, configy). Žádné služby ani konfigurace nebyly při jeho vzniku měněny.*
