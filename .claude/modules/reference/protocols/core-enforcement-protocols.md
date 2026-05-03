# Modul Core Enforcement — Hlavní vynucovací protokoly (Core Enforcement Protocols)

## 🇨🇿 Manažerské shrnutí

Tento modul je **referenční tabulkou** všech 19 doctrínových pilířů Prismatic Platform a slouží jako kanonický zdroj pravdy pro to, jak se každý pilíř validuje, jakou má závažnost a zda blokuje commit nebo je pouze advisory. Načítá se vždy, když agent potřebuje rychle ověřit konkrétní pilíř, nebo když se navrhuje nová úloha a je nutné zkontrolovat, kterým validačním bránám bude muset odpovídat.

Doctrína je rozdělena do tří kategorií podle síly vynucování. **Striktně blokující** pilíře (8 z 19, dle `mix.exs:481`) zastaví commit při jakémkoliv porušení a vyžadují okamžitou opravu před pokračováním: ZERO, SEAL, PERF, HYGIENE, NMND, TACH, DEPS, RDME. **Středně striktní** pilíře běží v CI přes `mix check.doctrines` (17 pilířů) a blokují merge, ale ne lokální commit — patří sem mj. DOCS, NWB, FLLM, OTEL, M5M, NCLB, GITL, KNOW, NLLB. **Advisory** pilíře produkují varování, ale neblokují. **Speciální vynucování**: CZE má vlastní bash hook (`.githooks/pre-commit.d/44-cze-language-check`, level 3 STRICT pro P0 cesty), 3NL nemá vůbec žádný enforcement modul a slouží jako architektonická filosofie.

Modul také dokumentuje speciální protokoly pro mimořádné situace. **NMND (No Mercy, No Doubts)** zakazuje nedokončené implementace, vyžaduje 100% test coverage pro nový/změněný kód a kategoricky zakazuje použití `--no-verify` flagu při commitu. **NWB (No Way Back)** vyžaduje, aby všechna řešení byla permanentní, bez backwards compatibility shims a bez dočasných hacků. **ARCHER SUPREME** je anti-shortcut protokol, který nastavuje 15-minutový limit pro úlohy a vyžaduje 3-vrstvé hnízdění (Task > Subtasks > Micro-tasks).

Typické scénáře použití zahrnují: rychlou validaci konkrétního pilíře skrze odpovídající `just validate-*` příkaz, audit pre-commit hook pipeline, a referenci policy souborů v `.aiad/policies/` adresáři, které poskytují detailní specifikaci každé doctríny. Modul má obousměrnou vazbu na quality modul (kde se brány spouštějí), development modul (kde se standardy aplikují) a core-platform modul (kde se prezentují výsledky validace).

---

## 19-Pillar Doctrine Reference

Every session must enforce all 19 pillars simultaneously. 17 are enforced via `mix check.doctrines` in CI. 3NL has no module and serves as architectural philosophy. CZE is enforced via bash hook (`.githooks/pre-commit.d/44-cze-language-check`).

