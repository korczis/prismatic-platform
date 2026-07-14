---
name: scripts-mission
description: Complete inventory, consolidation, DRY refactor, enforcement, and DX overhaul mission for the entire ./scripts/**/*.* subsystem
argument-hint: "(none — the mission prompt is already fully scoped and is dispatched as-is)"
allowed-tools: Task, Read, Grep, Glob, Bash, Write, Edit
version: 1.0.0
category: developer-experience
classification: SCRIPTS_SUBSYSTEM_CONSOLIDATION
operational-authority: Multi-Agent Scripts Platform Modernization
mission-type: Full-subsystem inventory, architecture redesign, migration, testing, documentation and enforcement
auto-routing: refactor + architecture + qa + devops + security + docs + shell_scripting + elixir_tooling
output: BASELINE + FULL INVENTORY + TARGET ARCHITECTURE + STAGED MIGRATION + TEST SUITE + DOCTRINE ENFORCEMENT (SCRIPT001-SCRIPT025) + STRUCTURED FINAL MISSION REPORT
requires-user-input: false
interactive: false
estimated-duration: multiple hours; may span multiple sessions on a large repository
success-metrics: All completion criteria in the mission prompt (§36) satisfied; final response follows the required structured format (§37)
quality-gates: reproducible git baseline, evidence-backed inventory before any rewrite, staged migration (no blind mass rewrite), regression tests for every fix, doctrine enforcement wired into CI/hooks, no fabricated completion claims
---

# Scripts Mission Skill

> **Operační mandát**: Kompletní, na důkazech založená modernizace celého podstromu `./scripts/**/*.*` — od syrové inventarizace přes cílovou architekturu, postupnou migraci, testovací architekturu, až po doktrínové vynucování (SCRIPT001–SCRIPT025) a DX integraci napříč Mix/`just`/Make/CI/git hooks. Toto NENÍ generický šablonovací příkaz — mise je již plně konkrétní a připravená k okamžitému spuštění.

## ⚠️ Než to spustíš — přečti si toto

`/scripts-mission` odpaluje **extrémně těžkou, vyčerpávající misi**. Toto není rychlá oprava ani jednorázový lint. Očekávaný rozsah práce:

- **Doba trvání**: řádově hodiny nepřetržité autonomní práce; u velkého/starého `scripts/` stromu klidně **více relačních session** (multi-day), protože mise výslovně zakazuje ukončení pouhým plánem nebo částečnou implementací.
- **Šíře záběru**: úplná inventarizace každého trackovaného souboru pod `scripts/`, graf volajících/závislostí, shluky duplicitní odpovědnosti, portabilita/bezpečnost/spolehlivost analýza, návrh cílové architektury, postupná migrace v 10 fázích (A–J), vrstvená testovací architektura (static/unit/contract/integration/golden/mutation/portability), 25 doktrínových kódů (SCRIPT001–SCRIPT025), CI/hook/Mix/`just` integrace, a kompletní dokumentační sada.
- **Vedlejší dopady**: mise explicitně povoluje (a vyžaduje) úpravy sousedních souborů — `justfile`, `Makefile`, `mix.exs`, `.github/workflows/**`, `.gitlab-ci.yml`, `.githooks/**` — kdykoliv je to nutné pro korektní integraci. Neomezuje se čistě na `scripts/`.
- **Nevratnost rozhodnutí**: mise provádí skutečné přesuny souborů, mazání zastaralých duplicit, a vynucovací gate, které mohou blokovat budoucí commity (nové SCRIPT-doktrínové porušení = fail).

**Spouštěj toto vědomě, ne mimochodem.** Pokud chceš jen rychle nahlédnout do stavu `scripts/` nebo opravit jeden konkrétní skript, použij `/analyze`, `/fix`, `/dead-code` nebo `/reconnaissance` místo toho — jsou o řády levnější.

Tato mise běží v souladu s pravidlem **Git Worktree Operating System** (viz `CLAUDE.md`) — nespouštěj ji na sdíleném root checkoutu; použij dedikovaný `git worktree` se svým scope claimem.

## Funkce

Invokace `/scripts-mission`:

