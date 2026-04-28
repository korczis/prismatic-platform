# Modul Core Enforcement — Hlavní vynucovací protokoly (Core Enforcement Protocols)

## 🇨🇿 Manažerské shrnutí

Tento modul je **referenční tabulkou** všech 19 doctrínových pilířů Prismatic Platform a slouží jako kanonický zdroj pravdy pro to, jak se každý pilíř validuje, jakou má závažnost a zda blokuje commit nebo je pouze advisory. Načítá se vždy, když agent potřebuje rychle ověřit konkrétní pilíř, nebo když se navrhuje nová úloha a je nutné zkontrolovat, kterým validačním bránám bude muset odpovídat.

Doctrína je rozdělena do tří kategorií podle síly vynucování. **Striktně blokující** pilíře (8 z 19, dle `mix.exs:481`) zastaví commit při jakémkoliv porušení a vyžadují okamžitou opravu před pokračováním: ZERO, SEAL, PERF, HYGIENE, NMND, TACH, DEPS, RDME. **Středně striktní** pilíře běží v CI přes `mix check.doctrines` (17 pilířů) a blokují merge, ale ne lokální commit — patří sem mj. DOCS, NWB, FLLM, OTEL, M5M, NCLB, GITL, KNOW, NLLB. **Advisory** pilíře produkují varování, ale neblokují. **Speciální vynucování**: CZE má vlastní bash hook (`.githooks/pre-commit.d/44-cze-language-check`, level 3 STRICT pro P0 cesty), 3NL nemá vůbec žádný enforcement modul a slouží jako architektonická filosofie.

Modul také dokumentuje speciální protokoly pro mimořádné situace. **NMND (No Mercy, No Doubts)** zakazuje nedokončené implementace, vyžaduje 100% test coverage pro nový/změněný kód a kategoricky zakazuje použití `--no-verify` flagu při commitu. **NWB (No Way Back)** vyžaduje, aby všechna řešení byla permanentní, bez backwards compatibility shims a bez dočasných hacků. **ARCHER SUPREME** je anti-shortcut protokol, který nastavuje 15-minutový limit pro úlohy a vyžaduje 3-vrstvé hnízdění (Task > Subtasks > Micro-tasks).

Typické scénáře použití zahrnují: rychlou validaci konkrétního pilíře skrze odpovídající `just validate-*` příkaz, audit pre-commit hook pipeline (6 hooků očíslovaných 22-32), a referenci policy souborů v `.aiad/policies/` adresáři, které poskytují detailní specifikaci každé doctríny. Modul má obousměrnou vazbu na quality modul (kde se brány spouštějí), development modul (kde se standardy aplikují) a core-platform modul (kde se prezentují výsledky validace).

## Original English content

# Core Enforcement Protocols

## 19-Pillar Doctrine (ALL SESSIONS)

Every session must enforce all 19 pillars simultaneously (17 enforced via `mix check.doctrines`; 3NL has no module and serves as architectural philosophy; CZE enforced via bash hook):

| Pillar | Enforcement | Validation Command |
|--------|------------|-------------------|
| 3NL | L1+L2+L3 active | `just validate-doctrine` |
| NMND | Zero tolerance, decisive execution | Pre-commit hooks |
| NWB | Permanent solutions only | Architecture review |
| FLLM | Flowbite design system | `just validate-fllm` |
| M5M | ≤5-minute steps | `just validate-m5m` |
| NCLB | Evidence-backed claims | `mix nclb.validate` |
| TACH | Full test coverage | `just validate-tach` |
| ZERO | No runtime errors | `just validate-zero` |
| PERF | No performance anti-patterns | `just validate-perf` |
| SEAL | Security enforcement | `just validate-seal` |
| DEPS | Dependency hygiene | `just validate-deps` |
| DOCS | Documentation completeness | `just validate-docs` |
| OTEL | Observability enforcement | `just validate-otel` |
| GITL | Traceability linkage | `just validate-gitl` |
| KNOW | Knowledge coverage | `just validate-know` |
| RDME | README in every app | `just validate-rdme` |
| NLLB | No Link Left Behind | `scripts/validate-nllb.sh` |
| HYGIENE | Repository cleanliness (no .DS_Store, no Apple metadata) | `.githooks/pre-commit.d/50-apple-metadata-prevention` |
| CZE | Czech-Language Excellence (cs-CZ for human-facing docs, EN for code identifiers) | `.githooks/pre-commit.d/44-cze-language-check` |

## NMND (No Mercy, No Doubts)
- No incomplete implementations
- 100% test coverage for new/changed code
- No stubs/mocks/placeholders/FIXME/TODO in lib/
- Regression tests mandatory for every bug fix
- `--no-verify` is FORBIDDEN

## NWB (No Way Back)
- All solutions permanent, no temporary hacks
- No backwards compatibility shims
- Progressive enhancement only

## ARCHER SUPREME Anti-Shortcut
- 15-minute task limit, auto-split larger
- Fix shortcuts in touched code BEFORE primary task
- 3-layer nesting: Task > Subtasks > Micro-tasks

## Pre-Commit Hook Pipeline
6 hooks (numbered 22-32) enforce:
- TACH test coverage
- ZERO runtime error prevention
- PERF performance anti-patterns
- SEAL security enforcement
- DEPS dependency hygiene
- DOCS/OTEL/GITL/KNOW completeness

## Policy Files
All doctrine policies in `.aiad/policies/`:
- `tach-testing-doctrine.policy.md`
- `zero-runtime-error-prevention.policy.md`
- `perf-performance-enforcement.policy.md`
- `seal-security-enforcement.policy.md`
- `deps-dependency-hygiene.policy.md`
- `docs-documentation-standard.policy.md`
- `otel-observability-enforcement.policy.md`
- `gitl-traceability-doctrine.policy.md`
- `nclb-universal-enforcement.policy.md`
