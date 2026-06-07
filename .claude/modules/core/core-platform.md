# Modul jádra platformy (Core Platform Module)

## 🇨🇿 Manažerské shrnutí

Tento modul je tier-1 zdroj pravdy o aktuálním stavu Prismatic Platform — jaké statistiky, jaké klíčové úspěchy, jaký aktuální evoluční generační milník. Načítá se vždy jako první při studiu platformy a slouží jako rozcestník pro detailnější domény.

Všechna čísla v tomto modulu jsou validována dynamicky přes mix tasky (`mix truth.report`, `mix health.score`, `mix prismatic.stats.validate`). Pravidlo NCLB („no claim left behind") znamená, že nesmí existovat ručně udržovaná statistika — vše musí být počitatelné z aktuálního stavu repozitáře. Pokud se statistika v dokumentaci rozchází s realitou, pre-commit hook commit zablokuje a vyzve k synchronizaci.

Hlavní agregáty: 552 specializovaných AIAD agentů ve všech doménách (vývoj, OSINT, bezpečnost, kvalita, infrastruktura), 230 ověřených AIAD příkazů (každý má svou specifikaci v adresáři `.aiad/commands/`), 95 umbrella aplikací organizovaných podle domén, evoluční generace 18 (plná autonomie s bezpečnostními zábranami), 23 doktrínních pilířů aktivně vynucovaných na úrovni pre-commit hooků a CI gates (včetně nejnovějšího SCTX).

Modul také eviduje klíčové milníky platformy v chronologickém pořadí — typové stabilizace, eliminace hardkódovaných statistik, postupné rozšiřování doktrinální vrstvy, dokončení i18n přepínání Czech/English, dosažení 100% README pokrytí napříč aplikacemi. Tento záznam slouží jako kotva pro retrospektivu a plánování dalších fází.

## Platform Statistics (Dynamically Validated)
- **AIAD Agents**: 552 active agents (all domains + real-time discovery) | 539 archived in backups/
- **AIAD Commands**: 230 verified commands (scanned 2026-06-07)
- **Umbrella Apps**: 95 (scanned 2026-06-07, run `mix truth.report` for current .ex/.exs counts)
- **Source Files (.ex)**: 8,739 files (scanned 2026-06-07)
- **Test Files (.exs in test/)**: 6,735 files (scanned 2026-06-07)
- **Total Lines of Code**: 252,632 LOC (scanned 2026-06-07)
- **Quality Score**: Run `mix health.score` (canonical source: HealthScore.compute/0)
- **Evolution Generation**: 18 (Full Autonomy + Safety Bounded)

## Dynamic Statistics Engine
All statistics dynamically calculated via `mix stats --summary`. No hardcoded values.
- ETS-Based Registry for sub-millisecond access
- Template-based documentation auto-generation
- Continuous consistency checking via mix tasks

## Key Achievements
- Platform Statistics Refresh (2026-06-07): Full filesystem scan validation, 552 active agents confirmed, 230 commands, 95 apps, 8,739 source files, 252,632 LOC
- Type System Stability (2026-03-11): API Response Types + Glossary Types fully stabilized
- Dynamic Statistics (2026-03-13): Complete elimination of hardcoded statistics
- 15-Pillar Doctrine (2026-03-16): All doctrine pillars active with enforcement infrastructure
- NLLB Doctrine (2026-03-21): No Link Left Behind - policy, pre-commit hook, validation script
- 18-Pillar Doctrine Engine (2026-03-26): `mix check.doctrines` with RDME+NLLB+HYGIENE (18 enforceable pillars)
- i18n Complete (2026-03-25): Czech/English locale switching with Gettext + LocaleController
- Quality Reports Dashboard (2026-03-25): /hub/quality-reports with ExUnit/Benchee formatters
- 100% README Coverage (2026-03-25): All 92 apps have READMEs with parent links
- 100% LiveView Tests (2026-03-25): 428/428 routes tested (snapshot from 2026-03-25, not continuously validated)
- Benchee 363 Routes (2026-03-25): 10 benchmark files across all route categories
- Singularity Self-Healing (2026-03-24): SupervisionIntrospector + RemediationRegistry
- Error Feed (2026-03-24): Real-time at /admin/error-feed with PatternTracker
- Playwright Complete (2026-03-24): 46 specs, ~1,059 tests, 97.8% crawl
- Anti-Drift (2026-03-24): `mix prismatic.stats.validate` with 15/15 claims
- Zero Warnings (2026-03-25): Core app warnings eliminated (some cross-app warnings remain in prismatic_mcp)
- DD Cases REST API (2026-03-19): CRUD at /api/v1/dd/cases + iterative DD workflow
- Browser Orchestration (2026-03-19): prismatic_browser_orchestrator subsystem
- Prefix SEO Routing (2026-03-21): SocialMeta covers 500+ routes with OG/Twitter cards
- Garden Prompts (2026-03-20): 149 prompts integrated from legacy repositories
- 363-File Compliance Sweep (2026-03-20): Massive doctrine marker pass across codebase
- README Rewrite (2026-03-21): Accurate platform data, 300+ lines rewritten
- 37 LiveView Test Fixes (2026-03-19): Agent registry + prompt library tests repaired

## Commands
```bash
mix stats --summary           # Real-time platform overview
mix aiad.index --dry-run     # Agent/command discovery
mix stats.update_docs --force # Regenerate docs from live data
mix check.doctrines          # 18-pillar doctrine validation
mix prismatic.stats.validate # Anti-drift claim validation
```
