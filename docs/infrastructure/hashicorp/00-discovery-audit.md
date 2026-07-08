# HashiCorp Discovery Audit — Prismatic Platform

**Datum**: 2026-07-07 | **Režim**: read-only audit (žádné změny infrastruktury, žádné instalace) | **Repo**: `/home/korczis/dev/prismatic-platform` (branch `feature/infra-prereqs-cli-orchestration-archer-supreme`)

## 🇨🇿 Shrnutí

Platforma je Elixir umbrella s 95 aplikacemi, jedním fyzickým uzlem (workstation, x86_64, 16 GB RAM) a stavovými službami běžícími nativně pod systemd (PostgreSQL 17, Redis, Meilisearch, MinIO). Repo už obsahuje **aspirativní HashiCorp scaffold** (Nomad jobspecy, Vault skripty, Terraform pro Fly.io) z jedné dávky 2026-05-30, který **není zapojen do běžícího provozu** — runtime čte ~112 secret-like env vars přes `System.get_env` a jeden secret leží plaintextem přímo v systemd unitu. Akutní problém je secrets hygiene, ne orchestrace: vše ostatní na jednom uzlu funguje.

## Evidence

### 1. Uzel a běžící služby (host, 2026-07-07)

| Fakt | Evidence |
|---|---|
| 1 uzel: i7-2600 (4C/8T), 16 GB RAM, 465 GB SSD, x86_64, Linux Mint 22.3 | `nproc`, `/proc/cpuinfo`, `free -h`, `lsblk`, `/etc/os-release` |
| Žádný HashiCorp binary (vault/nomad/consul/boundary/terraform/tofu/packer/waypoint) | `command -v` — vše `NOT INSTALLED` |
| systemd: `postgresql@17-main`, `redis-server`, `meilisearch`, `minio`, `adminer`, `stunnel@ssh-tls`, `docker` (0 kontejnerů) | `systemctl list-units --state=running` |
| User unit `prismatic-platform.service`: port 4100, `MIX_ENV=dev`, `mix phx.server` z worktree `deploy/systemd-local-worktree` | `systemctl --user cat prismatic-platform.service` |
| **Plaintext secret v unitu**: `Environment=MEILISEARCH_API_KEY=prismatic_search_key` | tamtéž |
| Env soubory mimo repo: `~/.config/prismatic/audio.env`, `perf.env` | `ls ~/.config/prismatic/` |
| Síť: LAN `192.168.100.10/24` + Tailscale `100.65.22.118` | `ip -brief addr` |
| GPU nepoužitelná pro ML (Fermi GT 640, CC 2.1) | paměť projektu; CUDA nemožná |

### 2. Aplikace (apps/, 95 umbrella apps)

- **Web služby** (`Phoenix.Endpoint`): `prismatic_web` (hlavní), `prismatic_api`, `prismatic_perimeter(_web)`, `prismatic_hawkeye_web`, `prismatic_ir_pvm_web`, `app_ide`, `sparkline` (scaffold šum).
- **Workers/crawlers** (`use Oban.Worker`): `prismatic`, `prismatic_crawler`, `prismatic_czech_courts`, `prismatic_cer`, `prismatic_claude`, `prismatic_flatzone`; crawler rodina dále `prismatic_crawler_core`, `prismatic_czech_autocrawler`, OSINT rodina `prismatic_osint_*` (7 apps).
- **Oban celý na Postgresu** — všechny instance `repo: Prismatic.Repo`; fronty `discovery: 2`, `extraction: 10`, `processing: 5` (`config/config.exs:200`), courts fronty `crawler_priority`, `crawler`, `article_processing` (`config/oban.exs:58`). Žádný externí queue systém.
- **Releases** (root `mix.exs:751+`): `prismatic` (13 apps explicitně), `perimeter`, `prismatic_api`. `rel/` obsahuje overlays (`bin/health`, `bin/migrate`…) a systemd units. Lokálně se ale release nepoužívá (běží `mix phx.server`, viz výše).
- **AI/inference**: `prismatic_ollama` (Ollama klient), `prismatic_audio` (whisper.cpp STT, Piper TTS — `apps/prismatic_audio/lib/prismatic_audio/native.ex`), Nx bez EXLA v prod (BinaryBackend, komentář v `mix.exs` releases). Kořen repa má `fly.ollama.toml`, `fly.qdrant.toml`, `litellm.yaml` — infra konfigurace napřed před kódem (žádný qdrant client dep).