| Pillar | Full Name | Enforcement Level | Validation Command | Policy File |
|--------|-----------|-------------------|--------------------|-------------|
| **3NL** | Three-Nested-Loops | Architectural (no module) | — | — |
| **NMND** | No Mercy, No Doubts | Pre-commit BLOCKING | `just validate-doctrine` | — |
| **NWB** | No Way Back | Architecture review | `just validate-permanent` | — |
| **FLLM** | Flowbite LLM CSS Hygiene | CI | `just validate-fllm` | — |
| **M5M** | Max 5 Minutes | Advisory | `just validate-m5m` | — |
| **NCLB** | No Claim Left Behind | CI BLOCKING | `mix nclb.validate` | `nclb-universal-enforcement.policy.md` |
| **TACH** | Total Assurance Comprehensive Hardened | Pre-commit BLOCKING | `just validate-tach` | `tach-testing-doctrine.policy.md` |
| **ZERO** | Zero Error Runtime Operations | Pre-commit BLOCKING | `just validate-zero` | `zero-runtime-error-prevention.policy.md` |
| **PERF** | Performance Engineering Runtime Fence | Pre-commit BLOCKING | `just validate-perf` | `perf-performance-enforcement.policy.md` |
| **SEAL** | Security Enforcement Absolute Lock | Pre-commit BLOCKING | `just validate-seal` | `seal-security-enforcement.policy.md` |
| **DEPS** | Dependency Engineering Protection Standard | Pre-commit BLOCKING | `just validate-deps` | `deps-dependency-hygiene.policy.md` |
| **DOCS** | Documentation Omnipresent Comprehensive Standard | CI only | `just validate-docs` | `docs-documentation-standard.policy.md` |
| **OTEL** | Observability Telemetry Enforcement Layer | CI | `just validate-otel` | `otel-observability-enforcement.policy.md` |
| **GITL** | GitLab Integration & Traceability Linkage | CI | `just validate-gitl` | `gitl-traceability-doctrine.policy.md` |
| **KNOW** | Knowledge Coverage | Advisory | `just validate-know` | — |
| **RDME** | README Required In Every App | Pre-commit BLOCKING | `just validate-rdme` | — |
| **NLLB** | No Link Left Behind | CI | `scripts/validate-nllb.sh` | — |
| **HYGIENE** | Repository Hygiene (no .DS_Store, no Apple metadata) | Pre-commit BLOCKING | `.githooks/pre-commit.d/50-apple-metadata-prevention` | — |
| **CZE** | Czech-Language Excellence | Bash hook (Level 3 STRICT for P0) | `.githooks/pre-commit.d/44-cze-language-check` | `cze-czech-language-excellence.policy.md` |

---

## Pillar Details

### 3NL (Three-Nested-Loops) — Architectural Philosophy
- L1: Logic Layer Active
- L2: Neural Layer Active
- L3: Linguistic Layer Active
- Cross-layer validation
- No enforcement module; serves as design heuristic.

### NMND (No Mercy, No Doubts) — Absolute Compliance
- Zero tolerance: no incomplete implementations, no quality violations, no untested code
- Test file coverage: changed modules MUST have corresponding test files + regression tests for bug fixes
- Zero shortcuts: NO stubs/mocks/placeholders/FIXME/TODO in `lib/` code
- Session discipline: GitLab issues + continuous commits + push to remote + `--no-verify` FORBIDDEN
- Pre-commit hooks MUST validate NMND compliance

### NWB (No Way Back) — Permanent Solution Doctrine
- Permanent architecture; no temporary hacks
- No rollback scenarios; design solutions that cannot be reverted without breaking the system
- Progressive enhancement; each change improves the system permanently
- No backwards compatibility shims; clean breaks preferred over compatibility shims
- Architecture reviews MUST validate NWB compliance

### FLLM (Flowbite LLM) — CSS Hygiene
- No inline styles (`style="..."`)
- No `<style>` tag blocks in templates
- No custom CSS class definitions in source `.css` files
- Tailwind utility classes preferred (or `@apply`)
- Pre-commit advisory + CI blocking. Does NOT verify specific Flowbite component usage.

### M5M (Max 5 Minutes) — Granular Execution
- All tasks broken into steps of ≤5 minutes
- Mandatory 1-minute break after every 5-minute step
- Real-time step completion + duration tracking
- Advisory enforcement across agents and workflows

### NCLB (No Claim Left Behind) — Evidence Validation
- Universal claim validation: every platform claim MUST be backed by verifiable evidence
- Dynamic evidence collection: real-time data from live systems, no hardcoded values
- Validation pipeline: batch claim-evidence validation in CI via `mix truth.validate` and `mix check.consistency`
- Cross-platform consistency: all docs synchronized with live evidence
- Pre-commit hooks + CI gates MUST validate all claims

### TACH (Total Assurance Comprehensive Hardened) — Testing Doctrine
- Unit tests: every `lib/*.ex` module MUST have corresponding `_test.exs` with assertions
- Property tests: pure/stateless modules (validators, parsers, encoders) MUST use ExUnitProperties
- Integration tests: cross-app modules MUST have `@tag :integration` tests
- E2E tests: LiveView/Controller changes MUST have Wallaby `@tag :e2e` tests
- Benchmarks: performance-critical code (GenServer/ETS-heavy) MUST have Benchee benchmarks
- Pre-commit hook `20-tach-enforcement` BLOCKS commits missing test coverage

