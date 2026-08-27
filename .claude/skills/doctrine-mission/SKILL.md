---
name: doctrine-mission
description: Full-repository doctrine enforcement, M5M hardening, mandatory typing, testing and documentation mission — loads the saved mission prompt template, substitutes the user's task into it, and executes the filled-in prompt as the live instructions for the current session
argument-hint: "<task description> [--requirements TEXT] [--out-of-scope TEXT] [--constraints TEXT]"
allowed-tools: Agent, Read, Grep, Glob, Bash, Write, Edit
version: 1.0.0
category: developer-experience
classification: FULL_REPOSITORY_DOCTRINE_ENFORCEMENT_MISSION
operational-authority: Principal Implementation, Verification, Architecture, Documentation and Repository-Consistency Agent
mission-type: Full-repository doctrine enforcement, M5M hardening, mandatory typing, testing, documentation, security, performance
auto-routing: architecture + refactor + qa + security-audit + perf-profile + doc + type-check + test-sprint
output: STAGED IMPLEMENTATION + DOCTRINE COMPLIANCE TABLE + TYPE SAFETY REPORT + TEST EVIDENCE + DOCUMENTATION EVIDENCE + VERIFIED/PARTIALLY VERIFIED/BLOCKED FINAL STATUS
requires-user-input: true
interactive: true
estimated-duration: hours (multi-stage; scales with the full affected surface, not a quick-fix budget)
success-metrics: Session reaches the prompt template's Section 17 final output with STATUS VERIFIED and every blocking acceptance criterion in Section 15 satisfied
quality-gates: doctrine discovery, M5M compliance matrix, mandatory typing (spec/Dialyzer), full testing layers, documentation impact scan, final review protocol (git diff clean, no stale references)
---

# Doctrine Mission Skill

> **Operační mandát**: Tento skill neprovádí analýzu sám o sobě — je to **spouštěč (loader)**, který vezme uloženou obecnou šablonu mise (`full-repo-doctrine-enforcement-mission.prompt.md`), doplní do ní konkrétní zadání uživatele a poté tuto vyplněnou šablonu spustí jako živé instrukce pro aktuální session. Jde o TĚŽKOU, vyčerpávající misi napříč celým dotčeným povrchem repozitáře — typing, testing, dokumentace, bezpečnost, výkon, doctrine compliance — určenou pro substantivní úkoly, ne pro rychlé opravy.

## Funkce

`/doctrine-mission <task description>` je prompt-substituční a exekuční mechanismus, který:

1. **Načte statickou šablonu** z `.aiad/prompts/full-repo-doctrine-enforcement-mission.prompt.md` (563 řádků, 20 sekcí)
2. **Doplní Sekci 19 (`TASK-SPECIFIC INPUT`)** čtyřmi `[INSERT ...]` placeholdery skutečným obsahem: task description (argument skillu), requirements/acceptance criteria, explicitní out-of-scope položky ("NONE" pokud žádné nejsou), a známá omezení (deployment/compatibility/data/security/deadline)
3. **Spustí vyplněný prompt jako živé instrukce** pro běžící Claude Code session — od tohoto okamžiku se agent chová přesně podle Sekcí 1–18 šablony (execution mode, doctrine enforcement, M5M, typing, testing, documentation, stepwise execution protocol, final output format)
4. **Nevytváří žádný samostatný kompilovaný nástroj** — je to substituce promptu + běh existujícího Claude Code agenta v tomto repozitáři, nic víc

Toto je jádrová funkce skillu: **mění statickou šablonu na běžící misi.** Bez `/doctrine-mission` zůstává `.aiad/prompts/full-repo-doctrine-enforcement-mission.prompt.md` jen dokumentem k ručnímu vyplnění a vložení; s tímto skillem se stává spustitelným vstupním bodem.

## MANDATORY FIRST ACTION — Prompt Loading & Substitution

Před jakoukoli implementací MUSÍ agent provést přesně tyto kroky, v tomto pořadí:

