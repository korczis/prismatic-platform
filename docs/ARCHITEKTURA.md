# ARCHITEKTURA - Prismatic Platform

**Version:** 2.0
**Last Updated:** 2025-10-31
**Status:** Production

## Přehled Architektury

Prismatic Platform je komplexní systém pro správu multi-agent prostředí s integrovaným LLM Runtime Layer pro koordinaci mezi uživatelskými rozhraními, MCP protokoly, Blackboard systémem a poskytovateli LLM.

---

## Runtime Layer

**Runtime Layer** představuje jádro integrace mezi uživatelskými rozhraními a LLM poskytovateli, umožňující seamless komunikaci přes Model Context Protocol (MCP) a persistentní ukládání do Blackboard systému.

### Architektura Runtime Layer

```mermaid
sequenceDiagram
    participant U as User
    participant UI as LiveView UI
    participant RA as RuntimeAdapter
    participant P as Pipeline
    participant BB as Blackboard
    participant LLM as LLM Provider
    participant KS as KnowledgeSaver
    participant RL as ReplayTimeline

    U->>UI: Send message
    UI->>RA: send_request(session_id, prompt, provider)

    Note over RA: Request validation & session management
    RA->>P: process_prompt(prompt, context_opts)

    Note over P: 7-stage pipeline processing
    P->>BB: retrieve_context(session_id)
    BB-->>P: context_data
    P->>P: template_processing({{variables}})
    P->>P: memory_retrieval(semantic_search)
    P->>P: quality_validation(readability_check)
    P-->>RA: normalized_prompt

    RA->>BB: persist_request(session_id, request_data)
    RA->>LLM: call_provider(provider, normalized_prompt)

    Note over LLM: Provider-specific processing
    LLM-->>RA: response

    RA->>BB: persist_response(session_id, response_data)
    RA->>KS: record_event(session_id, llm_response)
    RA->>UI: PubSub.broadcast(session:session_id, response)

    UI-->>U: Display response

    Note over RL: Replay capability available
    U->>RL: replay_session(session_id)
    RL->>KS: load_session(session_id)
    KS-->>RL: event_stream
    RL-->>UI: step_by_step_visualization
```

### Klíčové Komponenty Runtime Layer

#### 1. RuntimeAdapter - Ústřední Orchestrátor

**Lokace:** `apps/prismatic/lib/prismatic/llm/runtime_adapter.ex`

**Zodpovědnosti:**
- Provider dispatch (Ollama, OpenAI, Anthropic, LM Studio)
- Session management s ETS storage
- Circuit breaker pattern pro error handling
- Blackboard integrace pro persistenci
- Phoenix PubSub pro real-time UI updates
- Telemetry a performance metrics

**Klíčové API:**
```elixir
# Odeslání požadavku
RuntimeAdapter.send_request(
  session_id: "session-123",
  prompt: "Analyze this data...",
  provider: :ollama,
  temperature: 0.7
)

# Streaming požadavek
RuntimeAdapter.stream_request(opts)

# Přihlášení k real-time updates
RuntimeAdapter.subscribe_session(session_id)

# Health check
RuntimeAdapter.health_check()
```

#### 2. Pipeline - Zpracování Promptů

**Lokace:** `apps/prismatic/lib/prismatic/llm/pipeline.ex`

**7-Fázový Pipeline Process:**
1. **Input Validation** - Kontrola povinných parametrů
2. **Template Processing** - Substituce `{{variable}}` patterns
3. **Context Assembly** - Sestavení kontextu z Blackboard frames
4. **Memory Retrieval** - Sémantické vyhledávání v historii
5. **Prompt Normalization** - Provider-specifické formátování
6. **Token Management** - Odhad a truncation pro context limity
7. **Quality Validation** - Kontrola čitelnosti a koherence

**Provider-Specifické Formátování:**
```elixir
# OpenAI - Strukturovaný formát
"Context: #{context}\n\nUser Query: #{prompt}"

# Anthropic - Konverzační formát
"Human: #{context}\n\n#{prompt}\n\nAssistant:"

# Ollama - Minimální processing
prompt

# LM Studio - Default formát
"#{context}\n#{prompt}"
```

#### 3. KnowledgeSaver/Loader - Session Persistence

**KnowledgeSaver** (`apps/prismatic/lib/prismatic/knowledge_saver.ex`):
- Deterministické nahrávání session events
- JSONL event streaming pro efektivní storage
- Snapshot strategie každých 25 událostí
- Metadata tracking pro session management