### ZERO (Zero Error Runtime Operations) — Crash Prevention
- No bare `rescue _ -> ...` blocks
- No `String.to_atom/1` on untrusted input
- No unsafe `:erlang.binary_to_term/1` (must use `:safe` option)
- No `Process.sleep` in GenServer handlers
- Structured error handling required

### PERF (Performance Engineering Runtime Fence) — Performance Anti-Patterns
- No N+1 queries
- No unbounded `Repo.all`
- No sync calls in async handlers
- No `length/1` for emptiness checks (use `[] ==` or `Enum.empty?/1`)
- Efficient data structures required

### SEAL (Security Enforcement Absolute Lock) — Security
- No SQL injection (parameterized queries only)
- No hardcoded secrets (`System.get_env/1`)
- No `Code.eval_string/1` with user input
- No command injection
- OWASP compliance

### DEPS (Dependency Engineering Protection Standard) — Hygiene
- Version constraints mandatory
- No unstable git branches as deps
- Runtime/compile separation
- Override justification required

### DOCS (Documentation Omnipresent Comprehensive Standard)
- `@moduledoc` mandatory on every module
- `@doc` + `iex>` doctests mandatory on public functions
- `@spec` for public functions
- Executable documentation (NMND-aligned)

### OTEL (Observability Telemetry Enforcement Layer)
- GenServer telemetry mandatory
- Controller/LiveView logging
- Rescue block logging (no silent rescues)
- API call instrumentation

### GITL (GitLab Integration & Traceability Linkage)
- Conventional commit format validation (`feat:`/`fix:`/`refactor:`/`perf:`/`build:`/`ci:`/`style:`/`test:`/`revert:`/`docs:`/`chore:`/`session:`)
- Commit-issue linkage **STRICTLY BLOCKING under NMND (hook v3.0.0+, 2026-05-03)** — every commit MUST contain `#NNN` reference. All human-typed bypass markers (`[skip-gitl]`, `GITL:EXEMPT`, `GITL:CONTEXT_UPDATE`) and convention-prefix exemptions removed. Friction-removal: `scripts/gitl-create-issue.sh "<title>"` creates issue + copies `Refs: #NNN` to clipboard. Narrow remaining exemptions: merge commits, revert-of-merge, initial commit (no parent), authorized bot author + `GITL-Automation:` trailer. See `.aiad/policies/gitl-traceability-doctrine.policy.md` for full spec.
- Label taxonomy advisory
- Milestone tracking advisory

### KNOW (Knowledge Coverage)
- Glossary coverage for new modules (advisory)
- Academy topics advisory
- Labs exercises advisory

### RDME (README Required In Every App)
- `README.md` in every umbrella app
- Parent navigation links
- Standard structure enforced

### NLLB (No Link Left Behind)
- All internal links resolve
- Pre-commit hook enforced
- Zola content symlink validated
- Skip list: `http://`, `https://`, `mailto:`, `#anchor`, `/absolute`, `@/` (Zola content-root)
- Excluded dirs: `.aiad/agents/backups/`, `.claude/archive/`, `.claude/archives/`, `.claude/backups/`, `.claude/modernization-2025-10-30/`, session-context dirs

### HYGIENE (Repository Hygiene)
- No `.DS_Store` or Apple metadata files
- Untracked artifact prevention (e.g., backup tarballs)
- Pre-commit blocking via `.githooks/pre-commit.d/50-apple-metadata-prevention`

### CZE (Czech-Language Excellence) — Native-First Governance
- Default response language: Czech (cs-CZ) for replies, briefs, debriefs, summaries, status updates
- **Hard invariant — always English**: code identifiers, Elixir/Phoenix idioms (`defmodule`, `@moduledoc`, `@doc`, `@spec`, `iex>`), package names, log severity, conventional commit prefixes
- Bilingual governance docs: CZ headlines + rationale; EN technical body permitted
- Commit prefix preference: `docs:`/`chore:`/`session:` → CZ preferred; `feat:`/`fix:` → EN technical
- Opt-out per file: `<!-- cze-skip -->` magic comment in header
- Bypass per commit: `[skip-cze]` in commit message
- Emergency bypass: `CZE_BYPASS=1 git commit ...`
- Override: when user writes EN, mirror EN. User-supplied language directive in turn always wins.