1. `Read` celý soubor `.aiad/prompts/full-repo-doctrine-enforcement-mission.prompt.md` (všech 563 řádků / 20 sekcí) — nikdy nepracovat jen z paměti nebo z tohoto SKILL.md.
2. Vzít argument skillu (`<task description>`) a jakýkoli doplňující kontext, který uživatel poskytl v prompt zprávě (requirements, out-of-scope, constraints) — pokud uživatel nedodal konkrétní out-of-scope položky, dosadit doslovně `NONE`; pokud nedodal explicitní constraints, agent je musí buď odvodit z evidence v repozitáři (RDME/RELEASE/SECURITY dokumentace) a označit je jako odvozené, nebo dosadit `NONE — no additional constraints identified`.
3. Nahradit všechny čtyři `[INSERT ...]` placeholdery v Sekci 19 skutečným textem. Nezkracovat, neshrnovat, nezjednodušovat text šablony mimo Sekci 19 — Sekce 1–18 a 20 se použijí beze změny jako závazný operační protokol.
4. Vzít takto vyplněný text (celá šablona, Sekce 1–20, s doplněnou Sekcí 19) a **spustit ho jako přímé instrukce pro pokračování této session** — ne jako popis do budoucna, ne jako plán k odsouhlasení, ale jako aktivní řídicí prompt od tohoto okamžiku.
5. Postupovat přesně podle Sekce 20 (`START COMMAND`) šablony: načíst governing repository instructions, identifikovat kanonickou definici každé aplikovatelné doktríny, zachytit git/validation baseline, zmapovat celý dotčený povrch, vytvořit fázovaný exekuční plán, okamžitě provést Stage 0 a Stage 1, a pokračovat implementací a finální validací bez zastavení u pouhých doporučení.

Tento skill sám o sobě neobsahuje duplicitní kopii oněch 20 sekcí — plný závazný text je vždy v `.aiad/prompts/full-repo-doctrine-enforcement-mission.prompt.md` a agent ho musí přečíst přímo odtud, ne rekonstruovat z tohoto souhrnu.

## ⚠️ Toto je TĚŽKÁ mise — ne rychlá oprava

`/doctrine-mission` je určen pro **substantivní, repozitář-napříč úkoly** (nová feature s plným dopadem, systematické odstranění technického dluhu, doctrine-driven refaktoring napříč aplikacemi), ne pro drobné opravy nebo jednorázové patche. Než skill vyvoláte, zvažte:

- **Doba trvání**: hodiny, ne minuty — mise prochází 7 stages (Stage 0–6: Baseline → Contract → Vertical Slice → Scope Expansion → Repository Consistency → Hardening → Final Validation), z nichž každá vyžaduje re-evaluaci dopadu.
- **Rozsah dotčených souborů**: typicky desítky až stovky souborů — zdrojový kód, testy, ExDoc dokumentace, registries, CI/CD definice, session-context, policy soubory.
- **Úplná sada gates**: `mix format --check-formatted`, `mix compile --warnings-as-errors`, plná testovací sada, `mix credo --strict`, `mix dialyzer`, `mix check.doctrines`, security scanners, ExDoc build, a repozitář-specifické validátory (`mix quality.gates.check`, `mix health.score`, `mix prismatic.stats.validate`, `mix deps.audit`, `mix sobelow`, `mix hex.audit`).
- **Vhodné pro**: kompletní implementaci nové domény/aplikace, systematické M5M/typing/testing hardening napříč apps, velké doctrine-remediation kampaně (např. ZERO bare-rescue cleanup), cross-cutting refactoring vyžadující repository-wide consistency pass.
- **NEvhodné pro**: opravu jednoho řádku, rychlý bugfix bez širšího dopadu, prozkoumání kódu bez implementace (na to použijte `/analyze`, `/investigate`, nebo `/route-align` v prompt-only režimu), nebo cokoli, kde uživatel chce jen návrh/doporučení.

Pokud si nejste jisti, zda úkol ospravedlňuje tuto váhu, zeptejte se uživatele před spuštěním — mise se nezastavuje uprostřed kvůli velikosti repozitáře ani ceně validace (viz Sekce 20 šablony), takže špatně nastavený scope znamená hodiny práce navíc.

## Usage Patterns

### Basic Mission Dispatch
```bash
/doctrine-mission "Implement full CRUD lifecycle for the Perimeter asset-discovery domain with typed contracts, tests, and ExDoc"
/doctrine-mission "Eliminate all BARE_RESCUE ZERO violations in apps/prismatic_ir_pvm with regression tests"
```

### With Explicit Requirements
```bash
/doctrine-mission "Add M5M-compliant machine contract for OSINT source ingestion" \
  --requirements "Explicit schema validation, versioned payload, positive+negative tests, ExDoc" \
  --out-of-scope "UI changes, unrelated OSINT adapters" \
  --constraints "Must remain backward-compatible with existing sources_loader.ex callers"
```

### Doctrine Remediation Campaign
```bash
/doctrine-mission "Resolve ZERO bare-rescue baseline violations in apps/prismatic (Category BARE_RESCUE)" \
  --out-of-scope "PORT_ENV_BINARY and BARE_RAISE categories (separate missions)"
```

