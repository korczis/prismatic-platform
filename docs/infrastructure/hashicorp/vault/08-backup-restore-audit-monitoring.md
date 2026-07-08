# Backup, Restore, Audit, Monitoring — Vault

## České shrnutí

Backup = šifrované raft snapshoty se **skutečně provedeným restore drillem** (backup bez drillu je placebo s příponou `.snap`). Audit = file device od prvního dne, s rotací a retencí. Monitoring napojený na existující Prometheus infrastrukturu repa (`docker-compose.observability.yml`, exporter vzory v `apps/prismatic_telemetry/`).

## Scope / Non-goals

Scope: Vault server data, audit logy, metriky, alerty. Non-goal: backup aplikačních dat (Postgres dump = samostatná, Vaultu předřazená povinnost — roadmap Phase 0).

## Evidence

- Prometheus vzor v repu: `prometheus.yml` (root), `docker-compose.observability.yml`, reporter `apps/prismatic_telemetry/lib/prismatic_telemetry/prometheus_reporter.ex` (:9568).
- Alert engine v repu: `apps/prismatic_telemetry/lib/prismatic_telemetry/alert_manager.ex`, `alert_channels` config `config/dev.exs:620`.
- Jediný disk `sda` (lsblk) → off-host kopie povinná.

## Detailed plan

### Backup

| Otázka | Odpověď |
|---|---|
| Co | `vault operator raft snapshot save` (obsahuje vše: KV, policies, auth config); + git repo policies (už verzované); + offline: unseal keys, root-generation materiál |
| Jak často | snapshot: denně (systemd timer `vault-snapshot.timer`) + ručně před každou změnou policies/auth |
| Kde | lokálně `/var/backups/vault/` (retence 7) + **off-host** kopie (jiné fyzické zařízení / šifrovaný cloud objekt) retence 30; NIKDY jen na sda |
| Encryption | `age` (nebo GPG) — recipient klíč uložen ODDĚLENĚ od snapshotů (threat T9); snapshot bez šifrování nesmí opustit host |
| Access | číst smí jen operátor; backup job má policy `prismatic-backup` (snapshot read only, žádné kv/*) |
| Restore testing | povinný drill: restore do čisté lab instance, unseal, `vault kv get` kontrolní hodnoty — PŘED Batch 5 a pak kvartálně |

### Restore drill (protokol)

1. Čistý adresář, `vault server -config=<lab-config s prázdným raft path>`; `vault operator init` dočasné instance NENÍ potřeba — `raft snapshot restore -force` do neinicializované single-node instance vyžaduje původní unseal keys → **drill zároveň testuje dostupnost keys** (threat T8).
2. `age -d snapshot.snap.age | vault operator raft snapshot restore -force -`
3. Unseal původními keys; `vault kv get kv/prismatic/prod/shared/phoenix` (kontrola metadat, ne výpis hodnot do terminálové historie — `-format=json | jq 'del(.data.data)'`).
4. Zapsat výsledek + trvání do drill logu (`docs/infrastructure/hashicorp/vault/drills.md`, vzniká při prvním drillu).
5. Zničit lab instanci.

### Audit logs

- `vault audit enable file file_path=/var/log/vault/audit.log` — krok 6 bootstrapu, před prvním secretem.
- Rotace: logrotate denně, komprese, **retention 90 dní** (OSINT platforma s CER/NIS2 ambicemi — delší retenci rozhodnout při compliance požadavku).
- Citlivost: hodnoty jsou HMAC-ované, ale paths a accessor metadata vypovídají o struktuře — soubor `0600 vault:vault`, čtení jen operátor.
- Pozor: pokud audit device selže (disk plný), **Vault blokuje operace** (fail-closed by design) → disk alert je P0 (viz níže).

### Monitoring (metriky → alerty)

Zdroj: telemetry stanza (`config/vault.example.hcl`) → Prometheus scrape `/v1/sys/metrics?format=prometheus`.

| Metrika / check | Signál | Priorita |
|---|---|---|
| `vault.core.unsealed` == 0 (sealed) | rotace/agent auth mrtvé; po rebootu očekávané → alert s kontextem | **P0** |
| audit log write failure (`vault.audit.log_request_failure`) | Vault přestane obsluhovat requesty | **P0** |
| disk usage `/var/lib/vault`, `/var/log/vault` > 85 % | blíží se audit fail-closed | **P0** |
| leadership loss / `vault.core.leadership_lost` (single node: restart flapping) | crashloop | P1 |
| auth failures rate (`vault.audit` deny spikes) | pokus o zneužití / rozbitá policy | P1 |
| token creation rate anomálie | únik / smyčka | P1 |
| secret read errors (5xx z agenta) | template render selhává → stale env | P1 |
| request latency p99 > 500 ms | disk/mem tlak na i7-2600 | P2 |
| storage growth trend | KV verze bobtnají (max_versions nastavit=10) | P2 |
| certificate expiry (listener TLS) < 30 d | výpadek agent auth | P1 |
| snapshot timer poslední úspěch > 26 h | backup díra | P1 |
| raft peers != 1 (po multi-node: != N) | topologie drift | P2 (future) |

Napojení: scrape config přidat do root `prometheus.yml` (job `vault`); alerty do `docker/prometheus/alerts` (existující mount) — implementace v roadmap Phase 7, seal-status check lze do té doby přidat do `scripts/monitor-production-health.sh` vzoru.

## Decisions

1. `max_versions=10` na KV mounts (bounded growth). 2. Drill je blocking precondition Batch 5. 3. Audit retention 90 d do doby compliance rozhodnutí.

## Unknowns

Cíl off-host kopie (druhé zařízení? šifrovaný B2/S3? — rozhodnout v Batch 0; MinIO na témže hostu se NEPOČÍTÁ jako off-host).

## Validation

Drill log existuje a je mladší než kvartál; `systemctl list-timers vault-snapshot` aktivní; testovací restore < 30 min.

## Rollback

Dokument; provozní části vznikají v Phase 2/Batch 5.

## Next actions

Rozhodnout off-host cíl; založit drill log při prvním drillu.