---

## Banned Code Patterns (Enforced by ZERO + PERF + SEAL)

### ZERO — Runtime Crash Prevention

```elixir
# BANNED: String.to_atom/1 — atom table exhaustion
String.to_atom(user_input)            # ❌ NEVER
String.to_existing_atom(user_input)   # ✅ ALWAYS (or allowlist)

# BANNED: Bare rescue — swallows errors silently
rescue _ -> :error                    # ❌ NEVER
rescue e in [SpecificError] -> ...    # ✅ ALWAYS catch specific exceptions

# BANNED: Unsafe binary_to_term
:erlang.binary_to_term(data)          # ❌ NEVER
:erlang.binary_to_term(data, [:safe]) # ✅ ALWAYS use :safe

# BANNED: Process.sleep in GenServer handlers
Process.sleep(100)                    # ❌ Blocks message handling
receive do after 100 -> :ok end       # ✅ Non-blocking
```

### PERF — Performance Anti-Patterns

```elixir
# BANNED: length/1 for emptiness checks (O(n) instead of O(1))
if length(list) == 0, do: ...         # ❌ Traverses entire list
if list == [], do: ...                # ✅ O(1) pattern match
if Enum.empty?(list), do: ...         # ✅ O(1) check

# BANNED: Unbounded Repo.all without limit
Repo.all(query)                       # ❌ Can return millions of rows
Repo.all(query |> limit(1000))        # ✅ Always limit

# BANNED: N+1 queries
Enum.map(users, fn u -> Repo.get(Profile, u.id) end)   # ❌ N+1
Repo.all(from p in Profile, where: p.user_id in ^ids)  # ✅ Single query
```

### SEAL — Security Enforcement

```elixir
# BANNED: SQL injection via string interpolation
fragment("column = '#{value}'")       # ❌ SQL injection
fragment("column = ?", ^value)        # ✅ Parameterized

# BANNED: Hardcoded secrets
api_key = "***REMOVED***"       # ❌ Hardcoded secret
api_key = System.get_env("API_KEY")   # ✅ Environment variable

# BANNED: Code.eval with user input
Code.eval_string(user_code)           # ❌ Arbitrary code execution
# Use allowlisted operations          # ✅ Controlled execution
```

---

## ARCHER SUPREME Anti-Shortcut Protocol (COSMIC CLEARANCE)

- **NEVER** generate shortcuts in any form (placeholders, mocks, stubs, hardcoded values)
- 15-minute task limit; prefer 3-layer nesting, auto-split larger tasks
- **Transitive fixing**: fix shortcuts in touched code BEFORE completing primary task
- **NWB enforcement**: all ARCHER SUPREME solutions implement permanent fixes
- 3-layer nesting: Task > Subtasks > Micro-tasks

---

## Regression Test Protocol (NON-BYPASSABLE)

Every bug fix MUST include a regression test + validation report:

```
🔧 REGRESSION TEST REPORT
━━━━━━━━━━━━━━━━━━━━━━━━━
Bug Fixed: [brief description]
Test Added: [test file path and test name]
Validation: ✅ Test fails before fix, passes after fix
NMND Compliance: ✅ No shortcuts, full implementation
NWB Compliance: ✅ Permanent fix, no backwards compatibility
NCLB Compliance: ✅ All claims validated, evidence updated
CZE Compliance: ✅ Governance docs touched are bilingual or CZ-headlined
Evidence Status: ✅ Claims automatically synchronized across docs
```

---

## Commit Validation & Enforcement (Automatic Rejection)

### Pre-Commit Hook Pipeline (8 BLOCKING pillars)

```bash
# Pre-commit (grep-based, fast):
✅ ZERO: grep scan for String.to_atom in staged lib/ files — BLOCKS
✅ SEAL: grep scan for hardcoded secret patterns in staged files — BLOCKS

# Pre-commit (mix tasks):
✅ mix format --check-formatted — BLOCKS
✅ mix compile --warnings-as-errors --force — BLOCKS
✅ mix truth.validate — BLOCKS
✅ mix credo --mute-exit-status — ADVISORY
```