## Operational Workflow

The workflow below mirrors the stepwise execution protocol defined in Section 14 of the prompt template (`.aiad/prompts/full-repo-doctrine-enforcement-mission.prompt.md`). This skill does not redefine it — it dispatches into it.

### Phase 0: Prompt Substitution (this skill's unique responsibility)
- Read the full prompt template
- Fill Section 19 (`TASK-SPECIFIC INPUT`) from the skill argument and any user-supplied context
- Begin executing the filled-in template as live instructions

### Phase 1: Stage 0 — Baseline (from template Section 14)
- Load governing instructions (`CLAUDE.md`, `AGENTS.md`, `.aiad/policies/**`, `.claude/modules/reference/protocols/**`)
- Capture `git status --short`, `git branch --show-current`, `git rev-parse HEAD`
- Identify authoritative doctrines applicable to the task, run initial fast gates, record pre-existing failures

### Phase 2: Stage 1 — Contract Definition
- Define intended behavior, invariants, types, error model, acceptance criteria, and tests before broad implementation

### Phase 3: Stage 2 — Smallest Complete Vertical Slice
- Implement one complete, typed, tested, documented, observable end-to-end slice — not five incomplete layers in parallel

### Phase 4: Stage 3 — Expand to Complete Affected Scope
- Incrementally cover remaining callers, failure paths, runtime integration, UI, persistence, deployment, documentation
- Re-run the full re-evaluation loop (Section 2.4 of the template) after every increment

### Phase 5: Stage 4 — Repository Consistency
- Repository-wide reference scanning; update docs, examples, registries, policies, commands, CI, runbooks, session context; remove obsolete references

### Phase 6: Stage 5 — Hardening
- Negative tests, concurrency tests, security review, performance review, observability review, release review, clean-environment checks

### Phase 7: Stage 6 — Final Validation & Required Final Output
- Run all applicable quality gates in the prescribed order
- Produce the Section 17 final output: `STATUS: VERIFIED | PARTIALLY VERIFIED | BLOCKED`, implemented changes, doctrine compliance table, type safety report, test evidence, documentation evidence, security/performance report, remaining issues, final repository state, and exactly one completion declaration

## What the Prompt Template's 20 Sections Cover (high-level index)

The full binding text lives in `.aiad/prompts/full-repo-doctrine-enforcement-mission.prompt.md` — this is a navigational index only, not a substitute for reading it.

| # | Section | What it commits the agent to |
|---|---------|-------------------------------|
| Preamble | Execution Mode | Full implementation authority; not planning-only, not review-only, not superficial cleanup |
| 1 | Primary Mission | Locate and apply all 23 canonical doctrine pillars from their authoritative sources — never inferred |
| 2 | Non-Negotiable Operating Principles | Evidence-before-claims vocabulary (`VERIFIED`/`PARTIALLY VERIFIED`/`NOT VERIFIED`/`BLOCKED`/`NOT APPLICABLE`); no fake abstractions; no bypasses; re-evaluate scope after every step |
| 3 | Required Initial Discovery | Git state capture, platform context loading, repository-native indexed discovery (`mix git_trees`, `rg`), impact map construction |
| 4 | M5M Enforcement | Build an M5M compliance matrix (requirement / source / files / implementation evidence / test evidence / doc evidence / validation command / status) |
| 5 | Mandatory Typing | `@spec`/`@type`/`@typedoc` for every changed Elixir public function; Dialyzer; typed JS/TS surfaces; schema validation for serialized formats |
| 6 | Implementation Requirements | Root-cause correction, real production behavior, OTP/supervision correctness, explicit error model, security review, measured performance, observability |
| 7 | Testing Requirements | All applicable testing layers, regression tests for every bug fix, positive+negative coverage, concurrency/determinism, real coverage (no padding) |
| 8 | Documentation Requirements | Full documentation impact scan, ExDoc for every changed public module, future-state docs, verified examples, machine-readable docs updated |
| 9 | Documentation Enforcement | Prefer extending existing validators over duplicating enforcement; documentation drift must fail CI, not just prose |
| 10 | UI and LiveView Requirements | Design-system primitives, accessibility, real backend wiring, Playwright verification — no claiming visual correctness from templates alone |
| 11 | Deployment and Release Requirements | Release/runtime/migration/rollback impact assessment where the change touches deployment |
| 12 | Dependency Hygiene | Justify every dependency change; no new dependency for functionality OTP/Elixir/Phoenix/Ecto already provide |
| 13 | Duplication Prevention | Reuse decision required before adding any new module/component/helper; no `*_v2`/`new_*`/`enhanced_*` naming escape hatches |
| 14 | Stepwise Execution Protocol | Stage 0–6 (Baseline → Contract → Vertical Slice → Scope Expansion → Repository Consistency → Hardening → Final Validation) |
| 15 | Required Acceptance Criteria | Per-domain VERIFIED checklist: architecture, M5M, types, testing, documentation, security, performance, observability, repository hygiene |
| 16 | Final Review Protocol | `git diff` line-by-line justification pass; no debug output, no stray temp scripts, no leaked secrets |
| 17 | Required Final Output | Structured final report: status, implemented changes, doctrine compliance table, type safety, test evidence, documentation evidence, security/performance, remaining issues, final repo state, completion declaration |
| 18 | Prohibited Completion Language | Bans "should work"/"production-ready"/"fully tested"/etc. without direct validation backing the claim |
| 19 | Task-Specific Input | **The four placeholders this skill fills in**: task, requirements, out-of-scope, constraints |
| 20 | Start Command | "Begin now" — no stopping at recommendations, no scope reduction because validation is expensive |