**KnowledgeLoader** (`apps/prismatic/lib/prismatic/knowledge_loader.ex`):
- Replay capability s multiple módy (live, debug, fast, analysis)
- State reconstruction z event streamu
- Seek/navigation funktionalita
- Event filtering a search

**Storage Structure:**
```
priv/snapshots/YYYY/MM/DD/session_id/
├── metadata.json       # Session metadata
├── events.jsonl       # Event stream (one JSON per line)
├── snapshots/
│   ├── 00001.json     # State at event 1
│   └── 00025.json     # State at event 25
└── artifacts/         # Related files
```

#### 4. UI Bindings - LiveView Integrace

**ChatLive** (`apps/prismatic_web/lib/prismatic_web/live/chat_live.ex`):
- Real-time chat interface s streaming support
- Multi-provider selection s health indicators
- Session management a message history
- Auto-scroll a typing indicators

**ReplayTimelineLive** (`apps/prismatic_web/lib/prismatic_web/live/replay_timeline_live.ex`):
- Interaktivní session replay visualization
- Event filtering podle typu (user_message, llm_response, system_event)
- Progress tracking s visual timeline
- Export functionality (JSON, CSV, HTML)

### Integrace s Blackboard Systémem

Runtime Layer plně integruje s Blackboard pattern pro sdílené knowledge workspace:

```elixir
# Persistence request do Blackboard
Blackboard.put_frame(session_id, %{
  type: :data,
  content: %{
    prompt: normalized_prompt,
    provider: provider,
    timestamp: DateTime.utc_now(),
    metadata: %{temperature: temperature, max_tokens: max_tokens}
  }
})

# Persistence response z LLM
Blackboard.put_frame(session_id, %{
  type: :result,
  content: %{
    response: llm_response,
    confidence: confidence_score,
    latency_ms: latency,
    token_usage: token_stats
  }
})
```

### MCP (Model Context Protocol) Integrace

Runtime Layer poskytuje MCP tools pro externí systém integrace:

**Dostupné MCP Tools:**
- `runtime.send_request` - Odeslání LLM požadavku
- `runtime.get_session` - Získání session state
- `runtime.health_check` - System health assessment
- `runtime.get_stats` - Performance metrics
- `runtime.replay_session` - Session replay control

### Performance Charakteristiky

**Latency Expectations:**
- Send Request: 100-500ms (závislé na LLM provider)
- Pipeline Processing: 50-150ms
- Blackboard Persistence: 10-50ms
- UI Broadcasting: 5-25ms

**Throughput:**
- Concurrent sessions: 100+ parallel sessions
- Provider dispatch: Load balancing across multiple instances
- ETS session storage: High-performance in-memory storage

**Resource Requirements:**
- Memory: 256MB base + 50MB per active session
- CPU: Moderate pro pipeline processing, vysoké při streaming

### Circuit Breaker Pattern

Runtime Layer implementuje robust circuit breaker pattern:

```elixir
circuit_breakers: %{
  ollama: :closed,      # :closed = healthy
  openai: :closed,      # :open = failing
  anthropic: :closed,   # :half_open = recovering
  lm_studio: :closed
}

# Při circuit breaker open, provider je přeskočen
case circuit_breakers[provider] do
  :open ->
    {:error, :provider_unavailable}
  _ ->
    execute_provider_call(provider, prompt)
end
```

### Telemetry a Monitoring

Kompletní telemetry coverage pro observability:

```elixir
# Runtime events
[:prismatic_llm, :runtime_adapter, :request_sent]
[:prismatic_llm, :runtime_adapter, :response_received]
[:prismatic_llm, :runtime_adapter, :session_created]

# Pipeline events
[:prismatic_llm, :pipeline, :prompt_processed]
[:prismatic_llm, :pipeline, :context_assembled]
[:prismatic_llm, :pipeline, :template_substituted]

# Knowledge events
[:prismatic_llm, :knowledge_saver, :event_recorded]
[:prismatic_llm, :knowledge_loader, :session_loaded]
```

---

## Storage Layer

Prismatic Storage je unified, trait-based storage abstraction layer inspirovaný Rust trait systémem.

### Storage Adaptéry

