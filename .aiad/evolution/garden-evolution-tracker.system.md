# Garden Evolution Tracking System

```yaml
system-spec:
  id: garden-evolution-tracker
  version: "1.0.0"
  name: "Garden Evolution Tracker"
  type: system
  domain: evolution_tracking
```

## Purpose

Track the evolution of the garden ecosystem over time, measuring:
- Extraction progress
- Pattern adoption
- Code reuse metrics
- Knowledge accumulation

## Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                    GARDEN EVOLUTION TRACKER                      │
├─────────────────────────────────────────────────────────────────┤
│                                                                   │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐          │
│  │   Sessions   │  │  Extractions │  │   Patterns   │          │
│  │   Tracker    │  │   Tracker    │  │   Tracker    │          │
│  └──────┬───────┘  └──────┬───────┘  └──────┬───────┘          │
│         │                 │                 │                    │
│         └────────────┬────┴────────────────┘                    │
│                      ▼                                           │
│            ┌─────────────────┐                                  │
│            │  KuzuDB Graph   │                                  │
│            │   Evolution     │                                  │
│            │     Store       │                                  │
│            └────────┬────────┘                                  │
│                     │                                            │
│                     ▼                                            │
│            ┌─────────────────┐                                  │
│            │    Evolution    │                                  │
│            │    Reports      │                                  │
│            └─────────────────┘                                  │
│                                                                   │
└─────────────────────────────────────────────────────────────────┘
```

## Data Model

### Session Evolution

```cypher
// Track each Claude Code session
CREATE NODE TABLE Session(
    id SERIAL,
    date DATE,
    description STRING,
    duration_minutes INT32,
    PRIMARY KEY(id)
);

CREATE NODE TABLE SessionAchievement(
    id SERIAL,
    achievement STRING,
    category STRING,
    impact STRING,
    PRIMARY KEY(id)
);

CREATE REL TABLE ACHIEVED(
    FROM Session TO SessionAchievement
);
```

### Extraction Evolution

```cypher
// Track extractions over time
CREATE NODE TABLE Extraction(
    id SERIAL,
    component STRING,
    source_repo STRING,
    target_app STRING,
    status STRING,
    extracted_at TIMESTAMP,
    PRIMARY KEY(id)
);

CREATE REL TABLE EXTRACTED_IN(
    FROM Extraction TO Session
);

CREATE REL TABLE EXTRACTION_USES(
    FROM Extraction TO Pattern
);
```

### Pattern Evolution

```cypher
// Track pattern adoption
CREATE NODE TABLE PatternAdoption(
    id SERIAL,
    pattern_name STRING,
    adopted_at TIMESTAMP,
    location STRING,
    variation STRING,
    PRIMARY KEY(id)
);

CREATE REL TABLE ADOPTED_IN(
    FROM PatternAdoption TO Session
);
```

## Metrics

### Extraction Metrics

```yaml
extraction_metrics:
  total_extracted: "Count of components extracted"
  extraction_velocity: "Extractions per session"
  extraction_success_rate: "Successful / Total"
  code_reuse_ratio: "Extracted LOC / New LOC"

  current_state:
    blackboard: pending
    osint_providers: pending
    kuzu_client: partial
    rust_nifs: pending
    crawler: pending
    browser_pool: pending
    prolog_engine: pending
    audit_trail: pending
```

### Pattern Metrics

```yaml
pattern_metrics:
  patterns_cataloged: 55+
  patterns_adopted: 12
  adoption_rate: "21.8%"

  top_adopted:
    - name: "GenServer"
      adoptions: 50+
    - name: "Behaviour"
      adoptions: 30+
    - name: "Supervision Tree"
      adoptions: 25+
    - name: "Pipeline"
      adoptions: 15+
```

### Repository Metrics

```yaml
repository_metrics:
  total_repositories:
    gitlab: 98
    github: 428
    total: 526

  by_tier:
    tier_1_production: 4
    tier_2_platform: 12
    tier_3_libraries: 20
    tier_4_archive: 15
    tier_5_experimental: 10
    uncategorized: 465

  languages:
    elixir: 25+
    rust: 15+
    ruby: 10+
    javascript: 40+
    c_cpp: 20+
    other: 400+
```

## Reports

### Daily Evolution Report

```markdown
# Garden Evolution Report - {DATE}

## Session Summary
- Sessions today: {count}
- Total duration: {minutes} minutes
- Achievements: {count}