1. **Načte celý soubor** `.aiad/prompts/scripts-consolidation-mission.prompt.md` (aktuálně 1141 řádků, 39 sekcí) **v plném znění**.
2. **Provede jeho obsah jako živé mission instructions** pro aktuální session — ne jako referenci k parafrázi, ne jako inspiraci. Prompt sám o sobě je již plně konkrétní (viz jeho vlastní hlavička: *"concrete, task-specific mission prompt... already scoped to `./scripts/**/*.*` and can be dispatched as-is"*), takže na rozdíl od generických doktrínových šablon (např. `full-repo-doctrine-enforcement-mission.prompt.md`) **nevyžaduje žádnou substituci argumentů, placeholderů ani cílového scope** — spouští se 1:1.
3. Postupuje přesně podle Operating Mode v §0 promptu: autonomní běh bez zastavování mezi běžnými implementačními fázemi, žádné tvrzení o dokončení bez ověřeného chování, aplikace aktuálně platných doktrín zjištěných přímo z repozitáře (ne z historických počtů nebo zkopírovaných shrnutí).

## MANDATORY FIRST ACTION

Před jakoukoliv implementační prací **musí** být provedeny první kroky přesně podle §39 (First Actions) mission promptu, v pořadí:

1. Načíst aktuální session/doktrínový kontext (`.claude/session-context/LATEST_SESSION.md`, `CLAUDE.md`, `AGENTS.md`, `.aiad/README.md`, registries, `.aiad/policies/**/*.md`, `scripts/**/CLAUDE.md|AGENTS.md|README*`, `justfile`, `Makefile`, `mix.exs`, CI/hook definitions — jen existující soubory, viz §3).
2. Zachytit git baseline (`git rev-parse --show-toplevel`, `--show-current`, `HEAD`, `git status --short`, `git diff --stat`, `git diff --name-only` — viz §4) a zjistit, které validační příkazy repozitář reálně podporuje.
3. Postavit úplnou inventarizaci `scripts/**/*.*` (§5) a graf volajících/závislostí (§6.3).
4. Identifikovat shluky duplicitní odpovědnosti (§6.2) a všechny hardcoded osobní/strojové cesty (§6.4, §29).
5. Zmapovat stávající sdílené knihovny a konkurující bootstrap patterny.
6. Zmapovat všechny integrace z Mix/`just`/Make/CI/hooks.
7. Až poté navrhnout cílovou architekturu a fázovaný migrační plán (§7–§8) a **okamžitě pokračovat do implementace** — mise se nesmí zastavit jen u návrhu.

Toto pořadí je závazné. Přeskočení baseline capture nebo inventarizace před jakýmkoliv přepisem architektury je porušení pravidla **2.1 Evidence before modification** a **2.2 No blind mass rewrite** z promptu.

## Usage

```bash
/scripts-mission
```

Příkaz nepřijímá argumenty — mission prompt je již plně scoped na `./scripts/**/*.*`. Nepoužívej `--goal`, `--source` ani jinou substituci parametrů jako u `/route-align`; zde by substituce neměla co nahrazovat.

## Co mise pokrývá (shrnutí 39 sekcí promptu)

Toto je shrnutí na vysoké úrovni pro orientaci — **závazné je vždy přesné znění** v `.aiad/prompts/scripts-consolidation-mission.prompt.md`. Neparafrázuj ani nezjednodušuj konkrétní požadavky z promptu bez ověření proti souboru.

### Operating mode a pravidla (§0–§4)
Autonomní operační režim bez mezikroků na schválení; devatenáct (§2.1–§2.7) non-negotiable pravidel — evidence before modification, no blind mass rewrite, no fake DRY, no compatibility fiction, no bypasses (`--no-verify`, `SKIP_*=1`, `|| true`), no mutation of unrelated user work, every claim reproducible; povinný kontext load (§3) a git baseline capture (§4).

### Discovery a inventarizace (§5–§6)
Kanonický inventární YAML model per soubor (jazyk, viditelnost, lifecycle, owner, závislosti, destructive/idempotent/interactive flagy, CI/hook/`just`/Mix usage, atd.) uložený v jednom zdroji pravdy (např. `scripts/registry.yml`); osm diskovery analýz — taxonomie souborů, duplicitní odpovědnost (shlukování s similarity evidence), caller graph, portabilita, spolehlivost, bezpečnost/secrets, dokumentace, testy.

