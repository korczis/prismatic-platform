# ADR-0012: Due Diligence MVP Architecture

**Status:** Accepted
**Date:** 2025-10-04
**Decision Makers:** Product, Engineering
**Tags:** `architecture`, `mvp`, `due-diligence`, `monetization`

## Context

The Prismatic platform has comprehensive multi-agent orchestration, blackboard pattern, LiveView infrastructure, and chat/slash command system. We need to create the fastest path to a monetizable "Due Diligence as a Service" product without introducing new external dependencies or rebuilding existing infrastructure.

**Business Driver:** €1,500 Quick Scan service validated through REDACTED case study (5h work, €300/hr effective rate, 85% margin).

**Technical Constraints:**
- Must reuse existing: chat system, societies/agents, blackboard, PubSub, LiveView, OpenAPI
- No new external API dependencies in MVP
- Must maintain system stability (existing tests green, navigation intact)
- Must be demo-ready in minimal development time

## Problem

How do we expose Due Diligence investigation capabilities as:
1. User-facing slash command (`/investigate`)
2. Real-time LiveView UI showing investigation progress
3. REST API for programmatic access
4. PDF-ready report generation

...without rebuilding the platform or adding complexity?

## Decision

### Architecture: Thin Orchestration Layer

Build a minimal Due Diligence layer that orchestrates existing capabilities:

```
┌─────────────────────────────────────────────────────────────┐
│                    Entry Points                              │
├──────────────────┬──────────────────┬───────────────────────┤
│ Slash Command    │ LiveView UI      │ REST API              │
│ /investigate     │ /dd/:id          │ POST /api/investigations │
└────────┬─────────┴────────┬─────────┴────────┬──────────────┘
         │                  │                  │
         └──────────────────┼──────────────────┘
                            ▼
              ┌─────────────────────────────┐
              │  DueDiligenceSociety        │
              │  (orchestrator)             │
              └─────────────┬───────────────┘
                            │
              ┌─────────────┴───────────────┐
              │         Providers           │
              ├─────────────────────────────┤
              │ - StubBasicProfile          │
              │ - (future: ARES, Justice.cz)│
              └─────────────┬───────────────┘
                            │
                            ▼
              ┌─────────────────────────────┐
              │      Blackboard             │
              │  {:dd_finding, id, finding} │
              │  {:dd_summary, id, summary} │
              └─────────────┬───────────────┘
                            │
                            ▼
              ┌─────────────────────────────┐
              │  LiveView Stream (UI)       │
              │  + API Response (JSON)      │
              └─────────────────────────────┘
```

### Hot Path Sequence

```
1. User: /investigate "REDACTED s.r.o."
   │
2. InvestigateCommand.execute(%{subject: "REDACTED s.r.o."})
   │
3. DueDiligenceSociety.start(subject)
   │
   ├─ Validate subject
   ├─ Generate investigation_id (UUID)
   ├─ Spawn provider tasks (parallel)
   │
4. Each Provider.run(subject, state)
   │
   ├─ Return {:ok, [Finding.t]}
   │
5. Society publishes to Blackboard:
   │
   ├─ {:dd_finding, investigation_id, finding}
   │
6. LiveView subscribes to investigation_id events:
   │
   ├─ Streams findings into UI
   ├─ Updates summary block
   │
7. On completion: {:dd_summary, investigation_id, summary}
   │
8. UI shows final report + PDF download option
```

### Data Contracts

#### Core Types

```elixir
@type investigation_id :: binary()  # UUID v4

@type subject :: %{
  name: String.t(),
  ico: String.t() | nil,  # Czech business ID
  country: String.t() | nil,
  type: :company | :person | :unknown
} | String.t()  # MVP allows string subject

@type risk_level :: :low | :medium | :high | :critical
@type confidence :: float()  # 0.0 - 1.0
```

#### Finding Struct

```elixir
defmodule Prismatic.OSINT.Finding do
  @enforce_keys [:id, :title, :category, :risk_level, :confidence]
  defstruct [
    :id,                    # UUID
    :title,                 # "Ownership Complexity"
    :snippet,               # Brief description
    :category,              # :identity | :legal | :financial | :reputation | :technical
    :source_type,           # :registry | :news | :social | :tech_analysis
    :source_ref,            # URL or reference
    :risk_level,            # :low | :medium | :high | :critical
    :confidence,            # 0.0 - 1.0
    :metadata,              # map() - provider-specific
    :inserted_at           # DateTime.t()
  ]
end
```

