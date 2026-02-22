# /quickstart - Command Specification

**Command**: `/quickstart` **Agent**: `quickstart-specialist` **Category**: intelligence
**Priority**: normal

## Description

Intelligent feature scaffolding with best practices and complete boilerplate generation

## Command Specification

`command-spec yaml command-spec: id: "quickstart" name: "/quickstart" version: "1.0.0" agent: "quickstart-specialist" invocation: prefix: "/" argument_hint: "[FEATURE-TYPE] [NAME]" model: "claude-opus-4.5" tools: [Task, Read, Write, Edit, Bash, Grep, Glob] parameters: - name: "arg1" position: 1 required: true type: "string" - name: "arg2" position: 2 required: false type: "string" metadata: category: "intelligence" priority: "normal" source: ".claude/commands/quickstart.md" migrated_at: "2025-11-13T20:33:09.347314Z" migration_tool: "strategic-command-migrator" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **quickstart-specialist** agent, which provides: - Strategic execution
capabilities - Expert domain knowledge - Coordinated multi-agent workflows - Quality-assured
deliverables

## Parameters

- **$1** (arg1): (required) - **$2** (arg2): (optional)

## Original Documentation

# 🚀 /quickstart - Feature Scaffolding Command

| Attribute | Value | |-----------|-------| | **Classification** | DEVELOPER PRODUCTIVITY | |
**Operational Authority** | Rapid Development + Best Practices | | **Mission Type** | Intelligent
Scaffolding with Agent Guidance | | **Auto-Routing** | TEMPLATE + EXPERT DISCOVERY | | **Output** |
COMPLETE BOILERPLATE + TESTS + DOCS |

Accelerate feature development 10x with intelligent scaffolding and best practices baked in.

## Mission Parameters

| Parameter | Value | |-----------|-------| | **Feature Type** | $1 (adapter, dashboard,
integration, etc.) | | **Name** | $2 (specific feature name) | | **Agent Discovery** | AUTOMATIC
(template + domain experts) | | **Scaffolding** | COMPLETE (code + tests + docs + integration) |

## Command Workflow

```
USER INPUT: /quickstart "storage-adapter Redis"
    ↓
PHASE 1: TEMPLATE DISCOVERY
    ├── Identify feature type (storage-adapter)
    ├── Find best template (ETS adapter as reference)
    ├── Discover domain experts (storage, database, caching)
    ├── Load best practices patterns
    └── Configure scaffolding parameters
    ↓
PHASE 2: STRUCTURE GENERATION
    ├── Create directory structure
    ├── Generate base module files
    ├── Add configuration templates
    ├── Create test scaffolding
    └── Generate documentation stubs
    ↓
PHASE 3: BEST PRACTICES INJECTION
    ├── Apply architectural patterns (traits, behaviors)
    ├── Add error handling boilerplate
    ├── Include telemetry/monitoring
    ├── Add validation and guards
    └── Inject performance optimizations
    ↓
PHASE 4: INTEGRATION SETUP
    ├── Update dependencies (mix.exs)
    ├── Add to supervision tree
    ├── Configure routing/endpoints
    ├── Setup test environment
    └── Generate integration guide
    ↓
PHASE 5: DELIVERY
    ├── Show file tree created
    ├── Provide next steps checklist
    ├── Generate implementation guide
    └── Offer customization options
