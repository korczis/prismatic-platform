# Implementation Roadmap — HashiCorp (varianta A → B)

**Datum**: 2026-07-07 | **Vstupy**: `01-tool-fit-matrix.md`, `02-target-architecture.md` | **Pravidlo**: žádná fáze nezačíná, dokud předchozí nesplní success criteria. Fáze 0–2 = varianta A; fáze 3+ mají tvrdé gate podmínky.

## 🇨🇿 Shrnutí

Pořadí: nejdřív inventura + zálohy (bez toho je Vault jen nový způsob, jak přijít o všechny klíče najednou), pak Vault dev-mode validace modelu, pak produkční Vault bootstrap a migrace secrets. Nomad až po fyzické existenci druhého uzlu. Consul a Boundary mají jen decision gate, ne implementační fázi.

---

### Phase 0 — Inventory + backups + naming

- **Goal**: úplná inventura secrets a uzlů; funkční, otestovaný backup Postgres + Vault-budoucích dat; jmenná konvence uzlů.
- **Preconditions**: žádné.
- **Commands (validate readiness)**:
  ```bash
  grep -rEoh 'System\.(get_env|fetch_env!?)\("([A-Z0-9_]+)"' config/ | sort -u   # inventura env vars
  systemctl --user cat prismatic-platform.service | grep -E 'Environment'
  ls ~/.config/prismatic/ ; test -f .envrc.local && echo "EXISTS: .envrc.local"
  pg_dump --version && sudo -u postgres pg_dumpall --globals-only | head -5      # backup schopnost
  flyctl apps list 2>/dev/null || echo "UNKNOWN: fly auth"                        # zavřít unknown #2
  ```
- **Files likely touched**: `docs/infrastructure/hashicorp/inventory.example.yml` → `inventory.yml` (reálné hodnoty); nový backup skript/timer (mimo scope tohoto auditu — samostatná změna).
- **Success criteria**: (1) seznam všech secret env vars s dnešním zdrojem hodnoty; (2) proběhlý a **obnovou ověřený** `pg_dump` mimo host; (3) unknown #2 a #4 zavřené.
- **Rollback criteria**: N/A (read-only + backup navíc).
- **Do not proceed if**: backup neexistuje nebo nebyl testován obnovou. Vault bez backupu = centralizovaná ztráta.

### Phase 1 — Vault dev/test mode (pouze validace modelu)

- **Goal**: ověřit path layout (`kv/prismatic/{core,llm,search,osint}/…` dle `scripts/vault/migrate-secrets.exs` mapování), policy model a `vault agent` template rendering — na dev instanci s testovacími hodnotami, ne reálnými klíči.
- **Preconditions**: Phase 0 hotová.
- **Commands**:
  ```bash
  vault server -dev -dev-listen-address=127.0.0.1:8200    # jen interaktivně, nikdy jako služba
  VAULT_ADDR=http://127.0.0.1:8200 vault kv put kv/prismatic/search meilisearch_api_key=TESTVALUE
  vault agent -config=vault-agent-test.hcl                # render test env file
  ```
- **Files likely touched**: jen scratch/test soubory mimo repo (`/tmp/...`); případně `docs/infrastructure/hashicorp/` poznámky.
- **Success criteria**: agent vyrenderuje env file, `systemd-run --user` testovací proces ho načte; path/policy model schválen.
- **Rollback criteria**: kill dev procesu — dev mode nic neperzistuje (to je jeho jediná ctnost).
- **Do not proceed if**: reálné secrets by měly téct do dev-mode instance (in-memory, root token, no TLS) — zakázáno.

### Phase 2 — Vault production bootstrap

- **Goal**: trvalý `vault server` (systemd, integrated raft, file audit device, TLS), init s uloženými unseal keys mimo host, KV v2, policy `prismatic-app`, `vault agent` renderující `EnvironmentFile` pro `prismatic-platform.service`; migrace první vlny secrets (viz `02-target-architecture.md`).
- **Preconditions**: Phase 1 schválena; backup drill z Phase 0.
- **Commands**:
  ```bash
  vault operator init -key-shares=5 -key-threshold=3      # keys offline, NE na sda
  vault operator raft snapshot save /backup/path/vault-$(date +%F).snap
  vault kv get kv/prismatic/search
  systemctl --user restart prismatic-platform && curl -fsS localhost:4100/api/v1/health
  ```
- **Files likely touched**: nový `~/.config/systemd/user/` drop-in nebo úprava `prismatic-platform.service` (`EnvironmentFile=`), vault server+agent config (nový adresář, např. `/etc/vault.d/` nebo user-level ekvivalent), snapshot timer.
- **Success criteria**: aplikace běží bez plaintext `Environment=MEILISEARCH_API_KEY` v unitu; `vault audit list` aktivní; snapshot + restore drill proveden.
- **Rollback criteria**: health check `GET /api/v1/health` po restartu selhává → vrátit unit z gitu/zálohy, restart; incident zapsat.
- **Do not proceed if**: unseal keys nemají offline kopii; snapshot restore nebyl vyzkoušen.