#### Summary Struct

```elixir
defmodule Prismatic.OSINT.Summary do
  @enforce_keys [:investigation_id, :subject, :recommendation]
  defstruct [
    :investigation_id,
    :subject,
    :recommendation,        # :go | :no_go | :conditional_go
    :overall_risk,          # :low | :medium | :high | :critical
    :confidence,            # 0.0 - 1.0
    :findings_count,
    :critical_flags,        # [Finding.t()]
    :providers_used,        # [atom()]
    :started_at,
    :completed_at,
    :duration_seconds
  ]
end
```

### Component Responsibilities

#### 1. DueDiligenceSociety (Orchestrator)

**Location:** `apps/prismatic/lib/prismatic/agents/societies/due_diligence_society.ex`

**Responsibilities:**
- Validate and normalize subject input
- Generate investigation_id
- Spawn provider tasks (parallel execution)
- Aggregate findings into summary
- Publish events to Blackboard
- Handle provider failures gracefully
- Emit telemetry events

**API:**
```elixir
@spec start(subject()) :: {:ok, investigation_id()} | {:error, term()}
@spec providers() :: [module()]
@spec get_status(investigation_id()) :: {:ok, Summary.t()} | {:error, :not_found}
```

**State Management:** GenServer holding active investigations map.

#### 2. Provider Behavior

**Location:** `apps/prismatic/lib/prismatic/osint/provider.ex`

**Callbacks:**
```elixir
@callback init(opts :: keyword()) :: {:ok, state :: term()}
@callback run(subject(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
@callback name() :: atom()
```

**MVP Implementations:**
- `StubBasicProfile` - Synthetic data generator (no network)
- Future: `AresProvider`, `JusticeCzProvider`, `GoogleNewsProvider`

#### 3. LiveView UI

**Location:** `apps/prismatic_web/lib/prismatic_web/live/due_diligence_live.ex`

**Modes:**
- `:index` - List recent investigations (paginated)
- `:show` - Stream findings in real-time for specific investigation_id

**Stream Pattern:**
```elixir
# mount/3
Phoenix.PubSub.subscribe(Prismatic.PubSub, "investigation:#{id}")

# handle_info/2
def handle_info({:dd_finding, ^id, finding}, socket) do
  {:noreply, stream_insert(socket, :findings, finding)}
end

def handle_info({:dd_summary, ^id, summary}, socket) do
  {:noreply, assign(socket, :summary, summary)}
end
```

**Components:**
- `ReportCardComponent` - Renders individual Finding
- Standard Flowbite styling (no custom JS)

#### 4. REST API

**Endpoints:**
- `POST /api/investigations` - Start new investigation
- `GET /api/investigations/:id` - Get status + findings

**Controller:** `InvestigationsController`
**OpenAPI Spec:** `apps/prismatic_web/lib/prismatic_web/openapi/due_diligence.ex`

#### 5. Slash Command

**Location:** `apps/prismatic/lib/prismatic/commands/investigate_command.ex`

**Integration:** Existing chat/command registry

**Behavior:**
```
User: /investigate REDACTED s.r.o.
Bot:  Investigation started: /dd/550e8400-e29b-41d4-a716-446655440000
      Providers: StubBasicProfile
      ETA: ~1 minute
```

### Non-Requirements (MVP Scope)

**Explicitly Out of Scope:**
- ❌ External API integrations (ARES, Justice.cz, Google) - MVP uses stub
- ❌ PDF generation - Markdown report sufficient for MVP
- ❌ Payment/billing integration - Manual invoicing
- ❌ Multi-tenant isolation - Single workspace MVP
- ❌ Advanced query DSL - Simple subject string/map only
- ❌ Historical data warehouse - In-memory storage sufficient
- ❌ Machine learning risk scoring - Rule-based MVP

**Future Enhancements (Post-MVP):**
- Real Czech registry providers (ARES, Justice.cz)
- PDF export via Pandoc
- Scheduled/recurring investigations
- Email notifications
- Webhook callbacks
- Advanced filtering/search UI