### Cílová architektura a příkazový povrch (§7–§9)
Návrh `scripts/{bin,lib,commands,internal,migrations,tests,schemas,registry.yml,README.md,generated}` (jen jako příklad, ne povinný strom); jedno koherentní operátorské rozhraní (Mix task / `just` / scripts / Make / CI / hooks) s explicitním směrem závislostí (`human/CI entrypoint → just|Mix → domain implementation → shared libraries`) bez kruhové delegace; kontrakt metadat pro každý veřejný skript (id, lifecycle, owner, destructive, dependencies, exit_codes, atd.).

### Jazykově specifické runtime standardy (§10–§12)
Jeden kanonický Bash bootstrap (`set -Eeuo pipefail`, root resolution, error traps, cleanup, dry-run, redaction, atd.); audit `.exs` skriptů s migrací aplikačně-vědomého chování do testovaných Mix tasků; audit Python skriptů s typed functions, `pathlib`, `argparse`, deterministickými exit kódy.

### CLI/config/dependency/risk/concurrency/observability standardy (§13–§18)
Sjednocený CLI kontrakt (`--help`, `--json`, `--dry-run`, `--yes`, standardní exit kódy 0/2/3/4/5/6/7/8/9/10); eliminace duplicitní konfigurace ve prospěch kanonických zdrojů (odvozených z `mix.exs`, Docker Compose, CI definic); dependency declaration + `./scripts/prismatic doctor`; klasifikace destruktivních operací podle rizika s target-aware confirmation; locking/idempotency standardy; observability eventy (`script.started/completed/failed/rollback_*`) bez leaku secrets.

### Testovací architektura (§19)
Sedm vrstev: static validation (shellcheck/shfmt/bash -n/mix format/credo), unit testy sdílených knihoven, contract testy pro každý stabilní veřejný příkaz, integration testy reprezentativních workflow, golden testy pro generovaný obsah, mutation/failure-path testy, portability testy (Linux/macOS/CI).

### Performance a dokumentační architektura (§20–§21)
Měření před optimalizací (startup latency, redundantní Docker/Mix startup); performance budgets pro `doctor`/fast validaci/pre-commit; povinná dokumentační sada (`scripts/README.md`, `docs/automation/{ARCHITECTURE,COMMAND_REFERENCE,CONTRIBUTING,TESTING,SECURITY,MIGRATION,TROUBLESHOOTING,DEPRECATIONS,OWNERSHIP}.md`) generovaná z registru, ne ručně udržovaná.

### DX/Mix/CI/hook integrace (§22–§25)
`./scripts/prismatic list|search|info|doctor|docs|validate` nebo ekvivalentní Mix/`just` rozhraní; kanonické Mix tasky (`mix scripts.list|validate|docs|graph|doctor|test`) jen tam, kde přidávají hodnotu; CI stages volající kanonické gate namísto reimplementace; pre-commit jen rychlé deterministické kontroly, pre-push těžší testy — hooky vždy volají kanonické validátory, nikdy nekopírují logiku.

### Doktrínové vynucování (§26)
Rozšíření doktrínového enginu o 25 strojově detekovatelných kódů `SCRIPT001`–`SCRIPT025` (unknown public script, duplicate command ID, missing metadata, hardcoded personal path, unsafe destructive command, secret leakage risk, dependency cycle, atd.) se `fast`/`full`/`changed`/`json` režimy; staged enforcement s ratchetem a scoped/expiring waivers — žádný blanket waiver.

### Migrační strategie (§27–§31)
Deset fází A–J (Discovery&Architecture → Foundation → High-value entry points → CI/hooks → Deployment&Recovery s maximální opatrností → Domain tools → Generators/remediation → Deprecation shims → Documentation&Enforcement → Final cleanup); pravidla konsolidace duplicit (explicitní command IDs jako `deploy.production` místo `deploy-final.sh`); odstranění hardcoded osobních cest; politika generovaných artefaktů (header "Generated file. Do not edit directly."); archivace jednorázových skriptů.

### Bezpečnostní validace a jazyk dokumentace (§32–§33)
Dedikované kontroly na `curl | sh`, unverified downloads, disabled TLS, secret-like values, root execution, atd. s prokázanou reachability před remediací; dokumentační jazyk podle aktivní CZE doktríny (technické identifikátory anglicky, vysvětlující prosa česky).

