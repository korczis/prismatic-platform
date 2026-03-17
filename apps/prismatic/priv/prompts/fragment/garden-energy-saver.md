+++
title = "Garden Energy Saver Fragment"
description = "**Version**: 1.0.0 **Purpose**: Quick reference to save time and energy **Last Updated**: 2025-12-15"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "reusable", "garden-energy-saver"]
source = "aiad/fragments"
source_file = ".aiad/fragments/garden-energy-saver.frag.md"
provider = "any"
variables = []
complexity = "intermediate"
stability = "stable"
token_estimate = 525
use_cases = ["Composable prompt building", "Integration with other prompts"]
related_prompts = []
output_type = "text"
output_properties = {"response": "string"}
date_created = "2026-03-17"
date_updated = "2026-03-17"
+++

# Garden Energy Saver Fragment

**Version**: 1.0.0 **Purpose**: Quick reference to save time and energy **Last Updated**: 2025-12-15

## Fragment Specification

`fragment-spec yaml id: "garden-energy-saver" version: "1.0.0" type: "quick_reference" inject_into: ["prompts", "agents"] purpose: "time_saving"`

## Don't Reinvent - Check Garden First

### Before Building, Check:

| Feature | Garden Location | Time Saved | |---------|-----------------|------------| | OSINT
Provider | `sig/providers/` | ~4h per provider | | Browser Automation | `browser-scout/` | ~1 day |
| Graph Database | `kuzu-ex/` | ~2 days | | LLM Middleware | `prismatic/llm/middleware/` | ~1 day |
| Broadway Pipeline | `v6/pipeline.ex` | ~4h | | Task DAG | `job-processor/` | ~4h | | Multi-level
Cache | `platform/cache/` | ~1 day | | Rust NIF | `v6/native/` | ~2 days |

## Quick Commands

```bash
# "Does this exist?"
/garden-search "keyword"

# "Show me how it's done"
/garden-explore "topic" --depth=deep

# "Give me the best version"
/garden-analyze patterns --filter="topic"

# "Extract and use"
/garden-extract component --from=repo --to=app

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Pattern Quick Reference

### GenServer - **Basic**: `garden/hydra/lib/hydra/worker.ex` - **FSM**:
`garden/sig/lib/sig/state_machine.ex` - **Pool**: `garden/browser-scout/lib/browser_scout/pool.ex`

### Phoenix LiveView - **Forms**: `garden/sig/lib/sig_web/live/entity_form_live.ex` - **Streams**: `garden/sig/lib/sig_web/live/list_live.ex`

### Data Pipelines - **Broadway**: `garden/v6/lib/v6/pipeline.ex` - **Flow**:
`garden/v6/lib/v6/flow_processor.ex` - **Oban**: `garden/sig/lib/sig/jobs/`

### External APIs - **HTTP Client**: `garden/simple_geocoder/lib/` - **Caching**: `garden/platform/apps/insighter/lib/insighter/cache/`

## Files With Most Patterns

| File | Patterns | Worth Reading | |------|----------|---------------| |
`sig/lib/sig/blackboard/blackboard.ex` | GenServer, PubSub, State | ⭐⭐⭐⭐⭐ | |
`sig/lib/sig/providers/behaviour.ex` | Behaviour, Contract | ⭐⭐⭐⭐⭐ | | `kuzu-ex/lib/kuzu/dsl.ex` |
DSL, Macros | ⭐⭐⭐⭐ | | `v6/native/v6_nif/src/lib.rs` | Rust NIF | ⭐⭐⭐⭐ | | `platform/cache/cache.ex`
| Nebulex, Multi-level | ⭐⭐⭐⭐ |

## Repository Priority Order

When searching, check in this order:

1. **sig** - Most comprehensive, production-ready 2. **prismatic** - Clean AI patterns 3.
**kuzu-ex** - Graph patterns 4. **v6** - Performance patterns 5. **prismatic-legacy** - Historical
depth (1,302 files)

## One-Liner Searches

```bash
# Find all GenServers
grep -r "use GenServer" garden/*/lib --include="*.ex" | head -20

# Find all behaviours
grep -r "@behaviour" garden/*/lib --include="*.ex" | head -20

# Find all LiveViews
grep -r "use.*LiveView" garden/*/lib --include="*.ex" | head -20

# Find Rust NIFs
find garden -name "*.rs" -path "*/native/*"
```

---

**Fragment ID**: garden-energy-saver **Purpose**: Save time, check garden first

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