```

## Supported Feature Types

### 1. Storage Adapters

```bash
/quickstart "storage-adapter Redis"
/quickstart "storage-adapter S3"
/quickstart "storage-adapter Cassandra"
```

**Generated**: - `apps/prismatic_storage_redis/` - `lib/adapter.ex` - Main adapter module with
traits - `lib/config.ex` - Configuration schema - `lib/connection.ex` - Connection pooling -
`test/adapter_test.exs` - Contract tests - `test/integration_test.exs` - Integration tests -
`README.md` - Usage documentation - `mix.exs` - Dependencies and config

**Includes**: - ✅ Trait implementations (Storable, Queryable, Streamable) - ✅ Connection pooling
with Poolboy - ✅ Health checks and telemetry - ✅ Contract test suite - ✅ Error handling patterns

---

### 2. LiveView Dashboards

```bash
/quickstart "liveview-dashboard Analytics"
/quickstart "liveview-dashboard Monitoring"
```

**Generated**: - `apps/prismatic_web/lib/prismatic_web/live/analytics_live.ex` -
`apps/prismatic_web/lib/prismatic_web/live/analytics_live.html.heex` -
`assets/js/analytics_hooks.js` - Chart.js hooks - `test/prismatic_web/live/analytics_live_test.exs`

**Includes**: - ✅ Flowbite UI components - ✅ Chart.js integration - ✅ Real-time updates with PubSub
- ✅ Responsive design patterns - ✅ LiveView best practices

---

### 3. OSINT Integrations

```bash
/quickstart "osint-integration Twitter"
/quickstart "osint-integration LinkedIn"
```

**Generated**: - `apps/prismatic/lib/prismatic/osint/integrations/twitter.ex` -
`lib/osint/integrations/twitter/` - `client.ex` - API client - `parser.ex` - Response parser -
`enricher.ex` - Data enrichment - `test/osint/integrations/twitter_test.exs` -
`config/osint_sources/twitter.json` - Source config

**Includes**: - ✅ API client with retry logic - ✅ Rate limiting/backpressure - ✅ Data normalization
- ✅ Privacy compliance (GDPR) - ✅ Telemetry integration

---

### 4. API Endpoints

```bash
/quickstart "api-endpoint /api/v1/search"
/quickstart "api-endpoint /api/v1/analytics"
```

**Generated**: - `lib/prismatic_web/controllers/api/v1/search_controller.ex` -
`lib/prismatic_web/views/api/v1/search_view.ex` -
`test/controllers/api/v1/search_controller_test.exs` - Router configuration snippet

**Includes**: - ✅ JSON API format - ✅ Authentication/authorization - ✅ Input validation - ✅ Error
handling - ✅ OpenAPI spec

---

### 5. Background Jobs

```bash
/quickstart "background-job DataSync"
/quickstart "background-job ReportGeneration"
```

**Generated**: - `lib/prismatic/jobs/data_sync.ex` - Oban worker - `test/jobs/data_sync_test.exs` -
Queue configuration

**Includes**: - ✅ Oban job structure - ✅ Retry configuration - ✅ Error handling - ✅ Progress
tracking - ✅ Job scheduling

---

### 6. GenServer/Agent

```bash
/quickstart "genserver CacheManager"
/quickstart "agent StateHolder"
```

**Generated**: - `lib/[app]/[name].ex` - GenServer module - Supervision tree integration - Test
suite

**Includes**: - ✅ OTP best practices - ✅ State management - ✅ Error recovery - ✅ Telemetry hooks

---

## Agent Discovery by Type

| Feature Type | Discovered Agents | Expertise | |--------------|------------------|-----------| |
storage-adapter | storage-core-architect, database-core-specialist, backend-performance-engineer |
Traits, DB patterns, performance | | liveview-dashboard | phoenix-liveview-specialist,
frontend-dashboard-specialist, ui-flowbite-specialist | LiveView, BI patterns, UI/UX | |
osint-integration | intel-osint-specialist, analytics-intelligence-commander, web-crawler-specialist
| OSINT, APIs, data enrichment | | api-endpoint | elixir-core-specialist, web-interface-supreme,
qa-review-specialist | Phoenix, REST, security | | background-job | backend-performance-engineer,
elixir-core-specialist, database-core-specialist | Oban, async, performance |

---

## Output Example

```bash
$ /quickstart "storage-adapter Redis"

🚀 Quickstart: Redis Storage Adapter

📁 Discovering template...
   ✅ Found reference: ETS adapter (apps/prismatic_storage_ets)