### CI Doctrine Validation

Runs via `mix check.doctrines` in CI pipeline; full 17-pillar doctrine enforcement (3NL has no enforcement module):

```
NMND, NWB, FLLM, M5M, NCLB, TACH, ZERO, PERF, SEAL,
DEPS, DOCS, OTEL, GITL, KNOW, RDME, NLLB, HYGIENE
```

### Automatic Rejection Criteria

- ❌ Any placeholder/stub/TODO/FIXME in `lib/` code
- ❌ Missing test file for new/changed modules
- ❌ Temporary solutions or backwards compatibility shims
- ❌ Missing regression tests for bug fixes
- ❌ Quality score below platform minimum
- ❌ Architecture violations of NWB principles
- ❌ Non-Flowbite UI/UX components or patterns
- ❌ Task steps exceeding 5-minute time limits
- ❌ NCLB unverified claims, evidence failures, cross-platform inconsistencies
- ❌ TACH violations: new/changed `lib/*.ex` without corresponding test file
- ❌ ZERO violations: bare rescue, `String.to_atom`, unsafe `binary_to_term`
- ❌ PERF violations: N+1 queries, unbounded `Repo.all`, sync in async handlers
- ❌ SEAL violations: SQL injection, hardcoded secrets, `Code.eval`, command injection
- ❌ DEPS violations: override without justification, unstable git deps, missing versions
- ❌ DOCS violations: missing `@moduledoc`, `@doc`, `@spec`, or `iex>` doctest on public functions
- ❌ OTEL violations: GenServer/Controller without telemetry, silent rescue blocks
- ❌ GITL violations: commits without conventional commit format
- ❌ RDME violations: umbrella app without `README.md` or missing parent navigation
- ❌ NLLB violations: internal links that resolve to non-existent files

### Enforcement Commands

```bash
just validate-doctrine          # Validate 19-pillar doctrine
just validate-all-doctrines     # All doctrine validations
just validate-nclb              # Comprehensive NCLB evidence
just enforce-quality            # Quality gates + doctrine
just validate-permanent         # NWB permanent architecture
just validate-fllm              # Flowbite LLM compliance
just validate-m5m               # Max 5 Minutes discipline
just validate-tach              # TACH testing doctrine
just test-tach                  # Run TACH coverage checks
just tach-audit                 # Audit TACH markers
just validate-zero              # ZERO runtime error prevention
just validate-perf              # PERF anti-patterns
just validate-seal              # SEAL security enforcement
just validate-deps              # DEPS dependency hygiene
just validate-docs              # DOCS completeness
just validate-otel              # OTEL observability
just validate-gitl              # GITL traceability
just gitl-audit                 # Audit commit-issue linkage
just validate-know              # KNOW knowledge coverage

# NCLB-specific
mix nclb                        # Show NCLB system status
mix nclb.validate               # Validate all claims
mix nclb.discover               # Discover claims from documentation
mix nclb.pipeline               # Run complete validation pipeline
mix nclb.update-docs            # Update docs with validated metrics
```

---

## Pre-Commit Hook Pipeline Details

6 hooks (numbered 22-32 in `.githooks/pre-commit.d/`) enforce:

- TACH test coverage
- ZERO runtime error prevention
- PERF performance anti-patterns
- SEAL security enforcement
- DEPS dependency hygiene
- DOCS/OTEL/GITL/KNOW completeness

Plus separate hooks:
- `44-cze-language-check` — CZE bash hook
- `50-apple-metadata-prevention` — HYGIENE

---

## Policy File Index

All doctrine policies live in `.aiad/policies/`:

- `tach-testing-doctrine.policy.md`
- `zero-runtime-error-prevention.policy.md`
- `perf-performance-enforcement.policy.md`
- `seal-security-enforcement.policy.md`
- `deps-dependency-hygiene.policy.md`
- `docs-documentation-standard.policy.md`
- `otel-observability-enforcement.policy.md`
- `gitl-traceability-doctrine.policy.md`
- `nclb-universal-enforcement.policy.md`
- `cze-czech-language-excellence.policy.md`
- `production-validation-doctrine.policy.md`
- `quality.md`
