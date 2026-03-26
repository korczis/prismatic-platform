# Core Enforcement Protocols

## 18-Pillar Doctrine (ALL SESSIONS)

Every session must enforce all 18 pillars simultaneously (17 implemented, 3NL has no enforcement module):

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
