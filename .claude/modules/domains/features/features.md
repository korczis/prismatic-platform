# Modul Funkce (Features Module)

## 🇨🇿 Manažerské shrnutí

Modul **Features** je katalog uživatelsky viditelných funkčních domén platformy Prismatic — **OSINT toolbox**, **Academy**, **Due Diligence**, **Perimeter EASM**, **API Gateway**, **Hawkeye** visitor intelligence a další produktové subsystémy. Načítá se vždy, když uživatel pracuje na konkrétní produktové feature: rozšíření OSINT adapteru, přidání Academy lekce, úprava DD pipeline, integrace nového API endpointu nebo lokalizace.

Klíčové komponenty: **OSINT Toolbox** (128 self-registering adapterů v 7 kategoriích, LiveView UI na `/osint/toolbox`, REST API přes `PrismaticAPI`), **Academy** (20 topic modulů s ETS-based registry, interconnections a Labs integrací), **Due Diligence** (entity loading pipeline, source group management, real-time PubSub streaming, DD Cases REST API, iterativní `QuickInvestigateLive` workflow s case detail tabs), **Perimeter EASM** (NIS2/ZKB compliance scanning, security ratings, asset discovery), **API Gateway** (auto-introspecting REST na portu 4004 s OpenAPI 3.0 specs na `/api/swaggerui`), **Hawkeye** (visitor tracking, session replay, behavioral analytics).

Doplňkové features: **Quality Reports Dashboard** (real-time test/benchmark data na `/hub/quality-reports`), **i18n / Locale Switching** (Czech/English přes Gettext), **Singularity Self-Healing** (SupervisionIntrospector, RemediationRegistry, LessonsLearned), **Error Feed and Log Streaming** (ETS-based dedup s frequency analysis), **Anti-Drift Validation** (`mix prismatic.stats.validate` cross-validuje 15+ platform claims), **Glossary Term Enhanced** (SEO-optimized stránky s Chart.js vizualizacemi a cross-system integrací), **Browser Orchestration** (`prismatic_browser_orchestrator` pro automatizovanou web interakci v DD workflows), **Prefix SEO Routing** (500+ rout s Open Graph a Twitter Card meta tagy), **NLLB Doctrine** (No Link Left Behind enforcement) a **Garden Prompts Library** (149 prompts z legacy repos).

Návaznost: každá feature volá [Infrastructure](../infrastructure/infrastructure.md) backend, validuje se přes [Quality](../quality.md) gates, používá [Agents](../agents/agent-coordination.md) pro orchestraci a respektuje [Security](../security/security.md) authorization context.

## Original English content

## Platform Features

### OSINT Toolbox
- 128 self-registering OSINT adapters across 7 categories
- LiveView UI at `/osint/toolbox` with real-time search and execution
- API at `/api/v1/osint/*` via PrismaticAPI auto-discovery

### Academy (Interactive Learning)
- 20 topic modules with self-registering metaprogramming architecture
- ETS-based TopicRegistry for sub-millisecond access
- Route: `/hub/academy` with filtering, pagination, interconnections
- Labs integration for interactive code execution

### Due Diligence
- Entity loading pipeline at `/hub/dd`
- Source group management with fetch/load/full pipeline
- Real-time PubSub streaming for pipeline status
- Route: `/hub/dd/pipeline`
- DD Cases REST API at `/api/v1/dd/cases` (port 4004) + `/api/dd/cases` (port 4000)
- Iterative DD workflow at `/hub/dd/investigate` (QuickInvestigateLive)
- Case detail with tabs: overview, entities, graph, timeline

### Perimeter EASM
- External Attack Surface Management at `/perimeter`
- NIS2/ZKB compliance scanning
- Security ratings and asset discovery

### API Gateway
- Auto-introspecting REST API at port 4004
- OpenAPI 3.0 specs at `/api/swaggerui`
- Self-registering endpoints from all umbrella apps

### Hawkeye (Visitor Intelligence)
- Visitor tracking and analytics at `/hawkeye`
- Session replay and behavioral analysis

### Quality Reports Dashboard (2026-03-25)
- Real-time test results and benchmark data at `/hub/quality-reports`
- ExUnit + Benchee formatters feeding ETS store
- 363 LiveView routes benchmarked across 10 Benchee files

### i18n / Locale Switching (2026-03-25)
- Czech/English locale via LocaleController + Gettext
- LiveView LocaleHook for session-persistent locale
- Route: `/locale/:locale` (POST)

### Presales Presentation (2026-03-24)
- 15-tab interactive presentation at `/presales/presentation`
- UIDL hero enforcement policy

### Singularity Self-Healing (2026-03-24)
- SupervisionIntrospector + RemediationRegistry + LessonsLearned
- ErrorFeedLive at /admin/error-feed, SupervisionTreeLive at /admin/supervision-tree

### Error Feed and Log Streaming (2026-03-24)
- StreamLoggerBackend: All-level log capture
- PatternTracker: ETS-based error dedup with frequency analysis

### Anti-Drift Validation (2026-03-24)
- `mix prismatic.stats.validate`: Cross-validates 15+ platform claims

### Glossary Term Enhanced (2026-03-25)
- SEO-optimized at `/glossary/:slug` with Chart.js visualizations
- Cross-system integration (Academy, Labs, API)

### Browser Orchestration (2026-03-19)
- Browser orchestration subsystem for automated web interactions
- Integrated with DD investigation workflows
- App: `prismatic_browser_orchestrator`

### Prefix SEO Routing (2026-03-21)
- SocialMeta prefix routing covering 500+ routes
- Open Graph and Twitter Card meta tags
- Dynamic per-route social sharing optimization

### NLLB Doctrine - No Link Left Behind (2026-03-21)
- Policy: `.aiad/policies/nllb-no-link-left-behind.policy.md`
- Pre-commit hook: `42-nllb-enforcement`
- Validation: `scripts/validate-nllb.sh`
- Ensures all internal links in documentation resolve correctly

### Garden Prompts Library (2026-03-20)
- 149 prompts from garden legacy repositories
- Integrated into prompt library system