🤖 Discovering experts...
   ✅ storage-core-architect (trait system design)
   ✅ database-core-specialist (caching patterns)
   ✅ backend-performance-engineer (Redis optimization)
   ✅ elixir-core-specialist (OTP patterns)

📦 Generating structure...
   ✅ Created apps/prismatic_storage_redis/
   ✅ Generated lib/adapter.ex (172 LOC)
   ✅ Generated lib/config.ex (45 LOC)
   ✅ Generated lib/connection.ex (89 LOC)
   ✅ Created test/adapter_test.exs (Contract tests)
   ✅ Created test/integration_test.exs
   ✅ Generated mix.exs with dependencies
   ✅ Created README.md with usage guide

🎯 Best practices applied:
   ✅ Implements: Storable, Queryable, Streamable traits
   ✅ Connection pooling with Poolboy (pool size: 10)
   ✅ Circuit breaker for fault tolerance
   ✅ Telemetry events for monitoring
   ✅ Comprehensive error handling
   ✅ Contract test suite (23 tests)

📝 Next steps:
   1. Review generated code: apps/prismatic_storage_redis/lib/adapter.ex
   2. Customize Redis configuration in config.exs
   3. Run tests: cd apps/prismatic_storage_redis && mix test
   4. Add to supervision tree (snippet provided in README)
   5. Configure adapter in config/config.exs

🔗 Integration guide: apps/prismatic_storage_redis/README.md

✨ Scaffold complete! Ready to customize.
```

---

## Customization Options

### Interactive Mode

```bash
/quickstart "storage-adapter Redis" --interactive
```

**Prompts for**: - Pool size configuration - Connection parameters - Feature flags (enable streams?
transactions?) - Test coverage level - Documentation detail

### Template Selection

```bash
/quickstart "liveview-dashboard Analytics" --template=advanced
```

**Templates**: - `minimal` - Bare bones, maximum flexibility - `standard` - Balanced (default) -
`advanced` - Full featured, production-ready

### Expert Override

```bash
/quickstart "api-endpoint /api/search" --experts="elixir-specialist,security-expert,api-architect"
```

Manually specify expert agents for custom guidance.

---

## Best Practices Baked In

### 1. Architecture Patterns - Trait-based design for storage adapters - LiveView component
composition - Supervisor hierarchies for OTP

### 2. Error Handling - Comprehensive error types - Graceful degradation - Circuit breakers - Retry
policies

### 3. Testing - Contract tests for adapters - LiveView integration tests - Property-based tests -
Performance benchmarks

### 4. Monitoring - Telemetry events - Health checks - Performance metrics - Error tracking

### 5. Documentation - Module docs with examples - Inline code comments - README with usage guide -
Architecture diagrams

---

## Performance

- **Template Discovery**: <200ms - **Agent Selection**: <500ms - **Structure Generation**: 1-2s -
**File Writing**: <1s - **Total**: 2-4s for complete scaffold

---

## Related Commands

- `/quickstart` → `/explain` (understand the generated code) - `/quickstart` → `/code` (customize
implementation) - `/quickstart` → `/test` (add more tests) - `/quickstart` → `/doc` (enhance
documentation)

---

## Tips for Best Results

1. **Be Specific**: "storage-adapter Redis" > "Redis thing" 2. **Use Standard Types**: Stick to
known feature types for best templates 3. **Review Before Customizing**: Generated code follows best
practices 4. **Run Tests First**: Ensure scaffold works before modifications 5. **Read README**:
Integration guide has important setup steps

---

**Command Status**: ✅ Active **Version**: 1.0.0 **Last Updated**: 2025-10-02

---

**Migration Information**: - **Source**: .claude/commands/quickstart.md - **Migrated**:
2025-11-13T20:33:09.348624Z - **Tool**: Strategic Command Migrator (Wave 1) - **AIAD Version**:
1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