## Architecture Integration

**Functional layer**: skill `.claude/skills/doctrine-mission/` · spec `.aiad/commands/doctrine-mission.md` · prompt `.aiad/prompts/full-repo-doctrine-enforcement-mission.prompt.md` · workflow `.aiad/workflows/doctrine-mission.workflow.md`. There is no separate compiled analysis engine behind this skill — unlike a dedicated static-analysis tool, `/doctrine-mission` is a **prompt-substitution and agent-execution mechanism**: it fills Section 19 of the saved template and runs the result as the live instructions for the current Claude Code session. No `mix`/`just` CLI backs it and none is planned as part of this skill; the heavy lifting is the same general-purpose agent capability already available in this repository, directed by a very strict prompt.

### Compositional Design
```bash
# Chains with existing skills
/doctrine-mission "task" → /check "verify claims made in the final report"
/route-align /feature --goal "..." → /doctrine-mission "implement the generated execution prompt in full"
/analyze "technical debt area" → /doctrine-mission "remediate findings X, Y, Z with full doctrine compliance"
```

### Agent Coordination
- **architecture / refactor**: Stage 1–3 contract definition and vertical-slice implementation
- **qa / test-sprint**: Stage 5–6 testing layers, regression tests, coverage validation
- **security-audit**: Section 6.5 trust-boundary review, Section 15 security acceptance criteria
- **perf-profile**: Section 6.6 measured performance, Benchee/benchmark evidence
- **doc / type-check**: Section 5 typing (`@spec`/Dialyzer), Section 8 documentation impact and ExDoc

## Error Handling & Degradation

### Ambiguous or Underspecified Task Argument
- Do not fabricate requirements. Ask the user for the missing requirements/out-of-scope/constraints before filling Section 19, or explicitly mark the corresponding placeholder `NONE`/`not specified` and proceed conservatively.

### Repository Command Unavailable
- Per template Section 7.6: "Use only commands actually supported by the repository. Do not fabricate validation results when a command is unavailable." If a listed gate (e.g. `mix sobelow`) is not installed, report it as `NOT APPLICABLE` with the reason — never as passing.

### Scope Explosion Mid-Mission
- Per template Section 2.4 (re-evaluate after every step): if the impact map grows beyond the original task framing, stop, document the expanded scope, and either confirm with the user or explicitly narrow via the out-of-scope input before continuing.

### Blocking Gate Failure at Stage 6
- Per template Section 17.10: report `MISSION NOT VERIFIED` honestly. Do not mark the task complete while any required source, test, type, documentation, policy, registry, CI, release, or future-state reference remains stale.

## Output Formats

The mission's final output is defined verbatim by Section 17 of the prompt template and is not restated here in full. At minimum it must contain, in order:

1. `STATUS: VERIFIED | PARTIALLY VERIFIED | BLOCKED`
2. Implemented changes (change / files / behavior / reason)
3. Doctrine compliance table (`Doctrine | Applicability | Evidence | Validation | Status`)
4. Type safety report (specs, schema validation, Dialyzer result)
5. Test evidence (exact commands, scope, result, counts, failures)
6. Documentation evidence (files updated, ExDoc build result, example validation)
7. Security and performance report
8. Remaining issues (severity, impact, blocking/non-blocking)
9. Final repository state (branch, commit baseline, dirty files before/after)
10. Exactly one completion declaration: `MISSION VERIFIED: ...` or `MISSION NOT VERIFIED: ...`