### 3. Storage backendy

| Backend | Stav | Evidence |
|---|---|---|
| PostgreSQL | primární; 6 Ecto Repos, ~200+ migrací | `apps/prismatic/lib/prismatic/repo.ex`, `config/config.exs` `ecto_repos` |
| TimescaleDB | volitelný (`ENABLE_TIMESCALEDB`) | migrace `20250930215050_enable_timescaledb_*.exs` |
| Redis | cache, pub/sub, circuit-breaker state | `config/runtime.exs:34-82`, app `prismatic_storage_redis` |
| Meilisearch | fulltext, vlastní HTTP klient | `config/runtime.exs:588-593`, app `prismatic_storage_meilisearch` |
| KuzuDB | graf, NIF, gated `KUZU_ENABLED=true` | `config/config.exs:672-676` |
| DuckDB | embedded analytics | app `prismatic_storage_duckdb`, `config.exs:664` |
| ETS/Mnesia/DETS | hot cache (default adapter) / checkpointy, audit logy | `config.exs:662,678`; `apps/prismatic_ir_pvm/lib/pvm/checkpoint.ex` aj. |
| S3/object | **v kódu nepoužito** (žádný `ex_aws`/`waffle`) — přestože na hostu běží `minio.service` | mix.exs sweep; `systemctl` |
| Vector | Postgres `float[]` sloupce, žádný pgvector/qdrant | migrace `20251012164355_add_memory_manager_columns.exs:8` |

### 4. Secrets (akutní nález)

