# Target Architecture — HashiCorp v Prismatic clusteru

**Datum**: 2026-07-07 | **Vstupy**: `00-discovery-audit.md`, `01-tool-fit-matrix.md`

## 🇨🇿 Shrnutí

Tři varianty (A minimalistická, B vyvážená, C těžká). Pro současný stav — 1 uzel, žádný backup proces doložen, secrets plaintextem — je jediná obhajitelná volba **varianta A**. Varianta B má smysl až po fyzické existenci ≥2 uzlů, varianta C nemá při současné evidenci žádné odůvodnění a je uvedena hlavně proto, aby bylo explicitně řečeno, proč ji nedělat.

---

## Varianta A — Minimalistický stack (DOPORUČENO)

**Složení**: Vault (single-node, raft, systemd) + systemd jako orchestrátor (status quo) + existující služby (`postgresql@17-main`, `redis-server`, `meilisearch`, `minio`) + stunnel/Tailscale pro vzdálený přístup. Nomad připraven, ale neaktivován (jobspecy v gitu čekají na gate). Bez Consulu.

| Otázka | Odpověď |
|---|---|
| Kdy vybrat | Teď. 1 uzel, 1 operátor, akutní secrets bolest, žádná doložená discovery/orchestration bolest. |
| Kdy odmítnout | Až budou ≥2 produkčně zapojené uzly s pravidelným přesunem workloadů — pak přejít na B. |
| První milestone | `prismatic-platform.service` čte secrets z Vault-rendered `EnvironmentFile` místo plaintextu v unitu. |
| Největší riziko | Vault se stane single point of failure pro boot aplikace. Mitigace: agent renderuje env file na disk — restart aplikace nepotřebuje živý Vault; sealed Vault blokuje jen rotaci, ne provoz. |
| Rollback | Vrátit `Environment=`/`EnvironmentFile=` řádky v unit filu na původní hodnoty (git diff unit filu uchovat před změnou), `systemctl --user daemon-reload && restart`, Vault stopnout. Aplikační kód se nemění vůbec → rollback = konfigurace, ne kód. |
| První služby ve Vaultu obsluhované | `prismatic-platform.service` (user unit, port 4100). Nic jiného. |
| Co NESMÍ běžet jako první | Postgres/Redis/Meilisearch credentials rotace (dynamic secrets) — nejdřív statické KV; žádná změna DB auth v první vlně. |
| První secrets do Vaultu | `MEILISEARCH_API_KEY` (dnes plaintext v unitu), `SECRET_KEY_BASE`, `DATABASE_URL`, `LIVE_VIEW_SIGNING_SALT` (kvůli fallbacku `"production_salt"` v `config/prod.exs:60`), LLM klíče (`ANTHROPIC_API_KEY`, `OPENAI_API_KEY`, `OPENROUTER_API_KEY`). |
| Workloady do Nomadu | Žádné (Nomad neaktivní). |
| Workloady mimo Nomad | Všechny. |

## Varianta B — Balanced stack (gate: ≥2 uzly)

**Složení**: A + Nomad (server na node-01, client na node-01 + edge uzlech přes Tailscale) + Nomad native service discovery (NE Consul) + Prometheus/Grafana z `docker-compose.observability.yml` nebo pod Nomadem + OpenTofu pro Fly.io zdroje (pokud žijí).

| Otázka | Odpověď |
|---|---|
| Kdy vybrat | Fyzicky existuje edge-01/jetson-01, chceš crawler/OSINT joby s jinou IP lokalitou nebo ARM inference, a Vault fáze je hotová a stabilní ≥1 měsíc. |
| Kdy odmítnout | Dokud je druhý uzel hypotéza. Nomad server bez klientů je terárium. |
| První milestone | Neškodný batch job (jednorázový crawler run) doběhne pod Nomadem na node-01; pak tentýž typ jobu na edge-01. |
| Největší riziko | Šíření stavových služeb do Nomadu příliš brzy (`nomad-jobs/postgresql.nomad.hcl` v repu svádí). Postgres zůstává pod systemd na node-01, dokud neexistuje replikace + backup. Druhé riziko: Nomad API bez ACL/TLS = RCE. |
| Rollback | Joby zpět pod systemd (unit fily zůstávají v gitu); Nomad agent stop; Tailscale síť nedotčena. |
| První služby | Batch: crawler/OSINT one-shot joby. Poté stateless workers (worker-only release BEAM instance). |
| Co NESMÍ běžet jako první | `postgresql.nomad.hcl`, `meilisearch.nomad.hcl`, hlavní `prismatic_web` endpoint. |
| První secrets | Nomad→Vault integrace (workload identity) pro crawler joby — API klíče OSINT zdrojů. |
| Workloady do Nomadu | Oban-worker-only BEAM release, crawlery, CPU inference (whisper.cpp batch). |
| Mimo Nomad | Postgres, Redis, Meilisearch, MinIO, hlavní web endpoint (dokud není multi-node ingress vyřešen). |

## Varianta C — Heavy stack (NEDOPORUČENO při současné evidenci)

**Složení**: B + Consul (mesh) + Boundary + Packer + přísná PKI (Vault jako CA, mTLS všude).

| Otázka | Odpověď |
|---|---|
| Kdy vybrat | ≥3 trvalé uzly, více operátorů/uživatelů s potřebou session auditu (CER/NIS2 zákaznický požadavek), služby se dynamicky stěhují, compliance vyžaduje mTLS mezi službami. |
| Kdy odmítnout | Teď a v dohledné době. Každá komponenta navíc = další raft/kvorum/ACL/backup povinnost pro jednoho člověka. Consul kvorum na 1 uzlu je oxymóron. |
| První milestone | (hypoteticky) Vault PKI engine vydává certy pro inter-node mTLS. |
| Největší riziko | Operátor-bus-factor 1: stack, který po 3 měsících nikdo nedokáže bezpečně upgradovat. To je kubernetizace bez Kubernetes. |
| Rollback | Řádově dražší než u A/B — mesh se z aplikací nevyplétá snadno. I proto nezačínat. |
| První secrets / služby / workloady | N/A — varianta se nevybírá, sekce záměrně neplněna, aby nevznikl dojem plánu. |

## Decisions

- **Zvolena varianta A.** Přechod A→B je aditivní (nic z A se nezahazuje), takže volba A nezavírá dveře.
- Nomad jobspecy v repu se **nezahazují** — jsou to připravené artefakty pro gate B; ale označit je v repu jako neaktivní (README poznámka), aby nesváděly k předčasné aktivaci (zejména `postgresql.nomad.hcl`).
- Consul se nezavádí ani ve variantě B — Nomad native SD + Tailscale MagicDNS. Consul má vlastní decision gate až při ≥3 uzlech (roadmap Phase 8).

## Unknowns

- Ingress strategie pro multi-node budoucnost (kde terminuje TLS pro veřejný provoz — dnes Fly.io? UNKNOWN #2). Ovlivňuje B, ne A.
- Topologie edge uzlů (UNKNOWN #3) — dokud neexistují, B je papír.

## Next actions

→ `03-implementation-roadmap.md` (fáze 0–10 s gate podmínkami), `04-first-wedge-plan.md` (wedge pro variantu A).
