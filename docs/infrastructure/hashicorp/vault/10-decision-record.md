# Decision Record — Vault wedge (Prompt 2/10)

## České shrnutí

Souhrn závazných rozhodnutí z celého `vault/` adresáře + rozhodovací matice secrets engines. Každé rozhodnutí má evidenci a revizní podmínku („kdy znovu otevřít").

## Scope / Non-goals

Scope: rozhodnutí Vault wedge. Non-goal: Nomad/Consul rozhodnutí (viz `../01-tool-fit-matrix.md`).

## Evidence

Odkazy per rozhodnutí níže; vstupy: `../00-discovery-audit.md`, `01-secrets-inventory.md`.

## Detailed plan — rozhodnutí

| ID | Rozhodnutí | Proč (evidence) | Znovu otevřít když |
|---|---|---|---|
| D1 | Vault první, varianta A (agent → EnvironmentFile), žádná změna Elixir kódu | 112 env vars, I1 plaintext, SEAL env-var doktrína; osiřelý pokus o runtime klienta | vznikne potřeba dynamic DB creds (→ přehodnotit B/agent-restart) |
| D2 | Rendered env do tmpfs `/run/user/1000/prismatic/` | přežije jen do rebootu, není v disk zálohách (T1/T2) | never — bezpečnostní invariant |
| D3 | Single-node raft kandidát; HA gate BLOCKING do splnění (drill, offline keys 2×, disk-encryption zjištěno) | 1 uzel (inventory); falešná HA na 1 fyzickém místě | druhý uzel v jiné failure domain |
| D4 | Root token jednorázový; break-glass = generate-root ceremonie | žádný „token v šuplíku" | never |
| D5 | Žádné auth metody bez klienta: no oidc, no kubernetes, userpass jen lab | žádný IdP, žádný K8s (discovery §5) | IdP/tým vznikne |
| D6 | Existující Vault artefakty repa: `scripts/vault/*` a `Dockerfile.vault`/`fly.vault.toml` se **revidují nebo mažou** v Batch 1; taxonomie z `migrate-secrets.exs` zamítnuta (plochá, bez env); osiřelý `test/prismatic/vault_client_test.exs` smazat (NMND — test bez implementace je lež v test suite) | discovery: artefakty z jedné dávky 2026-05-30, nezapojené | — |
| D7 | Local root na node-01 = akceptované reziduální riziko | single-user workstation; Vault řeší audit/rotaci/multi-node budoucnost, ne local root | multi-user / produkce mimo workstation |
| D8 | AI agent sessions nemají Vault identitu ani policy | AI agenti (Claude/Codex dle WOS) pracují s kódem; secrets do jejich kontextu nepatří | never bez samostatného threat review |
| D9 | Aplikační policies read-only; CI deploy nečte runtime secrets | blast radius (05-policy-model) | — |
| D10 | `test` env se do Vaultu nemigruje (fake hodnoty v `config/test.exs`) | žádný přínos, nový coupling CI na Vault | — |

### Secrets engine decision matrix

| Engine | Fit | Phase | Purpose | Risk | Notes |
|---|---|---:|---|---|---|
| `kv-v2` (mount `kv/`) | **YES** | Batch 1 | statické app/provider/webhook secrets, bootstrap | LOW | `max_versions=10`; soft delete default, `destroy` jen admin; metadata bez citlivých dat; naming dle `03-path-taxonomy.md` |
| `database` (PostgreSQL) | LATER | po Batch 5 | dynamic creds pro 6 Ecto repos (`Prismatic.Repo`…) | MED — lease expiry vs BEAM connection pool (DBConnection reconnect s novými creds vyžaduje agent-restart flow nebo runtime klienta = D1 revize) | dynamizovatelné: app DB users; statické zatím: superuser/migrace. Lease návrh: TTL 24h/max 72h (dlouhé, dokud restart flow není hladký). Rollback riziko: revoked lease za běhu = pool errors → zavádět s vydatným TTL |
| `pki` | LATER (gate: edge/Nomad mTLS) | roadmap Phase 4+ | interní CA: listener certy, edge node certs, budoucí Nomad/Consul TLS | MED — CA je závazek (revocation, rotace root) | model: offline root CA (mimo Vault) + Vault intermediate; TTL: leaf 30 d auto-renew agentem, intermediate 1 r; role per služba (`pki/issue/edge-node`); distribuce: vault agent; revocation: krátké TTL > CRL spoléhání |
| `ssh` (CA signer) | NO (revize při edge fázi) | — | krátkodobé SSH certy | — | přístup dnes: Tailscale SSH/klíče + stunnel — funguje, auditované Tailscale úrovní; zavést až s ≥2 spravovanými uzly, pak nahradí trvalé `authorized_keys` |
| `transit` | ONLY IF | — | encryption-as-a-service pro app data (OSINT case data? evidence vault moduly `apps/prismatic/lib/prismatic/evidence/`) | anti-pattern: šifrovat přes transit všechno a udělat z Vaultu latenční hot-path závislost každého requestu | první bezpečná integrace (pokud vůbec): šifrování ISDS cert blobů / exportních archivů at-rest — batch, ne hot path. Vyžaduje aplikační kód → samostatné rozhodnutí, ne wedge |

## Unknowns

Souhrn otevřených: U1 zdroje reálných hodnot; U2 ISDS cert; U3 MEILISEARCH_MASTER_KEY v root unitu; U4 mrtvé SaaS configy; CI runner issuer; off-host backup cíl; disk encryption node-01; Fly.io stav (D6 dopad).

## Validation

Každé D má evidenci; každé „LATER/ONLY IF/NO" má revizní podmínku.

## Rollback

Rozhodnutí se mění novým záznamem, ne editací historie.

## Next actions

Batch 0 dozávěr (U1–U4) → GO/NO-GO Batch 1.