## Extraction Progress
- Components extracted: {count}
- Pending extractions: {count}
- Success rate: {percentage}%

## Pattern Adoption
- New patterns adopted: {count}
- Total patterns in use: {count}

## Repository Activity
- Repos synced: {count}
- New repos discovered: {count}

## Next Steps
{recommendations}
```

### Weekly Evolution Summary

```markdown
# Garden Evolution Summary - Week {N}

## Highlights
{top_achievements}

## Extraction Velocity
{chart}

## Pattern Adoption Trend
{chart}

## Repository Growth
- GitLab: {count} (+{delta})
- GitHub: {count} (+{delta})

## Recommendations
{ai_recommendations}
```

## Implementation

### Elixir Module

```elixir
defmodule Garden.EvolutionTracker do
  @moduledoc """
  Tracks garden evolution over time.
  """

  use GenServer

  alias PrismaticStorage.Kuzudb

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  # Track session
  def track_session(session_data) do
    GenServer.cast(__MODULE__, {:track_session, session_data})
  end

  # Track extraction
  def track_extraction(extraction_data) do
    GenServer.cast(__MODULE__, {:track_extraction, extraction_data})
  end

  # Track pattern adoption
  def track_pattern(pattern_data) do
    GenServer.cast(__MODULE__, {:track_pattern, pattern_data})
  end

  # Get evolution report
  def get_report(type \\ :daily) do
    GenServer.call(__MODULE__, {:get_report, type})
  end

  @impl true
  def init(_opts) do
    {:ok, conn} = Kuzudb.connect(path: "priv/garden_evolution.db")
    {:ok, %{conn: conn}}
  end

  @impl true
  def handle_cast({:track_session, data}, state) do
    Kuzudb.execute!(state.conn, """
      CREATE (s:Session {
        date: $date,
        description: $description,
        duration_minutes: $duration
      })
    """, data)
    {:noreply, state}
  end

  @impl true
  def handle_cast({:track_extraction, data}, state) do
    Kuzudb.execute!(state.conn, """
      MATCH (s:Session {date: $session_date})
      CREATE (e:Extraction {
        component: $component,
        source_repo: $source,
        target_app: $target,
        status: $status,
        extracted_at: timestamp()
      })
      CREATE (e)-[:EXTRACTED_IN]->(s)
    """, data)
    {:noreply, state}
  end

  @impl true
  def handle_call({:get_report, :daily}, _from, state) do
    report = generate_daily_report(state.conn)
    {:reply, report, state}
  end

  defp generate_daily_report(conn) do
    today = Date.utc_today()

    %{
      date: today,
      sessions: count_sessions(conn, today),
      extractions: count_extractions(conn, today),
      patterns: count_patterns(conn, today),
      recommendations: generate_recommendations(conn)
    }
  end
end
```

### Mix Task

```elixir
defmodule Mix.Tasks.Garden.Evolution do
  @moduledoc "Garden evolution tracking commands"

  use Mix.Task

  @shortdoc "Track garden evolution"

  def run(["report"]) do
    report = Garden.EvolutionTracker.get_report(:daily)
    IO.puts(format_report(report))
  end

  def run(["sync"]) do
    Garden.EvolutionTracker.sync_from_sessions()
    IO.puts("Synced evolution data from sessions")
  end

  def run(["metrics"]) do
    metrics = Garden.EvolutionTracker.get_metrics()
    IO.inspect(metrics, label: "Garden Metrics")
  end
end
```

## Integration

### With Session Context

```yaml
session_integration:
  on_session_start:
    - Load latest evolution state
    - Display progress summary

  on_session_end:
    - Track achievements
    - Update extraction status
    - Generate recommendations

  on_extraction:
    - Log extraction event
    - Update metrics
    - Trigger pattern analysis
```

### With SEADF

```yaml
seadf_integration:
  evolution_events:
    - extraction_completed
    - pattern_adopted
    - repository_synced

  triggers:
    - Auto-suggest extractions based on velocity
    - Recommend patterns based on adoption rate
    - Alert on stale repositories
```

## Current State (2025-12-15)

```yaml
current_evolution:
  total_sessions: "100+"
  total_extractions: 0  # Pending first extraction
  patterns_cataloged: 55+
  repositories_indexed:
    gitlab: 98
    github: 428

  extraction_readiness:
    ready: 15
    partial: 3
    pending: 12

  next_milestone: "First successful extraction"
```

---

**System**: Garden Evolution Tracker
**Version**: 1.0.0
**Status**: Active

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