```
apps/
├── prismatic_storage_core/      # Traits, protocols, behaviors
├── prismatic_storage_ets/       # In-memory adapter
├── prismatic_storage_ecto/      # PostgreSQL adapter
├── prismatic_storage_meilisearch/ # Full-text search
└── prismatic_storage_kuzudb/    # Graph database
```

### Unified API

```elixir
# Seamless API across all backends
PrismaticStorage.put(:cache, "user:123", data)
PrismaticStorage.put(:database, "user:123", data)
PrismaticStorage.get(:search, "user:*")

# Migration mezi adaptéry
PrismaticStorage.migrate(:old, :new, {:all}, batch_size: 5000)

# Streaming operations
PrismaticStorage.stream(:db, {:users, active: true})
|> Flow.from_enumerable(stages: 4)
|> Flow.into(PrismaticStorage.stream_sink(:search))
```

---

## Agent Layer

Multi-agent koordinace s 180+ specialized agents.

### Agent Hierarchie

```
Supreme Coordinators
├── /archer-supreme          # Ultimate mission authority
├── /supreme_coordinator     # Strategic coordination
└── /prismatic_supreme_commander # Platform command

Strategic/Tactical
├── /strategic_command       # High-level strategy
├── /tactical_command        # Execution coordination
└── /orchestrate            # Multi-agent workflows

Domain Specialists
├── Phoenix LiveView Agents  # UI/UX specialists
├── Database Core Agents     # Data persistence
├── Elixir Core Agents      # Language specialists
├── QA Testing Agents       # Quality assurance
└── Performance Agents      # Optimization specialists
```

### Agent Registry

Kompletní agent discovery a coordination prostřednictvím:
- [AGENT_REGISTRY.md](.claude/AGENT_REGISTRY.md) - 180+ agent specifications
- Automatic capability matching based on task requirements
- Score-based selection: Domain(40%) + Capability(30%) + Authority(15%) + Coordination(10%) + Availability(5%)

---

## Web Layer (Phoenix LiveView)

### LiveView Architecture

```
apps/prismatic_web/
├── lib/prismatic_web/
│   ├── live/
│   │   ├── chat_live.ex              # LLM Chat interface
│   │   ├── replay_timeline_live.ex   # Session replay
│   │   ├── llm_comparison_live.ex    # Multi-model comparison
│   │   ├── agent_registry_live.ex    # Agent management
│   │   └── societies_live.ex         # Agent societies
│   └── components/
│       ├── navigation.ex             # Global navigation
│       └── core_components.ex        # Reusable UI components
```

### TailwindCSS + Flowbite Standard

**Strict UI Guidelines:**
- ✅ TailwindCSS utilities + Flowbite components only
- ❌ Inline styles, custom CSS, non-Flowbite components

```html
<!-- Correct approach -->
<div class="flex items-center p-4 bg-gray-50 dark:bg-gray-800 rounded-lg shadow-sm">
  <button class="text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 rounded-lg px-5 py-2.5">
    Submit
  </button>
</div>
```

---

## Quality Assurance

### Zero-Warning Policy

**MANDATORY Requirements:**
```bash
# Všechny tyto příkazy MUSÍ projít bez warnings
mix compile --warnings-as-errors --force
MIX_ENV=test mix compile --warnings-as-errors
MIX_ENV=prod mix compile --warnings-as-errors
mix credo --strict
mix quality.gates
mix test
```

### Static Analysis Gates

**Automated quality enforcement:**
- Memory safety violations (String.to_atom)
- Timing pattern detection (Process.sleep in lib/)
- Guard function validation
- TODO management with ticket references
- Pre-commit hooks + CI/CD integration

---

## Deployment Architecture

### Production Infrastructure

**CI/CD:** GitLab CI/CD pipeline
**Hosting:** Fly.io global edge deployment
**Databases:** PostgreSQL, Redis, Meilisearch
**Container:** GitLab Container Registry

**Environments:**
- **Staging:** https://prismatic-staging.fly.dev (auto-deploy from `develop`)
- **Production:** https://prismatic-prod.fly.dev (manual deploy from `main`)

### Hot Code Swapping

Production-ready zero-downtime deployment capability:

```bash
# Hot swap planning
mix upgrade.plan --target-version=2.1.0

# Safe execution
mix upgrade.execute --with-health-checks

# Status monitoring
mix upgrade.status

# Emergency rollback
mix upgrade.rollback --to-version=2.0.5
```

---

## Context Management Protocol

### Automatic Context Loading