## Quality Gates

### Doctrine Discovery (Stage 0)
- ✅ Canonical definitions of all applicable pillars located from their authoritative policy sources, not inferred from acronyms

### M5M Compliance Matrix (Section 4)
- ✅ Every M5M requirement mapped to source, files, implementation/test/doc evidence, validation command, status

### Mandatory Typing (Section 5)
- ✅ `@spec`/`@type`/`@typedoc` on every changed public Elixir function; Dialyzer run with no newly hidden warnings

### Testing Layers (Section 7)
- ✅ Regression test per bug fix; positive and negative coverage; no test disabled to pass

### Documentation Impact (Section 8)
- ✅ Repository-wide reference scan; ExDoc build clean; examples verified executable or labeled pseudocode

### Final Review Protocol (Section 16)
- ✅ `git diff` reviewed line by line; every changed file justified against a requirement, test, and doctrine

## Integration Examples

### With /check skill
```bash
/doctrine-mission "task"
# After mission completes, independently verify its VERIFIED claims
/check "verify the doctrine-mission final report claims against actual repository state"
```

### With /route-align skill
```bash
/route-align /admin/new-feature --goal "..."
# route-align produces an execution prompt; feed it as the task description
/doctrine-mission "implement the /route-align generated execution prompt for /admin/new-feature end to end"
```

### With /tech-debt skill
```bash
/tech-debt "audit apps/prismatic_ir_pvm"
# tech-debt identifies findings; doctrine-mission remediates them under full enforcement
/doctrine-mission "remediate the top 3 findings from the tech-debt audit of apps/prismatic_ir_pvm"
```

## Performance Characteristics

- **Not a fast skill.** This is the opposite performance profile from lightweight skills like `/route-align` prompt-only mode.
- **Prompt loading**: near-instant (single file read, ~560 lines)
- **Mission execution**: hours, proportional to the actual affected surface — Stage 0 through Stage 6 each involve real compilation, real test runs, real Dialyzer/Credo/doctrine gate execution, not estimation
- **Validation cost is intentional**: Section 20 of the template explicitly forbids reducing scope "merely because validation is expensive"

## Limitations & Considerations

### Current Limitations
- This skill is a **prompt-substitution and agent-execution mechanism**, not a standalone compiled analysis engine. It does not parse the repository through a dedicated static-analysis binary; it directs the current Claude Code session's existing tool access (Read/Grep/Glob/Bash/Edit/Write/Task) under a very strict operating prompt.
- There is no `mix doctrine.mission` or `just doctrine-mission` CLI, and none is planned as part of this skill — the enforcement happens through the loaded prompt's instructions to the agent, not through a separate compiled tool.
- Quality of the outcome depends on the quality of the task description and requirements supplied as arguments; a vague task argument produces a vague Section 19, which weakens the otherwise strict template.

### Future Enhancements
- Optional `--dry-run` mode that only produces the filled-in prompt for human review before execution
- Structured argument parsing for `--requirements`/`--out-of-scope`/`--constraints` beyond free-text substitution
- Machine-readable mission report output (JSON) alongside the Section 17 Markdown report

## Success Metrics

### Objective Measures
- **Completion honesty**: `MISSION VERIFIED` is only ever emitted when every blocking Section 15 acceptance criterion is `VERIFIED`
- **Doctrine coverage**: doctrine compliance table in the final report includes every applicable pillar from `CLAUDE.md`'s 24-pillar doctrine, not a subset
- **Test evidence completeness**: every reported test command includes exact scope, result, and count — no summarized "tests pass" without command evidence

### Qualitative Measures
- Reduction in follow-up cleanup passes required after a mission completes
- Consistency of doctrine enforcement across missions dispatched through this skill vs. ad hoc manual prompting
- Clarity of the final Section 17 report for a reviewer who was not present during execution

---

**Classification**: FULL_REPOSITORY_DOCTRINE_ENFORCEMENT_MISSION
**Authority Level**: Principal Implementation, Verification, Architecture, Documentation and Repository-Consistency Agent
**Integration**: Compositional with /check, /route-align, /tech-debt, /analyze, /test, /security-audit skills
**Pattern Support**: Full-repository doctrine enforcement, M5M hardening, mandatory typing, exhaustive testing, future-state documentation
**Quality Assurance**: Evidence-vocabulary-backed claims, no bypasses, no fake abstractions, stepwise re-evaluated execution, honest VERIFIED/PARTIALLY VERIFIED/BLOCKED completion status