- **~112 distinct secret-like env vars** v `config/*.exs`; hlavní loader `config/runtime.exs` (`SECRET_KEY_BASE`:303, `DATABASE_URL`:103, `ANTHROPIC_API_KEY`:292/399, Meilisearch :589-595, Redis :34-82, GitLab token :622, Stripe, SMTP, OAuth, ISDS mTLS cert `ISDS_CERT_PATH`/`ISDS_CERT_PASSWORD`:949-950…).
- Rizika: `config/prod.exs:60` fallback `LIVE_VIEW_SIGNING_SALT="production_salt"`; dev fallback API klíče (`config/dev.exs:587,651`); `MAXMIND_LICENSE_KEY` interpolován do URL (`runtime.exs:459,465`).
- Žádné reálné secret soubory v gitu — jen `.env.template`/`.example` (13×), `.gitignore:100-138` má secrets blok vč. `.env.vault`.
- **SEAL pilíř** (`.aiad/policies/seal-security-enforcement.policy.md` v2.1.0): blokuje hardcoded secrets v `lib/`, ale `config/**` je exempt („secrets use env vars") — env vars jsou tedy doktrínou posvěcený mechanismus, chybí jen bezpečný zdroj.
- macOS Keychain strategie (`.aiad/strategies/keychain-secrets-strategy.json`) je **DRAFT** a na Linux hostu slepá ulička.

### 5. Existující HashiCorp artefakty v repu (vše z dávky 2026-05-30 23:17)

| Artefakt | Stav |
|---|---|
| `prismatic.nomad.hcl` (10 kB), `nomad-jobs/{meilisearch,postgresql}.nomad.hcl`, `nomad-config/{nomad-dev,host-volumes}.hcl` | reálné jobspecy s variables/service stanzas; **nikdy nespuštěné** (nomad není nainstalován) |
| `Dockerfile.vault` (`FROM hashicorp/vault:1.21`), `fly.vault.toml`, `scripts/vault/{deploy-vault.sh,migrate-secrets.exs}`, `scripts/vault-init.sh`, `vault-unseal.sh`, `docs/VAULT_DEPLOYMENT.md` | reálné skripty; `VAULT_ADDR` default `https://prismatic-vault.fly.dev` (Fly-orientace); mapování secret→path v `migrate-secrets.exs` |
| `test/prismatic/vault_client_test.exs` | **osiřelý test** — žádný `Vault*` modul v `apps/prismatic/lib` (ověřeno grep) |
| `terraform/enterprise-infrastructure.tf` (17 kB, provider `fly-apps/fly` + `github`), `infrastructure/{monitoring,auto-scaling}/*.tf` | Terraform pro Fly.io, ne pro lokální cluster; žádný state v repu |
| Consul | **žádná konfigurace** — jen 2 zmínky v próze (`docs/tools-libraries.md`, `docs/garden/platform/capability-overview.md`); 904 grep hits jsou „console/consult" a slovníky |
| Boundary | **nula HashiCorp evidence** — 1636 hits = Elixir module boundaries + próza |
| Packer / Ansible / Nix / Kamal / OpenTofu | nic reálného (slovníkové soubory `data/reference/dicts/*.txt`, próza) |
| Kubernetes | jen nezapojený template `.gitlab-ci/docker-k8s-deploy.yml`; žádné manifesty/Helm |

### 6. Deployment a doktríny

- **Fly.io je deklarovaný produkční cíl**: `fly.toml`, `.github/workflows/deploy.yml` (`FLY_API_TOKEN`), `.aiad/policies/production-validation-doctrine.policy.md` (three-phase: `just pre-deploy-validate` → `deploy-validate` → `post-deploy-validate`, auto-rollback `just production-recover`). Zda je Fly app aktuálně živá = UNKNOWN.
- **systemd je reálný lokální cíl**: `docs/infrastructure/` (11 souborů, vše systemd/release), `rel/systemd/`, běžící user unit.
- CI: `.gitlab-ci.yml` (19 kB + ~35 includes), GitHub workflows (deploy, security, monitoring), `bitbucket-pipelines.yml`.
- WOS worktree doktrína: 18 `just wt-*` receptů (`justfile:3997-4099`).

### 7. Observabilita

- Prometheus exposition: `GET /metrics` na :4000 (`apps/prismatic_web/lib/prismatic_web/router.ex:511`) + standalone reporter :9568 (`apps/prismatic_telemetry/lib/prismatic_telemetry/prometheus_reporter.ex`). `docker-compose.observability.yml` (Prometheus :9090 + Grafana :3001) — **není spuštěno** (0 kontejnerů).
- Health endpointy: `GET /api/v1/health`, `/health/platform`, `/health/deployment`, `/health/tiers` (`apps/prismatic_api/lib/prismatic_api/router.ex:98-110`); checkery DB/Redis/memory/disk (`apps/prismatic_health/lib/prismatic_health/checkers/`). Přímo použitelné pro Nomad health checks.
- Žádné OpenTelemetry SDK — pilíř „OTEL" je interní lint (`.aiad/policies/otel-observability-enforcement.policy.md`), ne OTLP.

## Unknowns

1. **Backup**: žádná evidence o zálohách Postgres/Meilisearch/DuckDB dat — kritická mezera před jakoukoli infra prací.
2. **Fly.io stav**: jsou `prismatic`/`prismatic-vault` Fly apps živé? (vyžaduje `flyctl` auth — neověřováno).
3. **Další uzly**: edge/Jetson/ARM uzly z kontextu zadání nemají žádnou evidenci v repu ani na hostu.
4. Kde jsou dnes fyzicky uloženy reálné hodnoty API klíčů (OSINT, LLM) — `.envrc.local`? shell profil? (soubor nečten záměrně).
5. Firewall/NAT/router konfigurace LAN.

## Decisions

Viz `01-tool-fit-matrix.md` (verdikt per nástroj) a `02-target-architecture.md` (varianta A doporučena). Souhrn: **Vault YES (první)**, Nomad LATER (gate: 2. uzel), Consul ONLY IF (3+ uzly), Boundary NO (Tailscale+stunnel pokrývá), Terraform/OpenTofu LATER (jen pokud Fly žije), Packer NO, Waypoint NO (archivováno HashiCorpem).

## Next actions

1. Zavřít unknowns #1 (backup) a #2 (Fly stav) — příkazy v `03-implementation-roadmap.md` Phase 0.
2. První wedge: Vault secrets inventory + dev-mode validace (`04-first-wedge-plan.md`).
3. Rozhodnout osud osiřelých artefaktů (orphaned `vault_client_test.exs`, nezapojený k8s CI template) — smazat nebo dokončit, ne nechat hnít (NMND).