**MANDATORY na každém session start:**
1. Automatic load latest session context z `.claude/session-context/`
2. Display brief debrief report (předchozí session summary)
3. Platform state (quality score, warnings, test status)
4. Recommend logical next steps
5. Wait for user directive

### Context Persistence

**Session Archive Structure:**
```
.claude/session-context/
├── 2025-10-31-archer-supreme-complete-session.md
├── 2025-10-30-runtime-layer-implementation-session.md
└── session-templates/
    └── mission-completion-template.md
```

---

## MCP Auto-Loading Ecosystem

### Production-Grade MCP Integration

**14+ MCP servers automatically load on startup:**

**Priority 1-5 (Core):**
1. **prismatic-mcp** - Internal coordination, diagnostics
2. **context7** - Up-to-date documentation
3. **filesystem** - Enhanced file operations
4. **github** - Repository management
5. **postgres** - Natural language database queries

**Priority 6-14 (Extended):**
6. gitlab, 7. memory, 8. slack, 9. linear, 10. sentry, 11. puppeteer, 12. brave-search, 13. google-drive, 14. custom-tools

### MCP Health Monitoring

```bash
# Real-time MCP status
mix mcp.status --detailed

# Load specific server
mix mcp.load context7

# Health check every 30 seconds
mix mcp.health --monitor
```

---

## Development Workflow

### Multi-Instance Development

**50-75% time savings** prostřednictvím coordinated multi-instance development:

```bash
# Launch coordinated development environment
./scripts/dev/launch-multi-claude.sh

# MCP coordinator health check
./scripts/dev/mcp-coordinator-helper.sh health

# Parallel agent coordination
./scripts/dev/agent-sync-helper.sh sync-all
```

### Standard Development

```bash
# Compile and test individual apps
cd apps/prismatic_storage_core && mix test
cd apps/prismatic_storage_ets && mix test
cd apps/prismatic_storage && mix test

# Full platform verification
mix clean && mix compile --warnings-as-errors --force && mix test
```

---

## Future Roadmap

### Q4 2025 - Mycelial Architecture

**Transformation k protocol-based routing:**
- Week 1-2: Mycelial protocol implementation
- Week 3-4: Agent communication overhaul
- Week 5-6: UI layer integration
- Week 7-8: Performance optimization a production deployment

### Planned Extensions

**Storage Adaptéry:** Redis, S3, Neo4j, Elasticsearch, ClickHouse, ScyllaDB
**Agent Capabilities:** Advanced reasoning, multi-modal processing, autonomous learning
**UI Enhancements:** 3D visualization, voice interface, mobile applications

---

**Document Version:** 2.0
**Maintained By:** Prismatic Platform Team
**License:** Proprietary

---

## Odkazy na Implementaci

### Runtime Layer
- **RuntimeAdapter**: [`runtime_adapter.ex`](../apps/prismatic/lib/prismatic/llm/runtime_adapter.ex)
- **Pipeline**: [`pipeline.ex`](../apps/prismatic/lib/prismatic/llm/pipeline.ex)
- **KnowledgeSaver**: [`knowledge_saver.ex`](../apps/prismatic/lib/prismatic/knowledge_saver.ex)
- **KnowledgeLoader**: [`knowledge_loader.ex`](../apps/prismatic/lib/prismatic/knowledge_loader.ex)
- **ChatLive**: [`chat_live.ex`](../apps/prismatic_web/lib/prismatic_web/live/chat_live.ex)
- **ReplayTimelineLive**: [`replay_timeline_live.ex`](../apps/prismatic_web/lib/prismatic_web/live/replay_timeline_live.ex)

### Core Platform
- **Blackboard**: [`blackboard.ex`](../apps/prismatic/lib/prismatic/blackboard.ex)
- **Agent Registry**: [AGENT_REGISTRY.md](../.claude/AGENT_REGISTRY.md)
- **Command Registry**: [COMMAND_REGISTRY.md](../.claude/COMMAND_REGISTRY.md)
- **Knowledge Index**: [KNOWLEDGE_INDEX.md](../.claude/KNOWLEDGE_INDEX.md)

### Testing
- **RuntimeAdapter Tests**: [`runtime_adapter_test.exs`](../apps/prismatic/test/prismatic/llm/runtime_adapter_test.exs)
- **Pipeline Tests**: [`pipeline_test.exs`](../apps/prismatic/test/prismatic/llm/pipeline_test.exs)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