### Phase 3 — Nomad single-server lab 🚧 GATE: existuje důvod (druhý uzel objednán/na stole, nebo konkrétní potřeba izolace crawler jobu)

- **Goal**: `nomad agent` server+client na node-01 (základ `nomad-config/nomad-dev.hcl`, ale s persistentním data_dir a bind na 127.0.0.1/Tailscale), ACL bootstrap.
- **Preconditions**: Phase 2 stabilní ≥ ~1 měsíc; gate splněn.
- **Commands**: `nomad agent -config=...`, `nomad node status`, `nomad acl bootstrap`.
- **Files**: `nomad-config/` úpravy (dev→lab), nic v `apps/`.
- **Success criteria**: `nomad job run` triviálního batch jobu (`raw_exec`/`exec` echo) doběhne.
- **Do not proceed if**: Nomad API dosažitelné z LAN bez ACL.

### Phase 4 — Nomad client onboarding (edge-01/jetson-01)

- **Goal**: druhý uzel jako Nomad client přes Tailscale; `inventory.yml` aktualizován z UNKNOWN na fakta.
- **Preconditions**: uzel fyzicky existuje; Tailscale na něm běží; Phase 3 hotová.
- **Success criteria**: `nomad node status` ukazuje 2 ready nodes; constraint na `${attr.cpu.arch}` funguje.
- **Do not proceed if**: uzel nemá vlastní řádek v inventory s failure domain a trust level.

### Phase 5 — Prismatic non-critical worker job

- **Goal**: jeden crawler/OSINT batch job (worker-only BEAM release nebo skript) běží pod Nomadem, čte health z `GET /api/v1/health` vzoru.
- **Preconditions**: Phase 4. | **Success criteria**: job doběhne opakovaně, výsledky se zapisují do Postgres na node-01 přes Tailscale. | **Do not proceed if**: job potřebuje secrets — ty až Phase 6.
- **Files**: nový jobspec v `nomad-jobs/` (vzor `prismatic.nomad.hcl`), worker release definice v root `mix.exs` `releases()`.

### Phase 6 — Secrets injection from Vault (Nomad workload identity)

- **Goal**: crawler joby dostávají OSINT/API klíče přes Nomad→Vault integraci (template stanza), ne přes env v jobspecu.
- **Success criteria**: žádný secret v gitovaném jobspecu (`git grep -iE 'api_key\s*=' nomad-jobs/` čisté); revokace tokenu zastaví přístup.
- **Do not proceed if**: Vault a Nomad komunikují přes nešifrovaný non-Tailscale kanál.

### Phase 7 — Observability + health checks

- **Goal**: aktivovat existující, dnes ležící artefakty: `docker-compose.observability.yml` (Prometheus :9090 scrape `/metrics` :4000 + :9568, Grafana :3001 s `observability/*.json` dashboardy) + Nomad/Vault telemetry stanzas.
- **Success criteria**: Vault seal status a Nomad job failures viditelné v Grafaně; alert při sealed Vault.
- **Files**: `prometheus.yml` scrape configs, `docker-compose.observability.yml`.

### Phase 8 — Consul decision gate (NE implementace)

- **Otázka k zodpovězení**: ≥3 uzly? Selhává Nomad native SD / Tailscale MagicDNS na konkrétním use-case? Pokud 2× ne → gate zavřen, revize za 6 měsíců. Výstup: ADR (`docs/adr/`), ne instalace.

### Phase 9 — Boundary decision gate (NE implementace)

- **Otázka**: přistupuje >1 člověk s požadavkem session auditu (CER/NIS2 zákazník)? Pokud ne → gate zavřen. Tailscale ACL + stunnel zůstávají. Výstup: ADR.

### Phase 10 — Infrastructure as code normalization

- **Goal**: (a) rozhodnout osud `terraform/enterprise-infrastructure.tf` — pokud Fly žije: přepis na OpenTofu, import stavu, state backup; pokud ne: smazat (NWB — mrtvý kód se nearchivuje v pracovním stromě); (b) `inventory.yml` jako zdroj pravdy pro uzly; (c) gitovat vault/nomad configy (bez secrets) do `infrastructure/`.
- **Success criteria**: `tofu plan` bez drift (pokud Fly) nebo nulový mrtvý TF kód v repu; každý uzel v inventory má backup roli.

## Unknowns

Fáze 0 je navržena tak, aby zavřela unknowns #1, #2, #4 z `00-discovery-audit.md`. Unknown #3 (uzly) řídí gate fází 3–4.

## Decisions

Pořadí je záměrně secrets-first. Orchestrace (Nomad) je odložena za tvrdý gate, protože jediný evidencí doložený deficit dnešního systemd provozu je secrets hygiene, ne scheduling.

## Next actions

→ `04-first-wedge-plan.md` — Phase 0 + Phase 1 jako jeden wedge.
