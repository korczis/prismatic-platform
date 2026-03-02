# `/pattern` - Garden Pattern Lookup Command

## Command Specification

`command-spec yaml id: "pattern" name: "/pattern" version: "1.0.0" trigger: "/pattern" handler: "ai_pattern_lookup" category: "development" ai_optimized: true description: "Quick pattern lookup from garden knowledge base"`

---

## Overview

The `/pattern` command provides instant access to the garden pattern library for AI assistants and
developers. It enables quick pattern discovery, template retrieval, and component extraction.

## Syntax

```bash
/pattern [action] [query]

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Actions

| Action | Description | Example | |--------|-------------|---------| | `find` | Find patterns by
task | `/pattern find "worker pool"` | | `show` | Show pattern template | `/pattern show
genserver_pooled` | | `list` | List all patterns | `/pattern list` | | `category` | List patterns in
category | `/pattern category phoenix` | | `component` | Show extractable component | `/pattern
component blackboard` | | `extract` | Generate extraction plan | `/pattern extract blackboard
prismatic_agents` |

---

## Usage Examples

### Find Pattern by Task

```bash
/pattern find "state machine"
```

**Response**:

```
Found patterns for "state machine":

1. genserver_state_machine (Medium complexity)
   - Finite state machine with explicit transitions
   - Source: garden/sig
   - Use when: Workflow with defined states, state validation

Template preview:
defmodule MyApp.StateMachine do
  use GenServer
  @states [:idle, :running, :paused, :completed]
  ...
```

### Show Pattern Template

```bash
/pattern show liveview_streams
```

**Response**:

```
Pattern: liveview_streams
Category: Phoenix/LiveView
Complexity: Medium
Source: garden/sig

Use when:
- Large lists
- Dynamic list updates
- Memory-efficient rendering

Avoid when:
- Small static lists
- No dynamic updates

Template:
defmodule MyAppWeb.ItemListLive do
  use MyAppWeb, :live_view

  def mount(_params, _session, socket) do
    {:ok, stream(socket, :items, Items.list_all())}
  end
  ...
```

### List All Categories

```bash
/pattern list
```

**Response**:

```
Garden Pattern Library (55+ patterns)

Categories:
- genserver (4): Basic, State Machine, Registry, Pooled
- phoenix (3): Forms, Streams, PubSub
- data_processing (3): Broadway, Flow, Task DAG
- behaviour (2): Provider, Middleware
- error_handling (2): With Clause, Result Tuple
- graph_database (2): Kuzu Client, Graph DSL
- browser_automation (2): Browser Pool, Page Context
- rust_nifs (2): Basic NIF, Async NIF
- ecto (2): Soft Delete, Multi-Tenant
- testing (2): Contract, Property
- caching (1): Multi-Level
- api_clients (1): Geocoder
- typescript (1): Chrome Messaging

Use '/pattern category <name>' for details
```

### Show Extractable Component

```bash
/pattern component browser_pool
```

**Response**:

```
Component: Browser Pool
Source: garden/browser-scout
Target: apps/prismatic_crawlers
Complexity: Low
Status: Ready for extraction

Files to extract:
- lib/browser_scout/pool.ex → lib/prismatic_crawlers/browser_pool.ex

Namespace transformation:
- BrowserScout.Pool → Prismatic.Crawlers.BrowserPool

Dependencies: playwright (optional)

Full template available at:
.aiad/fragments/AI-COMPONENT-CATALOG.frag.md#browser-pool
```

### Generate Extraction Plan

```bash
/pattern extract blackboard prismatic_agents
```

**Response**:

```
Extraction Plan: Blackboard System

Source: garden/sig/lib/sig/blackboard.ex
Target: apps/prismatic_agents/lib/prismatic_agents/blackboard.ex

Steps:
1. Create target directory if needed
2. Copy and transform:
   - Sig.Blackboard → Prismatic.Agents.Blackboard
3. Update supervision tree in:
   - apps/prismatic_agents/lib/prismatic_agents/application.ex
4. Add tests:
   - apps/prismatic_agents/test/prismatic_agents/blackboard_test.exs
5. Verify:
   - mix compile --warnings-as-errors
   - mix test apps/prismatic_agents

Shall I proceed with extraction? (y/n)
```

---

## Pattern Quick Reference

### By Task

| Task | Pattern ID | |------|------------| | Store process state | `genserver_basic` | | State
machine | `genserver_state_machine` | | Dynamic processes | `genserver_registry` | | Resource pool |
`genserver_pooled` | | Form validation | `liveview_form` | | Efficient lists | `liveview_streams` |
| Real-time updates | `pubsub_broadcast` | | Data pipeline | `broadway_pipeline` | | Parallel
processing | `flow_pipeline` | | Task dependencies | `task_dag` | | Plugin system |
`behaviour_provider` | | Middleware chain | `behaviour_middleware` |

### By Complexity

**Low**: - genserver_basic - liveview_form - pubsub_broadcast - behaviour_middleware -
error_with_clause - error_result_tuple - browser_page_context - api_geocoder

**Medium**: - genserver_state_machine - genserver_registry - genserver_pooled - liveview_streams -
broadway_pipeline - flow_pipeline - task_dag - behaviour_provider - graph_kuzu_client - browser_pool
- cache_multi_level - test_contract - ts_chrome_messaging

**High**: - ecto_multi_tenant - rust_nif_basic - rust_nif_async - test_property

---

## Integration with Other Commands

| Command | Integration | |---------|-------------| | `/code` | Auto-suggests patterns for
implementation | | `/refactor` | Suggests pattern-based improvements | | `/garden-extract` |
Executes component extraction | | `/gardener` | Full garden orchestration |

---

## AI Assistant Instructions

When using this command:

1. **Pattern Discovery**: - Use `/pattern find "task description"` to find relevant patterns - Check
use_when/avoid_when criteria

2. **Template Retrieval**: - Use `/pattern show <pattern_id>` for full template - Copy and adapt
namespace

3. **Component Extraction**: - Use `/pattern component <name>` for extraction details - Use
`/pattern extract` for full extraction plan

4. **Reference Files**: - `.aiad/knowledge/AI-PATTERN-INDEX.yaml` - Machine-readable index -
`.aiad/fragments/AI-QUICK-PATTERNS.frag.md` - Quick templates -
`.aiad/fragments/AI-COMPONENT-CATALOG.frag.md` - Ready components -
`.aiad/prompts/pattern-reuse.prompt.md` - Usage guide

---

## Related Commands

- [`/garden-explore`](garden-explore.cmd.md) - Deep exploration -
[`/garden-extract`](garden-extract.cmd.md) - Component extraction - [`/gardener`](gardener.cmd.md) -
Full garden orchestration - [`/code`](code.cmd.md) - Code generation

---

**Command Type**: Development Assistance **Agent**: AI Pattern Lookup **Authority**: Read-only
(pattern retrieval) **Execution Time**: < 1 second **Updated**: 2025-12-15

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
