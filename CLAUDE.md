# CLAUDE.md — Navigační uzel platformy Prismatic

**Verze**: 19.4.0 (FAST Pillar Implementation — Loop-Speed Invariant Doctrine — 2026-05-31)
**Poslední aktualizace**: 2026-05-31
**Statistiky platformy**: 546 AIAD agentů | 233 AIAD příkazů | 98 aplikací | 15 752 zdrojových souborů | 6 558 testovacích souborů | **Skóre zdraví: `mix health.score`** | Validováno přes `mix prismatic.stats.validate`
**Doktrína**: **3NL+NMND+NWB+FLLM+M5M+NCLB+TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL+GITL+KNOW+RDME+NLLB+HYGIENE+CZE+BURL+CDUP+TEAM+SCTX+FAST** — 24 pilířů vynucování. **Plný popis pilířů, validačních příkazů a banned patterns**: [Core Enforcement Protocols](.claude/modules/reference/protocols/core-enforcement-protocols.md). BURL: [.aiad/policies/burl-base-url-hygiene.policy.md](./.aiad/policies/burl-base-url-hygiene.policy.md). CDUP: [.aiad/policies/cdup-component-duplication-prevention.policy.md](./.aiad/policies/cdup-component-duplication-prevention.policy.md). TEAM: [.aiad/policies/team-no-bypass-doctrine.policy.md](./.aiad/policies/team-no-bypass-doctrine.policy.md).

> 🇨🇿 **CZE pilíř #19 (Level 3 STRICT — blocking pro P0 cesty)**: Mateřský jazyk pro lidi, anglický pro stroje. Výchozí jazyk odpovědí: čeština (cs-CZ). Identifikátory v kódu, idiomy Elixir/Phoenix, úrovně logu a prefixy konvenčních commitů (`feat:`/`fix:`/`refactor:`/`perf:`/`build:`/`ci:`/`style:`/`test:`/`revert:`) → vždy EN. Plné znění politiky v [.aiad/policies/cze-czech-language-excellence.policy.md](./.aiad/policies/cze-czech-language-excellence.policy.md). Bypass per-commit: `[skip-cze]`. Bypass per-soubor: `<!-- cze-skip -->`. Nouzový bypass: `CZE_BYPASS=1 git commit ...`.

---

## 🇨🇿 Manažerské shrnutí — co tato platforma dělá a proč

Prismatic Platform je interaktivní rozhodovací a OSINT pracovní prostor postavený na ekosystému Elixir/Phoenix, který slouží jako zázemí pro náročnou due-diligence práci, vyšetřování ohrožení kritické infrastruktury a M&A analýzy. Platforma je organizována jako monorepo s 98 umbrella aplikacemi, 546 specializovanými AIAD agenty a 233 příkazy AIAD doménového jazyka.

Klíčový princip: **každý uživatelsky orientovaný text musí být v češtině, každý technický identifikátor musí zůstat v angličtině**. Tato dualita je vynucována pilířem CZE jako blokující pre-commit kontrola na nejvýše postavených dokumentech (CLAUDE.md, AGENTS.md, README.md, AGENT_REGISTRY.md). Pro ostatní řídící dokumenty platí poradní (advisory) režim, který signalizuje, kde je třeba doplnit českou hlavičku nebo vysvětlující odstavec.

