# Threat Model — Vault v Prismatic clusteru

## České shrnutí

Threat model pro zavedení Vaultu na single-node cluster (node-01) s Tailscale overlay a lokálními stavovými službami. Hlavní posun: dnes je „secrets store" = plaintext soubory rozeseté po hostu (systemd unit, `~/.config/prismatic/*.env`, pravděpodobně `.envrc.local`); Vault je koncentruje do jednoho auditovaného místa. Tím se snižuje plocha úniku, ale vzniká nový crown-jewel a nový single point of failure. Model říká, kde jsou hranice důvěry a co je akceptované riziko na jednom uzlu.

## Scope

Vault server + agent na node-01, klienti (Prismatic app, CI budoucí, edge budoucí), lokální síťové hranice. Prostředí `lab` a `prod` (lokální systemd deployment).

## Non-goals

Threat model aplikace Prismatic samotné (OSINT právní rizika, web attack surface — mimo scope); HA/multi-DC scénáře.

## Evidence

- Síťové hranice hostu: `ip -brief addr` → `enp3s0 192.168.100.10/24` (LAN), `tailscale0 100.65.22.118` (overlay), `docker0` down.
- Vzdálený přístup: `stunnel@ssh-tls.service` (:443→sshd), Tailscale.
- Dnešní úložiště secrets: `systemctl --user cat prismatic-platform.service` (plaintext env), `~/.config/prismatic/*.env`.
- Jeden disk `sda 465.8G` pro systém i data (`lsblk`) — failure domain zahrnuje i budoucí Vault raft dir.
- Jediný operátor (trust level high, `../inventory.example.yml`).

## Assets (co chráníme)

| Asset | Class | Dopad kompromitace |
|---|---|---|
| Unseal/recovery keys + root token | S5 | totální — vše ve Vaultu |
| Vault raft data dir | S5 (šifrovaný at-rest, ale + keys = vše) | vše při současném úniku keys |
| Raft snapshoty (backupy) | S5 ekvivalent | dtto — proto šifrovat zvlášť |
| S4 credentials (LLM, Stripe, GitLab, ISDS) | S4 | finanční škody, supply-chain, právní odpovědnost (ISDS = úřední komunikace) |
| S2/S3 (SECRET_KEY_BASE, DB) | S2/S3 | kompromitace sessions / dat platformy |
| Audit log | S1 (metadata) | ztráta forenzní stopy; obsahuje HMAC hodnot, ne hodnoty |

## Actors & trust boundaries

- **TB0 localhost (root/korczis)**: kdo má shell na node-01, má dnes VŠECHNO (env soubory čitelné). Vault to nezmění pro root — root přečte paměť/agent token. Akceptované reziduální riziko na 1 uzlu; zisk Vaultu je audit, rotace a příprava na multi-node, ne ochrana proti local root.
- **TB1 LAN 192.168.100.0/24**: ostatní zařízení v síti. Vault listener sem NESMÍ (bind 127.0.0.1 + tailscale0 only). Meilisearch/Postgres bindy na LAN = ověřit (UNKNOWN).
- **TB2 Tailscale tailnet**: polodůvěryhodná — zařízení v tailnetu jsou autentizovaná, ale kompromitované zařízení v tailnetu = přístup k API portům. Mitigace: Tailscale ACL + Vault vlastní auth (approle/token) — overlay ≠ autorizace.
- **TB3 Internet**: žádný přímý ingress (public_ingress: false, stunnel :443 jen SSH). Vault nikdy nevystavovat.
- **Aktéři**: operátor (legit), AI agenti s shell přístupem (Claude/Codex sessions — reálný aktér v tomto repu! WOS doktrína existuje právě proto), malware na workstationu, útočník v LAN/tailnetu, cloud protistrany (Fly.io, LLM provideři).

## Detailed plan — hrozby a mitigace (STRIDE výběr, jen relevantní)

| # | Hrozba | Vektor | Mitigace | Reziduum |
|---|---|---|---|---|
| T1 | Únik S4 klíčů z plaintext souborů | čtení `~/.config/**`, unit filů, shell history zálohou/malwarem | migrace do Vault KV; env render s `0600` do tmpfs (`/run/user/1000/`), ne na sda | root/malware s user právy pořád dosáhne na rendered file — menší okno, auditní stopa |
| T2 | Ztráta všech secrets najednou (disk fail) | jeden disk sda, žádný doložený backup | raft snapshot timer + off-host kopie + restore drill PŘED migrací (roadmap Phase 0 blocker) | výpadek mezi snapshoty |
| T3 | Sealed Vault blokuje boot aplikace | restart hostu, OOM kill vaultu | agent render do souboru → aplikace bootuje i se sealed Vaultem ze staré kopie; unseal = manuální krok s runbookem | rotace nedostupná během seal |
| T4 | Krádež agent tokenu / AppRole secret_id | čtení disku, proces env | response-wrapped secret_id, krátké TTL, token bound k policy s read-only na 1 subtree; CIDR bound na 127.0.0.1 | lokální únos v TTL okně |
| T5 | AI agent session commitne secret / přečte Vault | Claude/Codex má shell | secrets NIKDY v repu (SEAL hook už blokuje `lib/`); Vault token pro AI sessions NEEXISTUJE (žádná policy pro ně); pre-commit secret scan rozšířit na `docs/` | agent s user shell může číst rendered env — jako T1 |
| T6 | Příliš široká policy | lidská chyba v HCL | policy review checklist (`05-policy-model.md`), deny-by-default, žádný `path "*"` mimo admin | |
| T7 | Vault API vystavené do LAN | chybný listener bind | `listener` na 127.0.0.1:8200 (+ tailscale IP až při edge fázi), `ufw`/firewall ověřit (UNKNOWN #5) | |
| T8 | Ztráta unseal keys | uložení na tentýž disk / zapomenutí | 5/3 Shamir, offline kopie na 2 fyzických místech, kvartální drill „najdi a použij keys" | lidský faktor |
| T9 | Backup = nešifrovaná kopie všeho | snapshot obsahuje vše | šifrovat snapshoty (age/GPG) klíčem drženým odděleně od snapshotů | |
| T10 | Audit log leak metadat | log obsahuje paths + HMAC | `0600`, logrotate, retention 90 d; HMAC brání čtení hodnot | korelace paths = info o tom, co existuje |

## Decisions

1. **Local root = out of scope** na single node; explicitně akceptované reziduum (zapsáno i v `10-decision-record.md` D7).
2. Rendered env files do **tmpfs** (`/run/user/1000/prismatic/`), ne na sda — nepřežívají reboot, nejsou v zálohách disku.
3. Vault bind pouze 127.0.0.1 do doby edge fáze; pak + tailscale0 s TLS.
4. Žádná Vault policy/token pro AI agent sessions — AI agenti pracují s kódem, ne se secrets.

## Unknowns

- Bind adresy `postgresql@17-main`, `meilisearch`, `minio` (LAN exposure?) — ověřit `ss -tlnp` v Batch 1.
- Firewall stav (`ufw status`) — unknown #5 z discovery.
- Fyzická bezpečnost node-01 (domácí prostředí — krádež zařízení = T2+T1; šifrování disku? UNKNOWN).

## Validation

Model pokrývá všechny S4/S5 assets z `01-secrets-inventory.md`; každá hrozba má mitigaci nebo explicitní akceptované reziduum.

## Rollback

Dokument — smazání souboru.

## Next actions

Zavřít UNKNOWN bindy/firewall v Batch 1 (`07-migration-backlog.md`); promítnout T2/T8 do `08-backup-restore-audit-monitoring.md`.
