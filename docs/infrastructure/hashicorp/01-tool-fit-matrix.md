# HashiCorp Tool Fit Matrix — Prismatic Platform

**Datum**: 2026-07-07 | **Vstup**: `00-discovery-audit.md` | **Kontext**: 1 ověřený uzel, systemd-native služby, Tailscale overlay, ~112 secret env vars, Oban na Postgresu, žádný HashiCorp binary nainstalován.

## 🇨🇿 Shrnutí

Ze sedmi kandidátů má okamžitý, evidencí podložený smysl jen **Vault** (secrets jsou akutní, měřitelný problém — plaintext klíč v systemd unitu, 112 env vars bez spravovaného zdroje, existující nedokončený Vault scaffold). **Nomad** má smysl až s druhým uzlem — na jednom stroji duplikuje systemd, který už funguje a má v repu 46 kB dokumentační doktríny. **Consul, Boundary, Packer, Waypoint** nemají žádnou evidenci potřeby; Terraform/OpenTofu jen podmíněně pro Fly.io.

---

## 1. Vault — **YES** (první)

| Dimenze | Hodnocení |
|---|---|
| What it solves | Centrální, auditovaný zdroj secrets (KV v2), rotace, oddělení secrets od unit filů a shell profilů; do budoucna dynamic DB credentials a PKI. |
| What it does NOT solve | Nedoručí secrets do procesu sám od sebe (potřeba `vault agent` template → `EnvironmentFile`); neřeší backup; neřeší auth do aplikace samotné (Joken/Guardian zůstávají). |
| Fit | **YES** |
| Operational complexity | **MEDIUM** — single-node raft je jednoduchý, ale seal/unseal disciplína a init token hygiene jsou nekompromisní. |
| Blast radius if misconfigured | Sealed/nedostupný Vault = aplikace nenastartuje, POKUD je natvrdo závislá. Mitigace: doručování přes `vault agent` render do `EnvironmentFile` (soubor přežije výpadek Vaultu; app restart nepotřebuje živý Vault). Ztráta unseal keys + tokenu bez backupu = totální ztráta secrets. |
| Minimum viable shape | 1× `vault server` (systemd, integrated raft storage, `file` audit device), TLS lokálně (self-signed / Tailscale cert), KV v2 mount `kv/`, 1 policy pro Prismatic, `vault agent` renderující env soubor pro `prismatic-platform.service`. Žádné HA, žádné auto-unseal cloud KMS. |
| Required dependencies | Nic nového — systemd, disk. (Docker/Fly varianty v repu existují, ale lokální systemd je konzistentnější s `docs/infrastructure/SYSTEMD_*`.) |
| Failure modes | (a) restart hostu → sealed Vault → nutný unseal krok (manuální nebo `systemd` unseal skript s odděleně uloženými keys — vědomý kompromis na 1 uzlu); (b) ztráta raft dat bez snapshot backupu; (c) token expirace v agentu. |
| Backup & recovery | `vault operator raft snapshot save` do cron/systemd timeru + kopie mimo host; unseal keys a root token offline (ne na stejném disku!). Recovery drill = součást definition of done. |
| Security implications | Výrazné zlepšení: audit log přístupů, konec plaintextu v unit filech, revokovatelné tokeny. Nové riziko: Vault sám je crown-jewel — přístup jen z localhost/Tailscale, ne z LAN. |
| Integration s Prismatic | Bez zásahu do kódu: `vault agent` → `EnvironmentFile=` v unitu (runtime dál čte `System.get_env` — SEAL-kompatibilní). Později volitelně nativní klient (dopsat chybějící modul k osiřelému `test/prismatic/vault_client_test.exs`). Mapování secret→path už existuje v `scripts/vault/migrate-secrets.exs`. |
| Explicitly avoid | Dev mode (`-dev`) v trvalém provozu; auto-unseal přes cloud KMS (závislost na internetu pro lokální boot); ukládání unseal keys na tentýž disk; přepis `runtime.exs` na povinný Vault (fail-closed boot). |
| First useful milestone | `MEILISEARCH_API_KEY` + `SECRET_KEY_BASE` + `DATABASE_URL` čtené z Vault-rendered env file místo plaintextu v unitu. |
| Evidence | Plaintext secret v `prismatic-platform.service`; ~112 env vars (`config/runtime.exs`); existující `scripts/vault/*`, `Dockerfile.vault`, `docs/VAULT_DEPLOYMENT.md`; SEAL policy vyžaduje env-var pattern (config exempt); Keychain strategie DRAFT + macOS-only. |
| Unknowns blocking | Kde jsou dnes reálné hodnoty klíčů (unknown #4) — nutné pro inventuru; backup mechanismus hostu (unknown #1). |

## 2. Nomad — **LATER** (gate: druhý uzel NEBO potřeba izolace crawlerů)

| Dimenze | Hodnocení |
|---|---|
| What it solves | Scheduling workloadů přes více uzlů (edge crawlery s jinou IP lokalitou, ARM inference), bin-packing, restart policy, service health checks, izolace jobů (exec/docker driver). |
| What it does NOT solve | Na 1 uzlu nepřidává nic proti systemd (restart, deps, health-check units už existují — `rel/systemd/prismatic-health-check.service`); neřeší secrets (to Vault); neřeší síť mezi uzly (to Tailscale už dělá). |
| Fit | **LATER** — jobspecy v repu (`prismatic.nomad.hcl`, `nomad-jobs/*.hcl`) jsou připravené, ale hodnota vzniká až s ≥2 uzly. Oban jobs jsou dnes BEAM-interní (Postgres queue) — Nomad by je neschedule-oval lépe, jen by přesouval celé BEAM instance. |
| Operational complexity | **MEDIUM** (single server+client) → HIGH (multi-node ACL, TLS mezi agenty). |
| Blast radius | Server data dir ztráta = ztráta job state (joby samy běží dál); špatný jobspec může zabít službu, kterou spravuje — proto stavové služby (Postgres!) do Nomadu nemigrovat jako první, přestože `nomad-jobs/postgresql.nomad.hcl` existuje. |
| Minimum viable shape | 1 proces `nomad agent` v server+client režimu (`nomad-config/nomad-dev.hcl` jako základ, ale NE `-dev` flag pro persistence), 1 neškodný batch job. |
| Required dependencies | Žádné tvrdé (exec driver); docker driver volitelně (démon už běží). Vault integrace až po Vault fázi. |
| Failure modes | ACL bootstrap token ztráta; port kolize (:4646-4648); drift mezi jobspec a realitou při ručních zásazích. |
| Backup & recovery | Snapshot server data dir; jobspecy jsou v gitu (IaC už hotové). |
| Security implications | Bez ACL+TLS je Nomad API = RCE na hostu. Bind na localhost/Tailscale only. |
| Integration s Prismatic | Release `prismatic` (mix.exs:751) jako artifact + exec driver; health check `GET /api/v1/health` (router.ex:98) přímo do `service.check` stanzy. Crawler/OSINT joby: spíš celé worker BEAM instance per edge node než jednotlivé Oban joby. |
| Explicitly avoid | Migrace Postgres/Meilisearch pod Nomad na jednom uzlu (systemd units fungují, `nomad-jobs/postgresql.nomad.hcl` neaktivovat); `-dev` mode pro cokoli trvalého. |
| First useful milestone | Nomad lab: 1 batch job (např. izolovaný crawler run) na tomto hostu; produkční hodnota až onboarding edge-01. |
| Evidence | `prismatic.nomad.hcl`, `nomad-jobs/`, `nomad-config/` (2026-05-30); systemd doktrína `docs/infrastructure/` (11 souborů) pokrývá single-node případ. |
| Unknowns blocking | Existence/parametry druhého uzlu (unknown #3). |

## 3. Consul — **ONLY IF** (≥3 uzly + dynamická discovery potřeba)

- **Solves**: service discovery, health-check katalog, KV, mesh. **Does NOT solve**: nic, co na 1–2 uzlech chybí — Tailscale MagicDNS dává stabilní jména, Nomad ≥1.3 má **vlastní service discovery** bez Consulu, config je dnes env-var based.
- **Fit**: **ONLY IF** — až budou ≥3 uzly a služby se budou stěhovat dynamicky. | **Complexity**: HIGH (raft kvorum, gossip, ACL, agent na každém uzlu). | **Blast radius**: ztráta kvora = výpadek discovery pro vše, co na něm závisí.
- **Avoid**: service mesh (Connect) — pro single-tenant lab za Tailscale čistý overhead.
- **Evidence**: nula konfigurace v repu; jen 2 zmínky v próze (`docs/tools-libraries.md`, `docs/garden/platform/capability-overview.md` — „Consul likely"). 904 grep hits = „console/consult" šum.
- **Unknowns**: budoucí topologie (unknown #3).

## 4. Boundary — **NO**

- **Solves**: zprostředkovaný, auditovaný přístup lidí k infrastruktuře (session brokering, credential injection). **Does NOT solve**: nic, co tu chybí — přístup má 1 člověk přes **Tailscale** (`tailscale0` up) a **stunnel@ssh-tls** (:443), oboje běží a funguje.
- **Fit**: **NO**. | **Complexity**: HIGH (controller+worker, DB závislost — vlastní Postgres schema). | Boundary vyžaduje Postgres a KMS — pro jednouživatelský lab absurdní poměr cena/výkon.
- **Evidence**: 1636 grep hits „boundary" = 100% Elixir module boundaries + próza; nula HashiCorp Boundary artefaktů. Host: `stunnel@ssh-tls.service` running, Tailscale IP aktivní.
- **Revize**: až kdyby přistupoval tým s potřebou session auditu per-user (CER/NIS2 kontext by to jednou mohl chtít — pak přehodnotit).

## 5. Terraform / OpenTofu — **ONLY IF** (živý Fly.io footprint) / LATER pro lokál

- **Solves**: deklarativní správa cloud zdrojů (Fly apps, GitHub repo settings — přesně to, co dělá `terraform/enterprise-infrastructure.tf`). **Does NOT solve**: konfiguraci jednoho fyzického hostu — tam je stav = systemd units + gitované configy; tofu bez provideru pro „můj obývák" nepřidá nic.
- **Fit**: **ONLY IF** Fly.io apps reálně žijí (UNKNOWN #2) → pak OpenTofu (licence MPL vs BUSL) pro fly zdroje. Pro lokální single-node **LATER/NO** — inventory YAML (`inventory.example.yml`) + gitované unit fily jsou přiměřená úroveň formalizace.
- **Complexity**: LOW-MEDIUM. | **Blast radius**: `destroy` na živých Fly zdrojích; state file bez zálohy.
- **Evidence**: `terraform/enterprise-infrastructure.tf` (provider `fly-apps/fly ~> 0.1.0` — pozn.: komunitní provider, zastarává), žádný state, žádné OpenTofu.
- **Avoid**: psát TF pro localhost (anti-pattern „IaC divadlo").

## 6. Packer — **NO**

- **Solves**: build immutable images (AMI/qcow/docker base). Tady: žádný image pipeline, žádná VM flotila, deployment je git worktree + systemd, případně Dockerfile build v CI.
- **Fit**: **NO**. | **Evidence**: 47 grep hits = slovníky (`data/reference/dicts/*.txt`) + próza; nula templates. Revize až při >3 fyzických uzlech s potřebou reprodukovatelného OS image (pak spíš cloud-init/NixOS diskuse, ne automaticky Packer).

## 7. Waypoint — **NO** (negativní kontrola potvrzena)

- HashiCorp Waypoint byl ukončen (archiv, konec 2023-2024); komunitní fork nemá trakci. Deploy pipeline už existuje (`just deploy-*` + three-phase doctrine `.aiad/policies/production-validation-doctrine.policy.md`). Nasazovat mrtvý produkt na živou doktrínu je přesně to, co pravidlo #10 zakazuje.
- **Fit**: **NO**, bez revize.

---

## Rozhodovací matice (skóre 1–5; váha kritéria pro TENTO cluster)

Skóre = jak moc nástroj v tomto clusteru dané kritérium zlepší (5 = zásadně, 1 = vůbec/zhorší). Váha odráží evidencí doloženou bolest (secrets akutní, discovery hypotetická).

| Kritérium (váha) | Vault | Nomad | Consul | Boundary | TF/OpenTofu | Packer | Waypoint |
|---|---|---|---|---|---|---|---|
| Secrets management value (**×3**) | **5** | 2 | 2 | 2 | 1 | 1 | 1 |
| Deployment orchestration value (×2) | 1 | **4** | 2 | 1 | 2 | 1 | 2 |
| Service discovery value (×1) | 1 | 3 | **5** | 1 | 1 | 1 | 1 |
| Edge node support (×2) | 3 | **5** | 4 | 2 | 2 | 2 | 1 |
| ARM/aarch64 friendliness (×1) | 5 | 5 | 5 | 3 | 5 | 4 | 1 |
| Operational simplicity (**×3**) | 3 | 3 | 1 | 1 | 4 | 4 | 2 |
| Security improvement (**×3**) | **5** | 2 | 2 | 3 | 2 | 2 | 1 |
| Debuggability (×2) | 4 | 4 | 2 | 2 | 4 | 4 | 2 |
| Backup complexity — nižší je líp (×2) | 3 | 4 | 2 | 2 | 4 | 5 | 3 |
| Migration risk — nižší je líp (×2) | 4 | 3 | 2 | 3 | 4 | 5 | 2 |
| Fit s Elixir/Phoenix/OTP (×2) | **5** | 4 | 3 | 2 | 3 | 2 | 2 |
| Fit s batch/crawler jobs (×2) | 3 | **5** | 2 | 1 | 1 | 1 | 1 |
| Fit s local AI/inference (×1) | 3 | 4 | 2 | 1 | 1 | 2 | 1 |
| Fit s budoucím multi-node (×1) | 4 | **5** | 5 | 3 | 3 | 3 | 1 |
| Avoids K8s-level complexity (×2) | 4 | **5** | 2 | 2 | 4 | 4 | 3 |
| **Vážený součet (max 145)** | **106** | **106** | 71 | 57 | 79 | 79 | 47 |

**Komentář ke skóre, protože tabulka bez myšlení je Excel s ambicemi:**

- **Vault 106**: táhne třemi ×3 kritérii (secrets 5 — 112 env vars + plaintext unit; security 5 — audit log + revokace; simplicity 3 — raft single-node je zvládnutelný, ale seal/unseal je reálná daň). Elixir fit 5: `vault agent` → env file → `System.get_env` beze změny kódu. Backup 3: raft snapshot je snadný, ale unseal-key disciplína je nová povinnost.
- **Nomad 106**: stejný součet, ale jinak rozložený — táhnou ho hypotetická kritéria (edge 5, batch 5, multi-node 5), zatímco Vault táhnou kritéria **dnešní**. Orchestration 4, ne 5: na 1 uzlu je přínos proti systemd ~0, skóre odráží připravené jobspecy + budoucnost. Proto pořadí Vault → Nomad, ne naopak: stejná čísla, různá jistota.
- **Consul 71**: discovery 5 je jeho jediná pětka a je hypotetická; simplicity 1 a backup 2 (kvorum, gossip, ACL) ho pohřbívají, dokud discovery bolest reálně nevznikne. Nomad native SD + Tailscale MagicDNS pokrývají 90 % use-case zadarmo.
- **Boundary 57**: security 3 (audit sessions je reálná hodnota — jednou, pro tým), vše ostatní pod 3. Tailscale+stunnel evidence = duplikace.
- **TF/OpenTofu 79**: slušná čísla ze simplicity/debuggability, ale secrets 1 a batch 1 — neřeší žádnou dnešní bolest; smysl jen nad Fly.io zdroji (UNKNOWN).
- **Packer 79**: vysoké „neškodí" skóre (simplicity 4, backup 5 — nic neběží, nic nezálohuješ), nulové „pomáhá" skóre. Vysoký součet ≠ nasadit; je to artefakt toho, že nepřítomný nástroj nemá provozní náklady. Verdikt NO platí.
- **Waypoint 47**: mrtvý produkt, negativní kontrola splnila účel.

## Unknowns

Viz `00-discovery-audit.md` — #1 backup, #2 Fly.io stav, #3 topologie budoucích uzlů, #4 dnešní úložiště reálných klíčů.

## Decisions

1. **Vault = YES, první.** 2. **Nomad = LATER**, aktivační gate: druhý uzel nebo potřeba izolace crawler workloadů. 3. **Consul = ONLY IF** ≥3 uzly. 4. **Boundary, Packer, Waypoint = NO.** 5. **OpenTofu = ONLY IF** Fly.io žije (pak přepsat `terraform/` na OpenTofu a spravovat jen fly zdroje).

## Next actions

→ `02-target-architecture.md` (výběr varianty), `04-first-wedge-plan.md` (Vault wedge).
