# DEV Nomad service — worker runtime pod Nomadem (G4 + G5)

## České shrnutí

Trvalá user systemd služba `nomad-dev.service` (single-node Nomad, loopback :4646, DC `dev`) napojená na trvalý dev Vault (:8210) přes **workload identity**. Spouští **reálný `prismatic_worker` prod release** (G2 tarball) jako bounded boot-smoke — release bootuje přes `runtime.exs`, čte 4 fail-closed secrets z Vaultu, vypíše `BOOT_OK` a skončí. Stav 2026-07-07: **boot-smoke PASS, rollback PASS** (existující služby nedotčeny). Obsahuje konečný `vault_retry` (F-I2) a `kill_signal=SIGTERM` pattern.

## Architektura (celý řetěz ověřen reálnými artefakty)

```text
nomad-dev.service (user systemd, :4646, DC dev)
   └─ batch job prismatic-worker-bootsmoke
        ├─ vault { role="nomad-workloads-worker-dev" }   # workload identity JWT
        │     → dev Vault :8210 auth/jwt-nomad → policy prismatic-worker-dev
        ├─ template env=true  ← kv/prismatic/dev/shared/{phoenix,runtime}
        │     (MCP_TOKEN, JWT_SECRET, SECRET_KEY_BASE, LIVE_VIEW_SIGNING_SALT, DATABASE_URL…)
        └─ raw_exec: bin/prismatic_worker eval  → BOOT_OK crawler=0.1.0 web_absent=true
```

## Bezpečnost / omezení

- **Bounded, ne reálný workload**: `eval` bootuje release a skončí; nestartuje dlouhoběžící worker ani nepřipojuje reálnou DB. Skutečný workload (type=service, reálná DB) je gate G1+G6+G7 — NEspuštěno.
- DEV ONLY: ACL+TLS off, raw_exec (loopback, single operator). Produkce = ACL bootstrap + TLS + exec/docker driver.
- Žádná reálná hodnota (secrets `dev_fake_*`); leak scan alloc logů čistý.
- Neběží proti prod DB; `DATABASE_URL` je dev fake (eval nepřipojuje).

## Skripty

`10-install.sh` (user systemd) · `20-vault-setup.sh` (jwt-nomad mount na dev Vaultu + role→policy) · `30-run-bootsmoke.sh` (reálný release boot-smoke + leak scan) · `40-rollback.sh` (**G5**) · `99-uninstall.sh`.

## Quick start

```bash
# vyžaduje běžící vault-dev.service (../../vault/dev-server/) + G2 worker tarball
scripts/10-install.sh
scripts/20-vault-setup.sh
scripts/30-run-bootsmoke.sh     # PASS: BOOT_OK crawler=... web_absent=true
scripts/40-rollback.sh          # G5: workload pryč, existující služby active
```

## G5 rollback — model a důkaz

Tři úrovně, path/název-guardované (nikdy wildcard purge):
- `40-rollback.sh --job` (default): `nomad job stop -purge prismatic-worker-bootsmoke` — jen workload.
- `40-rollback.sh --service`: navíc stop `nomad-dev.service`.
- `99-uninstall.sh`: plný teardown Nomad služby (Vault a `prismatic-platform.service` nedotčeny).

**Ověřeno 2026-07-07**: po rollbacku `prismatic-platform.service` (:4100) i `vault-dev.service` zůstaly `active` (`active -> active`), 0 worker jobů. Blast radius = jen workload. Skript sám verifikuje před/po stav sousedních služeb a padá, pokud se změnil.

## Nálezy

- **F-G4.1**: worker policy `prismatic-worker-prod`/`-dev` původně nečetla `shared/phoenix` — reálný release ale 4 fail-closed secrets odtud potřebuje (Prompt 7 F-G2.2). Policy opravena (`../../vault/policies/prismatic-worker-prod.hcl` + dev bootstrap seed). Bez reálného boot-smoke by tahle díra zůstala skrytá.
- Konečný `vault_retry` (F-I2 z Promptu 5) je v `config/nomad-dev.hcl` — denied read padne rychle, ne „pending forever".

## Next

G4+G5 hotovo. Zbývá G6 (druhý uzel / izolační důvod) a G7 (Postgres backup drill) před reálným workloadem (G1, type=service proti dev DB).