### Finální deliverables a completion criteria (§34–§39)
Validation matrix (`mix format/compile/credo/test/check.doctrines/quality.gates.check`, shellcheck, shfmt, script test suites, generated docs drift); required deliverables (§35: machine-readable artefakty, runtime artefakty, testy, integrace, dokumentace, finální reporty); devět kategorií completion criteria (§36: inventory, architecture, portability, reliability, DRY, testing, enforcement, documentation, validation); povinný strukturovaný formát finální odpovědi (§37 — viz níže); průběžný mission ledger po každém batch (§38); přesná sekvence prvních 13 kroků (§39, mirrored výše jako MANDATORY FIRST ACTION).

## Required Final Response Format

Finální odpověď mise **musí** obsahovat přesně strukturu z §37 promptu:

```text
Mission result:        COMPLETE | COMPLETE WITH EXPLICIT WAIVERS | PARTIALLY COMPLETE DUE TO PROVEN EXTERNAL BLOCKER
Baseline:               branch, commit, initial dirty state, pre-existing failures
Inventory summary:      total files by language, entry points, deprecated/archived/removed, resolved duplicate clusters
Architecture delivered: canonical interface, registry, libraries, dependency direction, enforcement
Files changed:          grouped by runtime / tests / CI-hooks / docs / governance / migrations
Validation evidence:    per command — command, result, duration, summary
Remaining risks:        concrete only, no generic "future improvements"
Waivers:                exact rule, exact path, owner, rationale, expiry, tracking reference
Migration map:          old command paths -> canonical replacements
Final doctrine verdict: per doctrine — PASS | PASS WITH EXPLICIT WAIVER | NOT APPLICABLE | FAIL, with evidence
```

`Mission result: COMPLETE` nesmí být použito, pokud zůstávají nevyřešené povinné gate.

## Functional layer

Skill `.claude/skills/scripts-mission/` · command spec `.aiad/commands/scripts-mission.md` · prompt `.aiad/prompts/scripts-consolidation-mission.prompt.md` · workflow `.aiad/workflows/scripts-mission.workflow.md`.

> Poznámka: command spec a workflow soubory výše mohou být v době čtení tohoto SKILL.md ještě rozpracované (vznikají paralelně) — pokud chybí, mise zůstává plně spustitelná přímo z promptu; skill soubor nezávisí na jejich existenci pro svou vlastní funkčnost.

## Limitations & Considerations

### Current Limitations
- Toto je čistě **prompt-load + agentní vykonání** — žádný předkompilovaný "scripts-mission engine" neexistuje. Kvalita výsledku závisí na modelu a agentech vykonávajících misi, ne na deterministickém nástroji.
- Mise nemá vestavěný checkpoint/resume mechanismus mimo `git` historii a mission ledger popsaný v §38 promptu — přerušení session vyžaduje ruční navázání z posledního zaznamenaného batch.
- Rozsah `scripts/**/*.*` v tomto repozitáři může být velmi velký; plné dokončení všech 10 migračních fází (§27) v jedné session není garantováno.

### Kdy NEPOUŽÍVAT
- Pro opravu jednoho konkrétního skriptu → použij `/fix` nebo `/code`.
- Pro rychlý přehled stavu `scripts/` bez závazku k plné migraci → použij `/analyze` nebo `/reconnaissance`.
- Pro detekci mrtvého kódu bez architektonického refaktoru → použij `/dead-code`.

---

**Classification**: SCRIPTS_SUBSYSTEM_CONSOLIDATION
**Authority Level**: Multi-Agent Scripts Platform Modernization
**Source of truth**: `.aiad/prompts/scripts-consolidation-mission.prompt.md` (binding wording — this SKILL.md is a navigation/summary layer, not a replacement)
**Integration**: Modifies `scripts/**`, and where required `justfile`, `Makefile`, `mix.exs`, `.github/workflows/**`, `.gitlab-ci.yml`, `.githooks/**`, `docs/automation/**`
**Quality Assurance**: Evidence-backed inventory before rewrite, staged migration, regression tests, SCRIPT001-SCRIPT025 doctrine enforcement, structured final report per §37