Platforma sleduje jednotnou doktrínu zahrnující dvacet čtyři pilířů. Tyto pilíře nejsou jen abstraktní zásady — každý z nich má svůj policy soubor v adresáři `.aiad/policies/`, často také pre-commit hook v adresáři `.githooks/pre-commit.d/` a CI gate, který běží přes `mix check.doctrines`. Pilíře vznikaly postupně podle praktických potřeb: ZERO pro prevenci pádových chyb za běhu, SEAL pro bezpečnost, PERF pro výkonnostní omezení, NMND („žádná milost, žádné pochyby") pro nulovou toleranci k zástupným implementacím, NWB („žádná cesta zpět") pro permanentní řešení bez zpětné kompatibility, FAST („flow acceleration & slowdown termination") pro invarianty rychlosti cyklu vývoje, a tak dále až k nejnovějšímu CZE pro zajištění komunikační jasnosti pro česky mluvící tým a zákazníky.

### Jak používat tento dokument

Tento soubor slouží jako **rozcestník** — ne jako kompletní specifikace. Pro konkrétní úkol najdete v tabulce [Intelligent Task Routing](#-intelligent-task-routing--inteligentní-směrování-úkolů) odkaz na příslušný modul. Tabulky a technické bloky jsou ponechány v angličtině podle pravidla CZE o zachování technické interoperability, ale nadpisy sekcí a vysvětlující odstavce jsou česky.

**Doporučený postup pro nové členy týmu**: nejprve si přečtěte [Core Platform modul](.claude/modules/core/core-platform.md), poté [AGENTS.md](../../../AGENTS.md) pro pochopení agentního ekosystému, a nakonec relevantní doménové moduly podle vaší role.

**Pravidla práce**: nepřipouští se zástupné implementace v `lib/` kódu, není povolena obejití pre-commit hooků pomocí `--no-verify`, každá oprava chyby musí mít regresní test, každá změna musí projít přes 19-pilířovou validaci. Toto není byrokracie — je to ochrana před technickým dluhem, který se v platformě s 15 334 zdrojovými soubory dokáže rychle nahromadit.

---

## Operational Discipline Enforcement

Před jakýmkoli rozšiřením platformy je povinná operační disciplína. Tři vedoucí principy:

**Klíčové postuláty**:
- **one wedge first** — zaměř se na jednu věc do hloubky, ne na rozptýlené iniciativy
- **evidence-backed claims only** — každé tvrzení o platformě má podepřené důkazy, ne spekulace
- **operational trust over mythology** — věř těm, kdo skutečně spravují provoz, ne hype či legacy příběhům
- **boring external posture** — žádný sebeproblém, dark knight persona, secret-agency cosplay ani weapon-system framing
- **topology/provenance/uncertainty as core value** — přesně mapuj, kde věci jsou, odkud pochází a kam až se vztahují
- **no uncontrolled agent/doctrine sprawl** — agenty a pilíře se přidávají jen s důkazem nutnosti

Plný text: [docs/doctrine/OPERATIONAL_DISCIPLINE.md](../../../docs/doctrine/OPERATIONAL_DISCIPLINE.md)

---

## 🌳 Git Worktree Operating System (WOS) — povinný pro paralelní session

> 🇨🇿 **Klíčové pravidlo**: Žádná netriviální práce neběží v sdílené root working copy. Každá Claude/Codex/ChatGPT/human/autoheal session MUSÍ mít vlastní `git worktree` s vlastní větví, vlastními metadaty a deklarovaným scope. Pre-commit hooky 53 + 54 to vynucují automaticky.

**Quick start**:

```bash
just wt-new claude my-task          # vytvoří ../prismatic-worktrees/claude-my-task-<ts>
cd ../prismatic-worktrees/claude-my-task-*
source scripts/worktree-env.sh      # izolovaný PHX_PORT, MIX_BUILD_PATH, …
just wt-claim apps/some/path        # deklaruj scope
# (pracuj normálně)
just wt-doctor && just wt-test fast # pre-commit checkpoint
just wt-merge $(just wt-current) main
```

**Plný surface**: `just wt-help` (17 příkazů). **Plná dokumentace**: [docs/development/git-worktree-operating-system.md](../../../docs/development/git-worktree-operating-system.md). **Policy**: [.aiad/policies/wos-worktree-os-doctrine.policy.md](.aiad/policies/wos-worktree-os-doctrine.policy.md).

**Kdy je MAIN root povolen** (jen tato 4): read-only audit · trivial docs (`*.md`/`*.txt` v `docs/`/`.claude/`/`.aiad/`/README/CHANGELOG) · release orchestrace · emergency hotfix s `PRISMATIC_EMERGENCY_WORKTREE_OVERRIDE=1` + audit.

---

## 📝 Session Context Timestamp Doctrine (SCTX)

> 🇨🇿 **Princip**: Operační paměť platformy vyžaduje determinístické řazení. Všechny session-context soubory MUSÍ obsahovat ISO 8601 datum v názvu, aby byla zajištěna temporální kontinuita, chronologická prohledatelnost a operační transparentnost rozhodovacího procesu. Bez data není jasné, KDY byla rozhodnutí přijata, v jakém pořadí věci probíhaly a jak se evoluce implementace vyvíjela.

### Mandatory Timestamp Format (SCTX Doctrine)

Všechny nové soubory v `.claude/session-context/` MUSÍ následovat tento formát:

```
YYYY-MM-DD-{mission-slug}[-phase-indicator].md
```

**Příklad správného formátu**:
```
✅ 2026-05-23-session-context-timestamp-doctrine.md
✅ 2026-05-22-embodiment-phase2-iie-committed.md
✅ 2026-05-21-archer-supreme-seo-dominance-phase-4.md
✅ 2026-05-14-ma-dd-final-delivery.md
```

**Příklad NESPRÁVNÉHO formátu** (ZABLOKUJE se):
```
❌ session-context-timestamp-doctrine.md         # Chybí datum
❌ 2026-May-23-session-context.md               # Špatný formát data
❌ 05-23-2026-session-context.md                # Špatné pořadí
❌ 2026-05-23_session_context.md                # Špatný separator (_)
```

### Enforcement & Archival

- **Pre-commit Hook** (`.githooks/pre-commit.d/75-session-context-timestamp-enforcement.sh`): Blokuje soubory bez data v názvu
- **CI Gate**: Validace temporal ordering (datum v názvu vs. git commit date, tolerance ±1 den)
- **Automatic Archival**: Soubory starší 90 dní se přesunou do `.claude/archives/{YYYY}/session-context/`
- **Zpětná kompatibilita**: Legacy soubory bez data jsou akceptovány, ale nedoporučují se pro NOVÉ soubory

### WHY: Operační důvody

1. **Deterministic Retrieval** — vyhledání souboru z paměti: "Co jsme dělali 2026-05-22?" → `ls .claude/session-context/2026-05-22-*.md`
2. **Causal History** — mapování: která rozhodnutí vedla k jakým výsledkům, v jaké posloupnosti
3. **Git Archaeology** — relace mezi timestamp a git commit history bez zbytečného parsování
4. **Immutable Chronology** — datum je součást názvu, ne jen obsahu → nevztahuje se na rename
5. **Cognitive Continuity** — nový člen týmu či AI agent se orientuje v časové ose evolution

### Quick Operations

```bash
# Posledních 10 session
ls -t .claude/session-context/2026*.md | head -10

# Vše z dneška
ls .claude/session-context/$(date +%Y-%m-%d)-*.md

# Missions v určitém období
ls .claude/session-context/2026-05-{15..22}-*.md

# Hledání dle mission slug
grep -l "archer-supreme" .claude/session-context/2026*.md
```

**Plná dokumentace**: [.claude/session-context/README.md](../../../README.md)

---

## 🎯 Intelligent Task Routing / Inteligentní směrování úkolů

**For any task, find the optimal module below:**

| Task Type | → Load This Module | Purpose |
|---------------|----------------------|-------------|
| **Worktree workflow** | [🌳 Worktree OS](../../../docs/development/git-worktree-operating-system.md) | Paralelní session bez kolizí, 17 `just wt-*` příkazů |
| **Platform Understanding** | [📊 Core Platform](.claude/modules/core/core-platform.md) | Statistics, achievements, current state |
| **Platform Milestones** | [🏁 Milestones](.claude/modules/core/milestones.md) | Type system, dynamic stats, browser compat |
| **Agent Selection/Usage** | [🤖 Agent Hub](../../../AGENTS.md) + [Coordination](.claude/modules/domains/agents/agent-coordination.md) | 546 agents, command patterns, routing |
| **Development Work** | [💻 Development](../../../docs/guides/development.md) | Elixir/OTP standards, best practices, tools |
| **DX Flight Deck** | [🛩️ DX Flight Deck](../../../docs/development/dx-flight-deck.md) | Worktree-aware developer velocity, Claude prompts |
| **Feature Usage** | [⚡ Features](.claude/modules/domains/features/features.md) | OSINT, Academy, API, Perimeter, DD systems |
| **Security Tasks** | [🛡️ Security](../../../docs/applications/sectors/security.md) | Color-teams, threat analysis, security ops |
| **Quality Work** | [🎖️ Quality](../../../sites/promo/content/agents/quality.md) | Quality gates, enforcement, monitoring |
| **Infrastructure/Deploy** | [🏗️ Infrastructure](../../../sites/promo/content/glossary/infrastructure.md) | Architecture, deployment, CI/CD, production |
| **Platform Evolution** | [🔄 Evolution](../../../sites/promo/content/glossary/evolution.md) | Auto-evolution, SEADF framework, improvement |
| **Command Reference** | [📋 Commands](.claude/modules/reference/commands/core-commands.md) | Platform commands, usage patterns |
| **Protocol Compliance / Doctrine** | [⚠️ Core Enforcement Protocols](.claude/modules/reference/protocols/core-enforcement-protocols.md) | 23-pillar doctrine, banned patterns, NMND/NWB/ARCHER SUPREME, regression protocol |
| **Full-Repo Doctrine Mission** | [🧭 Doctrine Mission](#full-repository-doctrine-enforcement-mission-doctrine-mission) | Exhaustive repository-wide implementation, typing, testing, docs, doctrine pass |

---

## ⚡ Universal Doctrine Enforcement (ABSOLUTE COMPLIANCE — ALL SESSIONS)

**🚨 CRITICAL: 24 pillars MANDATORY every session. Violations result in immediate session termination.**

```
3NL + NMND + NWB + FLLM + M5M + NCLB + TACH + ZERO + PERF + SEAL +
DEPS + DOCS + OTEL + GITL + KNOW + RDME + NLLB + HYGIENE + CZE +
BURL + CDUP + TEAM + SCTX + FAST
```

**Enforcement summary**:
- **Pre-commit BLOCKING (9 pillars)**: ZERO, SEAL, PERF, HYGIENE, NMND, TACH, DEPS, RDME, SCTX (per `.githooks/pre-commit.d/75-session-context-*`)
- **Pre-commit ADVISORY (1 pillar)**: FAST (per `.githooks/pre-commit.d/56-fast-flow-budget`)
- **CI BLOCKING via `mix check.doctrines` (17 pillars)**: all except 3NL (architectural), CZE (separate bash hook), and FAST (advisory only)
- **CZE separate enforcement**: `.githooks/pre-commit.d/44-cze-language-check` (Level 3 STRICT for P0 paths)
- **SCTX pre-commit enforcement**: `.githooks/pre-commit.d/75-session-context-timestamp-enforcement.sh` (validates session-context filenames)
- **FAST advisory enforcement**: `.githooks/pre-commit.d/56-fast-flow-budget` (monitors loop speed budgets, non-blocking)
- **AI Review gate (PRE-COMMIT)**: `.githooks/pre-commit.d/03-ai-review-gate` runs `scripts/hooks/aiad-commit-gate.sh` BEFORE the commit object is created. FAIL/ERROR/MISSING/TIMEOUT block the commit. Contract: [`docs/ai-review/ENFORCEMENT_CONTRACT.md`](docs/ai-review/ENFORCEMENT_CONTRACT.md).
- **3NL**: architectural philosophy, no enforcement module
- **NO CODE / ANALYSIS / RESPONSES violating these principles**
- **ALL AI tooling MUST enforce doctrine compliance automatically**
- **`--no-verify` is FORBIDDEN** (detected by `.githooks/pre-commit.d/46-team-no-bypass-check`, `scripts/git-no-verify-guard.sh`, and `.githooks/pre-push-aiad-gate-marker`)
- **Legacy AI-review bypasses are DEPRECATED** (`SKIP_AI_REVIEW`, `AI_REVIEW_BYPASS`, `EMERGENCY_PUSH`, `[skip-ai-review]`) — see contract §5.4. Override path is the four `AIAD-Override-*` trailers plus `AIAD_ALLOW_COMMIT_OVERRIDE=1`, subject to protected-branch and forbidden-scope checks.

**🇨🇿 Per-pillar details, banned code patterns, regression protocol, commit validation, automatic rejection criteria, and all `just validate-*` commands** → [Core Enforcement Protocols](.claude/modules/reference/protocols/core-enforcement-protocols.md).

### Quick-Reference: 24 Pillars

| Pillar | Full Name | Pre-commit | CI |
|--------|-----------|------------|-----|
| 3NL | Three-Nested-Loops | — | — |
| NMND | No Mercy, No Doubts | ✅ BLOCK | ✅ |
| NWB | No Way Back | — | ✅ |
| FLLM | Flowbite LLM CSS Hygiene | advisory | ✅ |
| M5M | Max 5 Minutes | advisory | ✅ |
| NCLB | No Claim Left Behind | — | ✅ BLOCK |
| TACH | Total Assurance Comprehensive Hardened | ✅ BLOCK | ✅ |
| ZERO | Zero Error Runtime Operations | ✅ BLOCK | ✅ |
| PERF | Performance Engineering Runtime Fence | ✅ BLOCK | ✅ |
| SEAL | Security Enforcement Absolute Lock | ✅ BLOCK | ✅ |
| DEPS | Dependency Engineering Protection | ✅ BLOCK | ✅ |
| DOCS | Documentation Standard | — | ✅ |
| OTEL | Observability Telemetry | — | ✅ |
| GITL | GitLab Integration & Traceability | — | ✅ |
| KNOW | Knowledge Coverage | — | advisory |
| RDME | README Required In Every App | ✅ BLOCK | ✅ |
| NLLB | No Link Left Behind | — | ✅ |
| HYGIENE | Repository Hygiene | ✅ BLOCK | ✅ |
| CZE | Czech-Language Excellence | bash hook (Level 3) | — |
| BURL | Base URL Hygiene | ✅ BLOCK | planned |
| CDUP | Component Duplication Prevention | ✅ BLOCK (new defs) | planned |
| TEAM | Team Doctrine — No Bypass | ✅ BLOCK | ✅ |
| SCTX | Session Context Timestamp Enforcement | ✅ BLOCK | planned |
| FAST | Flow Acceleration & Slowdown Termination | advisory | planned |

### Regression Test Protocol (NON-BYPASSABLE)

Every bug fix MUST include regression test + validation report. **Full template** in [Core Enforcement Protocols](.claude/modules/reference/protocols/core-enforcement-protocols.md#regression-test-protocol-non-bypassable).

### Pre-Commit Validation (Quick Reference)

```bash
# Pre-commit blocks:
✅ ZERO grep scan, SEAL grep scan
✅ mix format --check-formatted
✅ mix compile --warnings-as-errors --force
✅ mix truth.validate
✅ mix credo --mute-exit-status (advisory)
```

**Full automatic rejection criteria + all `just validate-*` commands** → [Core Enforcement Protocols](.claude/modules/reference/protocols/core-enforcement-protocols.md#commit-validation--enforcement-automatic-rejection).

---

## 🚀 Primary Commands (95% of tasks)

```bash
/mycelialize "mission description"       # AI-assisted multi-agent orchestration (RECOMMENDED)
/orchestrate "task description"          # AI-powered agent routing (LEGACY COMPATIBILITY)
/archer-supreme "impossible mission"     # Strict quality enforcement mode
```

### Enhanced Mycelial Orchestration

```bash
/mycelialize "optimize platform performance" --integration=auto
/mycelialize "validate all platform claims" --doctrine=strict --evidence=comprehensive
/mycelialize "emergency platform stabilization" --priority=high
```

### Production Deployment (DX-Integrated, Three-Phase Doctrine)

```bash
just pre-deploy-validate                 # Phase 1: Quality gates + doctrine + security
just deploy-validate staging             # Full pipeline: deploy + validate (staging)
just deploy-production                   # Full pipeline: deploy + validate (production, requires confirm)
just post-deploy-validate production     # Phase 3: Health + functional + performance checks
just smoke-test production               # Quick 4-endpoint smoke test
just production-status                   # Current production health
just production-recover                  # Emergency recovery to previous release
just deploy-dry-run production           # Preview pipeline without executing
```

### Traditional Commands

```bash
# Development & Engineering
/code "feature description"              # Development tasks
/fix "bug description"                   # Bug resolution + regression prevention
/test "test requirements"                # Testing with quality validation
/optimize "performance target"           # Performance optimization
/route-align "/abc" --against "/def"     # Route topology analysis → execution prompt (default: prompt-only)

# DX Flight Deck (Worktree-aware Developer Velocity)
just dx-flight <target>                  # Full analysis: routes, apps, files, features
just dx-prompt <target>                  # Claude Code prompt only
just dx-route <route>                    # Route-specific analysis
just dx-app <app>                        # App-specific analysis  
just dx-file <file>                      # File-specific analysis
just dx-feature <name>                   # Feature development briefing

# Intelligence & Investigation
/investigate "target or topic"           # Intelligence gathering
/osint-investigate "target"              # OSINT operations
/ghost-recon "target"                    # Reconnaissance

# Platform Features
/perimeter                               # External Attack Surface Management
/academy                                 # Interactive learning
/api/v1/health                           # Auto-introspecting API health
/osint/toolbox                           # 123+ self-registering OSINT adapters
```

### Route Alignment Intake (`/route-align`)

> 🇨🇿 **Účel**: Když uživatel zadá route + (volitelně) source path, referenční route a cíl
> (fix/sjednocení/refactor), `/route-align` nejdřív **zmapuje topologii a posbírá evidence**,
> teprve pak navrhne řešení. Výchozí výstup je **execution prompt, ne patch** — kontrola zůstává
> na člověku. Implementace jen na explicitní `--execute`.

Default pipeline (prompt-only): RouteAlignmentSpec → topology discovery → evidence ledger →
inconsistency matrix → propagation/security review → architecture options → execution prompt →
test/validation/rollback plan. Ask only blocking clarification questions.

Anti-patterns (forbidden): blind patching · inventing source files · abstraction without ≥2 real
call sites · skipping tests/rollback · ignoring auth/security boundaries or downstream propagation.

Functional layer: skill `.claude/skills/route-align/` · spec `.aiad/commands/route-align.md` ·
prompt `.aiad/prompts/route-align.prompt.md` · workflow `.aiad/workflows/route-alignment.workflow.md`.
Current capability: **prompt- and workflow-backed only** — no Elixir analysis engine exists in the tree
and no `mix`/`just` route-align CLI is available. Prompt template tooling:
`scripts/aiad-prompt-{list,render,validate}.sh` + `just validate-prompt-registry`
(contract: `docs/architecture/adr/ADR-025-aiad-prompt-artifact-contract.md`).

### Full-Repository Doctrine Enforcement Mission (`/doctrine-mission`)

> 🇨🇿 **Účel**: Zatímco `/route-align` řeší úzký rozsah jedné route/topologie, `/doctrine-mission`
> je vyhrazen pro **vyčerpávající, repository-wide** implementační misi — pokrývá dotčené moduly,
> typy, testy, dokumentaci, registry, CI/CD i doktrínní pilíře (M5M, TACH, ZERO, DOCS, SEAL, PERF,
> CZE, BURL, CDUP, TEAM, SCTX) v jednom průchodu, s explicitní evidence-based completion sémantikou
> (`VERIFIED` / `PARTIALLY VERIFIED` / `BLOCKED`).

Toto je nákladná, dlouhoběžící mise — vhodná pro substantivní implementační úkoly vyžadující
plnou repository-wide konzistenci, nikoli pro rychlé opravy nebo drobné patche.

Functional layer: skill `.claude/skills/doctrine-mission/` · spec `.aiad/commands/doctrine-mission.md` ·
prompt `.aiad/prompts/full-repo-doctrine-enforcement-mission.prompt.md` · workflow `.aiad/workflows/doctrine-mission.workflow.md`.

---

## 🚀 Production Deployment Status & Readiness

> 🇨🇿 **Aktuální stav produkčního nasazení** (2026-05-30): Platforma je 95% připravena na produkční nasazení. Hlavní blokátor: 5,303 ZERO bare-rescue baseline violations (tracked in `.aiad/baselines/zero-bare-rescue.count`, grandfathered legacy debt, ratchet blocks NEW violations) vyžadující rezoluci před nasazením.

### Current Production State

| Component | Status | Score | Notes |
|-----------|--------|-------|--------|
| **Security Clearance** | ✅ APPROVED | 100% | COSMIC level clearance, all controls validated |
| **Performance** | ✅ OPTIMIZED | 92/100 | 24% build improvement, runtime optimized |
| **Integration** | ✅ COMPLETE | 100% | 7-MR consolidation ready, conflicts resolved |
| **Quality Gates** | ❌ BLOCKED | 95% | ZERO violations prevent deployment |
| **Infrastructure** | ✅ READY | 98% | All systems operational, monitoring active |
| **Documentation** | ✅ COMPLETE | 100% | Comprehensive runbooks and procedures |

### Production Blockers (P0)

**ZERO Doctrine Violations**: 5,303 bare-rescue baseline violations (tracked in `.aiad/baselines/zero-bare-rescue.count`, grandfathered legacy debt, ratchet blocks NEW violations)
```
Categories (legacy baseline):
├─ PORT_ENV_BINARY: ~2,000 violations (binary env strings in Port.open)
├─ BARE_RESCUE: ~2,500 violations (rescue without specific exception types)  
└─ BARE_RAISE: ~849 violations (string-based raise without defexception)
```

**Affected Applications**:
- `apps/prismatic` (primary scope, ~65% of violations)
- `apps/sparkline` (secondary scope, ~20% of violations)
- `apps/prismatic_ir_pvm` (runtime scope, ~10% of violations)
- `apps/prismatic_supervisor` (control plane, ~5% of violations)

**Infrastructure Gaps** (P1):
- Missing SCTX pre-commit hook implementation
- 3 pillar mix tasks not implemented (BURL, CDUP, SCTX)
- Pillar count documentation spans 20 (mix check.doctrines enforced) vs 24 (total doctrine, including 3NL/CZE/SCTX/FAST enforced separately)

### Production Deployment Checklist

**Phase 1: ZERO Violation Resolution** (Est. 2-3 days)
```bash
# Complete violation audit and resolution
mix zero.audit --comprehensive --output=/tmp/zero_analysis.json
mix zero.fix --batch --category=PORT_ENV_BINARY --with-regression-tests
mix zero.fix --batch --category=BARE_RAISE --with-regression-tests
mix zero.fix --manual --category=BARE_RESCUE --generate-patches
```

**Phase 2: Complete Pillar Implementation** (Est. 4-6 hours)
```bash
# Deploy missing pillar mix tasks (implementation ready)
mix gen.pillar.tasks BURL CDUP SCTX
mix check.doctrines --validate-all-pillars
```

**Phase 3: Infrastructure Deployment** (Est. 1-2 hours)
```bash
# Deploy SCTX enforcement and missing infrastructure
cp scripts/session-context-timestamp-enforcement.sh .githooks/pre-commit.d/75-session-context-timestamp-enforcement.sh
chmod +x .githooks/pre-commit.d/75-session-context-timestamp-enforcement.sh
```

**Phase 4: Production Validation** (Est. 2-3 hours)
```bash
# Final validation and deployment
mix check.doctrines --all-pillars --strict
just pre-deploy-validate
just deploy-production
just post-deploy-validate
```

### Emergency Deployment Protocol

Pro kritické bezpečnostní záplaty je k dispozici nouzový deployment override:

```bash
# EMERGENCY ONLY - bypasses ZERO doctrine for security patches
PRISMATIC_EMERGENCY_DEPLOY=1 \
ZERO_VIOLATIONS_ACKNOWLEDGED=1 \
EMERGENCY_JUSTIFICATION="Security patch CVE-2026-XXXX" \
just deploy-production
```

**⚠️ WARNING**: Emergency override obchází ZERO doctrine. Použijte pouze pro bezpečnostní záplaty s následnou plnou remediation.

### Production Monitoring & Health

**Live Production Status**:
```bash
# Production health checks
just production-status              # Current health dashboard
just smoke-test production          # Quick 4-endpoint validation  
just monitor-production --duration=1h  # Extended monitoring session
```

**Performance SLAs**:
- Page load time: <250ms (PERF pillar requirement)
- Server response: <100ms (API endpoints)
- Health check: <10ms (monitoring endpoints)
- Database queries: <50ms (complex operations)

**Rollback Procedures**:
```bash
# Emergency rollback (<5 minutes)
just production-rollback --emergency

# Graceful rollback (<15 minutes)  
just production-rollback --graceful
```

### Production Readiness History

**2026-05-30 ARCHER SUPREME Assessment**:
- ✅ 7-MR integration successfully completed (merge-mr18 branch ready)
- ✅ Security clearance: COSMIC level approved  
- ✅ Performance validation: 92/100 score with improvements
- ❌ ZERO doctrine: 5,394 violations blocking deployment
- ✅ Complete documentation and runbook creation
- ✅ Emergency procedures and rollback protocols established

**Integration Branch Details**:
- **Branch**: `merge-mr18` (67 commits ahead of origin/main)
- **MRs Consolidated**: !18, !19, !22, !23, !24, !25, !26
- **Quality**: All merge conflicts manually resolved, compilation functional
- **Testing**: Framework operational, regression tests available

---

## 🏆 Platform Status (Version 19)

**→ For complete details**: [📊 Core Platform Module](.claude/modules/core/core-platform.md)

### Key Performance Indicators

| Metric | Value | Notes |
|--------|-------|-------|
| AIAD Agents | 546 | All domains + real-time discovery |
| AIAD Commands | 233 | Verified AIAD commands |
| Umbrella Apps | 98 | Dynamic — run `mix prismatic.stats.validate` |
| Health Score | `mix health.score` | DYNAMIC (no hand-maintained values) |
| Enforcement | 8 pre-commit BLOCK + 17 CI | ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME pre-commit |
| Doctrine | 24 pillars | 9 pre-commit BLOCK + 1 pre-commit advisory + 17 CI via mix check.doctrines + CZE bash hook + 3NL architectural + FAST advisory |

### Capabilities

- **⚡ Pre-commit**: 9 blocking pillars (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME/SCTX) + 1 advisory (FAST). CZE enforced via bash hook.
- **🔧 CI**: 17 pillars enforced via `mix check.doctrines` (3NL has no module; CZE and FAST enforced separately)
- **🧪 Testing**: TACH enforcement — unit + property + integration coverage
- **📊 Truth**: Dynamic metrics via PlatformTruth (zero hardcoded values)

### Recent Milestones

- **Type System Stability** (achieved 2026-03-11) — see [Milestones](.claude/modules/core/milestones.md#type-system-stability-milestone-achieved-2026-03-11)
- **Dynamic Statistics** (completed 2026-03-13) — see [Milestones](.claude/modules/core/milestones.md#dynamic-statistics-achievement-completed-2026-03-13)
- **Browser Compatibility Pattern** (D3.js MetaMask SES) — see [Milestones](.claude/modules/core/milestones.md#browser-compatibility--extension-conflicts-d3js-metamask-pattern)

---

## 🔧 Development Essentials

**→ For complete standards**: [💻 Development Module](../../../docs/guides/development.md)
**→ For ultimate authority**: [🏛️ Ultimate Best Practices Guide](../../../docs/development/ULTIMATE_BEST_PRACTICES_GUIDE.md)

### Quick Setup & Validation

```bash
just setup              # Complete environment setup
just serve              # Development server (port 4000)
just quality            # Quality gates (MANDATORY)
just quality-ultimate   # Ultimate quality enforcement (Supreme)
just test               # Full test suite + coverage
```

### Ultimate Best Practices Validation

```bash
just validate-ultimate-best-practices           # Full validation
just validate-ultimate-best-practices --fix     # Auto-fix mode
just validate-ultimate-best-practices --strict  # Strict enforcement
just validate-ultimate-app my_app               # App-specific validation
just validate-complete-doctrine                 # All doctrine pillars
```

### Performance Standards (Absolute Limits)
- Page load: <250ms | Server render: <100ms | LiveView mount: <150ms | Health check: <10ms

**Browser compatibility (D3.js MetaMask SES pattern, fallback activation, extension matrix)** → [Milestones module](.claude/modules/core/milestones.md#browser-compatibility--extension-conflicts-d3js-metamask-pattern).

---

## 🧩 Modular Architecture Guide

**Purpose**: Hyper-efficient LLM consumption via strategic module organization
**Complete Guide**: [📋 Module README](../../../README.md)

### Three-Tier Structure

#### 🏛️ Tier 1: Core (Always Load First)

| Module | Path | Essential Information |
|--------|------|----------------------|
| **📊 Core Platform** | [.claude/modules/core/core-platform.md](.claude/modules/core/core-platform.md) | Platform statistics, achievements, current state |
| **🏁 Milestones** | [.claude/modules/core/milestones.md](.claude/modules/core/milestones.md) | Type system, dynamic stats, browser compatibility |

#### 🎯 Tier 2: Domains (Load by Task Type)

| Domain | Path | Task Focus |
|--------|------|-----------|
| **💻 Development** | [.claude/modules/domains/development/](../../../docs/guides/development.md) | Elixir/OTP standards, coding protocols |
| **⚡ Features** | [.claude/modules/domains/features/](.claude/modules/domains/features/features.md) | OSINT, Academy, API, Perimeter, DD |
| **🛡️ Security** | [.claude/modules/domains/security/](../../../docs/applications/sectors/security.md) | Color-team ops, threat analysis |
| **🤖 Agents** | [.claude/modules/domains/agents/](.claude/modules/domains/agents/) | 4 modules: coordination, specialized, infrastructure, color-team |
| **🏗️ Infrastructure** | [.claude/modules/domains/infrastructure/](.claude/modules/domains/infrastructure/) | 3 modules: architecture, deployment, integration |
| **🔄 Evolution** | [.claude/modules/domains/evolution/](.claude/modules/domains/evolution/) | 3 modules: SEADF, auto-evolution, quality |
| **🎖️ Quality** | [.claude/modules/domains/quality.md](../../../sites/promo/content/agents/quality.md) | Quality gates, enforcement, monitoring |

#### 📋 Tier 3: Reference (Lookup Tables)

| Reference | Path | Lookup Purpose |
|-----------|------|---------------|
| **Commands** | [.claude/modules/reference/commands/](.claude/modules/reference/commands/) | Core, specialized, utility commands |
| **Protocols** | [.claude/modules/reference/protocols/](.claude/modules/reference/protocols/) | Doctrine enforcement, FLLM, development, epistemic, operational |

---

## 📚 Cross-Reference System

| Resource | Purpose | Location |
|-------------|-------------|--------------|
| **[🤖 Agent Hub](../../../AGENTS.md)** | Complete agent ecosystem navigation | Root |
| **[📋 Agent Registry](.claude/AGENT_REGISTRY.md)** | Agent catalog with search (counts: `mix truth.report`) | `.claude/` |
| **[⚡ Command Registry](.claude/COMMAND_REGISTRY.md)** | AIAD commands + mix tasks (counts: `mix truth.report`) | `.claude/` |
| **[🔍 Knowledge Index](.claude/KNOWLEDGE_INDEX.md)** | 21,001+ document cross-reference | `.claude/` |
| **[📊 Architecture Graphs](.claude/graphs/)** | AIAD/Claude infrastructure visualizations | `.claude/graphs/` |
| **[🔧 Type System Guide](../../../sites/promo/content/agents/quality.md#type-system-stability-achievement)** | Comprehensive type safety architecture | Quality Policy |
| **[📋 AIAD Standard](../../../README.md)** | AI-Assisted Development protocols | `.aiad/` |
| **[📝 Session Context](.claude/session-context/)** | Complete operational history | `.claude/session-context/` |
| **[🔄 Workflows](.claude/workflows/)** | 80 workflows (45 Claude + 35 AIAD) | `.claude/workflows/` |
| **[🚀 Production Validation](.aiad/policies/production-validation-doctrine.policy.md)** | Three-phase deploy pipeline doctrine | `.aiad/policies/` |
| **[📋 Best Practices](../../../docs/development/ULTIMATE_BEST_PRACTICES_GUIDE.md)** | Rock-solid Elixir/Phoenix/LiveView guide | `docs/development/` |
| **[🎯 Issue Generation](../../../docs/development/issue-generation.md)** | RFC-grade issue body (GITL v1.3.0, 22+ sections, quality scoring) | `docs/development/` |

---

## 🎯 Getting Started

1. **🚀 Start Here**: Use `/mycelialize "mission description"` for AI-assisted orchestration (95% of tasks)
2. **📊 Platform Context**: Load [Core Platform](.claude/modules/core/core-platform.md) for current status
3. **🤖 Agent Selection**: Check [Agent Hub](../../../AGENTS.md) for specialized assistance
4. **💻 Development**: Load [Development Module](../../../docs/guides/development.md) for coding tasks
5. **⚠️ Protocols**: Review [Core Enforcement Protocols](.claude/modules/reference/protocols/core-enforcement-protocols.md) for doctrine requirements

---

## Current Status (Version 19.4)

- **Version**: 19.4.0 (FAST Pillar Implementation — Loop-Speed Invariant Doctrine — 2026-05-31)
- **Health Score**: Computed by `mix health.score` (dynamic)
- **Multi-layer validation**: Pre-commit + CI enforcement active
- **24 pillars**: Pre-commit blocks 9 pillars (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME/SCTX) + 1 advisory (FAST). CI enforces 17 pillars via `mix check.doctrines`. CZE enforced via bash hook. SCTX enforced via pre-commit hook for session-context filenames. FAST advisory monitoring via pre-commit hook.

### Evolution Commands

```bash
mix autoevolve status           # Auto-evolution status
mix autoheal.baseline           # Auto-heal baseline
mix seadf status                # SEADF framework status
mix quality.gates               # Quality gates validation
```

**For complete evolution details**: [Evolution Module](../../../sites/promo/content/glossary/evolution.md).

---

## 📞 Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis)
- [Promo Site](https://korczis.github.io/prismatic-promo) | [Developer Portal](/developers/) | [Contact](mailto:korczis@gmail.com)

---

*Built with precision. Optimized for AI consumption.*
*Version 19.4.0 | Modular Architecture | 24-Pillar Doctrine | FAST Pillar Implementation | Claude Sonnet 4 (1M context) | 2026-05-31*