### Technology Stack (Zero New Dependencies)

**Existing Infrastructure Reused:**
- Phoenix LiveView 0.20+ (streaming)
- Phoenix PubSub (event distribution)
- Existing Blackboard pattern
- Existing Society/Agent framework
- OpenApiSpex (API docs)
- Tailwind + Flowbite (UI)

**New Code (All Internal):**
- ~200 LOC: DueDiligenceSociety
- ~100 LOC: Provider behavior + StubBasicProfile
- ~150 LOC: DueDiligenceLive
- ~50 LOC: ReportCardComponent
- ~80 LOC: InvestigationsController
- ~60 LOC: InvestigateCommand
- ~100 LOC: Tests

**Total Estimate:** ~740 LOC, 0 new dependencies

## Consequences

### Positive

✅ **Fast Time to Market:** Reuses 90% of existing platform
✅ **Zero External Dependencies:** No API keys, rate limits, or vendor lock-in in MVP
✅ **Real-Time UX:** LiveView streaming provides excellent user experience
✅ **API-First:** REST endpoints enable programmatic access from day 1
✅ **Testable:** Stub provider allows deterministic testing
✅ **Extensible:** Provider behavior enables gradual real integration
✅ **Production-Ready:** Builds on battle-tested Prismatic infrastructure

### Negative

⚠️ **Stub Data Limitation:** MVP cannot produce real due diligence reports (mitigated: clear "DEMO MODE" labeling)
⚠️ **No Persistence:** In-memory storage loses data on restart (mitigated: low priority for MVP demo)
⚠️ **Single Provider:** Limited demo value (mitigated: designed for easy provider addition)

### Risks

| Risk | Impact | Probability | Mitigation |
|------|--------|-------------|------------|
| Breaking existing navigation | High | Medium | Follow strict navigation rules, manual testing |
| Performance with many findings | Medium | Low | Limit findings per investigation (max 100) |
| Blackboard event ordering | Medium | Low | Include timestamps, sort on client |
| Memory leak from subscriptions | Medium | Medium | Proper cleanup in terminate/2 |

### Migration Path

**Phase 1 (MVP - This ADR):**
- Stub provider only
- In-memory storage
- Manual demo workflow

**Phase 2 (Real Integration - Week 2):**
- Add AresProvider (Czech business registry)
- Add JusticeCzProvider (commercial register)
- Persist investigations to Ecto (optional)

**Phase 3 (Production - Week 3-4):**
- Add GoogleNewsProvider
- PDF export
- Payment integration
- Multi-investigation workflows

## Decision Rationale

**Why thin orchestration vs. heavyweight system?**
- Fastest path to demo
- Validates product hypothesis before heavy investment
- Easier to pivot if market feedback differs

**Why stub provider in MVP?**
- No external API dependencies = no failure modes
- Deterministic testing
- Fast development cycle
- Real providers added incrementally

**Why Blackboard + PubSub vs. direct DB polling?**
- Real-time UX without polling overhead
- Existing pattern in codebase
- Decouples providers from UI

**Why no PDF in MVP?**
- Markdown report sufficient for initial demos
- PDF generation adds complexity (Pandoc setup, styling)
- Can be added in 1-2 hours post-MVP if needed

## References

- [REDACTED Case Study Report](../reports/REDACTED-ma-quick-scan-2025-10-04.md)
- [M&A Quick Scan Business Model](../development/README_QUICK_SCAN.md)
- [Existing Society Pattern](../apps/prismatic/lib/prismatic/societies/)
- [Blackboard Pattern](../apps/prismatic/lib/prismatic/blackboard/)
- [Phoenix LiveView Streams](https://hexdocs.pm/phoenix_live_view/Phoenix.LiveView.html#stream/4)

## Approval

**Approved By:** [Automated - follows established patterns]
**Implementation Start:** 2025-10-04
**Target Completion:** 2025-10-06 (2 days)

---

**Next Steps:**
1. Create router entries (`router.ex`)
2. Implement DueDiligenceSociety (`due_diligence_society.ex`)
3. Create Provider behavior + StubBasicProfile
4. Build LiveView UI
5. Add slash command handler
6. Wire up REST API
7. Write tests
8. Update documentation

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
