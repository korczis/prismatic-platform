+++
title = "Garden Search Patterns Fragment"
description = "Common search patterns for exploring garden repositories efficiently."
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "reusable", "garden-search-patterns"]
source = "aiad/fragments"
source_file = ".aiad/fragments/garden-search-patterns.frag.md"
provider = "any"
variables = []
complexity = "intermediate"
stability = "stable"
token_estimate = 423
use_cases = ["Composable prompt building", "Integration with other prompts"]
related_prompts = []
output_type = "text"
output_properties = {"response": "string"}
date_created = "2026-03-17"
date_updated = "2026-03-17"
+++

# Garden Search Patterns Fragment

Common search patterns for exploring garden repositories efficiently.

## Fragment Specification

`fragment-spec yaml id: "garden-search-patterns" version: "1.0.0" type: "patterns" inject_into: ["commands", "prompts"]`

## Elixir Patterns

### GenServer

```bash
/garden-search "use GenServer" --type=ex
/garden-search "def handle_call" --type=ex
/garden-search "def handle_cast" --type=ex
/garden-search "def handle_info" --type=ex
/garden-search "GenServer.call" --type=ex

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

### Phoenix

```bash
/garden-search "use Phoenix.Controller" --type=ex
/garden-search "use Phoenix.LiveView" --type=ex
/garden-search "use Phoenix.Component" --type=ex
/garden-search "plug :authenticate" --type=ex
/garden-search "live_session" --type=ex
```

### Ecto

```bash
/garden-search "use Ecto.Schema" --type=ex
/garden-search "Ecto.Changeset" --type=ex
/garden-search "Ecto.Query" --type=ex
/garden-search "Ecto.Multi" --type=ex
/garden-search "has_many\\|has_one\\|belongs_to" --regex --type=ex
```

### Supervision

```bash
/garden-search "use Supervisor" --type=ex
/garden-search "DynamicSupervisor" --type=ex
/garden-search "children = \\[" --regex --type=ex
/garden-search "one_for_one\\|one_for_all\\|rest_for_one" --regex --type=ex
```

### Testing

```bash
/garden-search "use ExUnit.Case" --type=exs
/garden-search "describe.*do" --regex --type=exs
/garden-search "setup.*do" --regex --type=exs
/garden-search "assert.*==" --regex --type=exs
/garden-search "refute" --type=exs
```

## Configuration Patterns

### Mix Dependencies

```bash
/garden-search "defp deps" --type=ex
/garden-search "{:phoenix" --type=ex
/garden-search "{:ecto" --type=ex
/garden-search "{:oban" --type=ex
```

### Config

```bash
/garden-search "config :app" --type=ex
/garden-search "config_env" --type=ex
/garden-search "System.get_env" --type=ex
/garden-search "runtime.exs" --type=ex
```

## Architecture Patterns

### API Design

```bash
/garden-search "plug :accepts" --type=ex
/garden-search "render(conn" --type=ex
/garden-search "json(conn" --type=ex
/garden-search "@openapi" --type=ex
```

### Background Jobs

```bash
/garden-search "use Oban.Worker" --type=ex
/garden-search "Oban.insert" --type=ex
/garden-search "perform.*args" --regex --type=ex
```

### PubSub

```bash
/garden-search "Phoenix.PubSub" --type=ex
/garden-search "broadcast" --type=ex
/garden-search "subscribe" --type=ex
```

## Error Handling Patterns

```bash
/garden-search "{:ok," --type=ex
/garden-search "{:error," --type=ex
/garden-search "with.*<-" --regex --type=ex
/garden-search "case.*do" --regex --type=ex
/garden-search "rescue" --type=ex
```

## Documentation Patterns

```bash
/garden-search "@doc" --type=ex
/garden-search "@moduledoc" --type=ex
/garden-search "@spec" --type=ex
/garden-search "@type" --type=ex
```

## Usage

Include in search-related prompts:

```markdown
{{include:garden-search-patterns#genserver}}
```

---

**Fragment ID**: garden-search-patterns **Version**: 1.0.0 **Last Updated**: 2025-12-15

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
