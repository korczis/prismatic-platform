# AIAD Adapter Export Specification

**Version**: 1.0.0
**Status**: Implementation Ready
**Last Updated**: 2025-11-11

---

## Overview

Adapters transform AIAD runtime context into host tool-specific formats. Each adapter exports entities (agents, commands, pipelines) in a format optimized for its target tool.

**Supported Adapters**:
- ✅ **Claude Code** - `.claude/aiad-index.json` (complete)
- ⏳ **Zed** - `.zed/aiad-index.json` (in progress)
- ⏳ **Aide** - `.aide/aiad-index.json` (in progress)
- ⏳ **Generic** - `.aiad/export.json` (in progress)

---

## Adapter Interface

### Common Structure

All adapters implement a common interface:

```elixir
defmodule AIAD.Adapters.Behaviour do
  @callback export(context :: map(), plan :: map(), opts :: keyword()) ::
    {:ok, export_path :: String.t()} | {:error, term()}

  @callback export_dir() :: String.t()
  @callback export_filename() :: String.t()
  @callback format_version() :: String.t()
end
```

### Export Flow

```
Runtime Context + Merge Plan
         ↓
   Adapter.export()
         ↓
   Transform to tool format
         ↓
   Write to tool directory
         ↓
   Return export path
```

---

## Claude Code Adapter

**Export Path**: `.claude/aiad-index.json`
**Status**: ✅ Complete (implemented in bootstrap.ex)

### Format

```json
{
  "aiad_version": "1.0.0",
  "project": {
    "name": "Project Name",
    "version": "1.0.0",
    "description": "..."
  },
  "entities": {
    "agents": [
      {
        "id": "estimator.v1",
        "version": "1.0.0",
        "roles": ["estimation", "planning"],
        "capabilities": ["statistical_analysis"],
        "source": ".aiad/agents/estimator.agent.md",
        ...
      }
    ],
    "commands": [
      {
        "id": "estimate",
        "name": "/estimate",
        "agent": "estimator.v1",
        "parameters": [...],
        ...
      }
    ],
    "pipelines": [...]
  },
  "load_order": [
    {"type": "agent", "id": "estimator.v1"},
    {"type": "command", "id": "estimate"}
  ],
  "metadata": {
    "base_path": ".aiad",
    "project_name": "...",
    "loaded_at": "2025-11-11T18:00:00Z"
  },
  "generated_at": "2025-11-11T18:00:00Z"
}
```

### Usage in Claude Code

Claude Code automatically loads `.claude/aiad-index.json` on startup and makes all commands available via slash command interface.

---

## Zed Adapter

**Export Path**: `.zed/aiad-index.json`
**Status**: ⏳ In Progress

### Format

Zed format is similar to Claude but with Zed-specific extensions:

```json
{
  "aiad_version": "1.0.0",
  "zed_version": "0.1.0",
  "project": {
    "name": "Project Name",
    "version": "1.0.0"
  },
  "agents": {
    "estimator.v1": {
      "id": "estimator.v1",
      "display_name": "Estimation Agent",
      "description": "Analyzes backlog and estimates work",
      "roles": ["estimation", "planning"],
      "capabilities": ["statistical_analysis"],
      "configuration": {
        "model": "claude-sonnet-4",
        "temperature": 0.7
      },
      "source_file": ".aiad/agents/estimator.agent.md",
      "entrypoint": "pipelines/estimation.pipe.md#main"
    }
  },
  "commands": {
    "estimate": {
      "id": "estimate",
      "name": "/estimate",
      "binding": "ctrl-shift-e",
      "agent": "estimator.v1",
      "description": "Estimate work from backlog",
      "parameters": {
        "backlog_path": {
          "type": "string",
          "required": true,
          "description": "Path to backlog file"
        }
      },
      "keyboard_shortcut": "cmd+e"
    }
  },
  "pipelines": {
    "estimation": {
      "id": "estimation",
      "name": "Estimation Pipeline",
      "steps": [
        {
          "id": "parse_backlog",
          "action": "Parse backlog items",
          "agent": "estimator.v1"
        }
      ]
    }
  },
  "settings": {
    "auto_load": true,
    "priority": ["aiad", "zed", "agents"]
  },
  "metadata": {
    "exported_at": "2025-11-11T18:00:00Z",
    "aiad_base_path": ".aiad"
  }
}
```

### Zed-Specific Features

1. **Keyboard Shortcuts**: Commands can have `keyboard_shortcut` bindings
2. **Agent Configuration**: Model and temperature settings
3. **Display Names**: User-friendly names for UI
4. **Settings Object**: Zed-specific configuration

### Integration with Zed

```json
// .zed/settings.json
{
  "aiad": {
    "enabled": true,
    "auto_load": true,
    "index_file": ".zed/aiad-index.json"
  },
  "assistant": {
    "aiad_agents": true
  }
}
```

---

## Aide Adapter

**Export Path**: `.aide/aiad-index.json`
**Status**: ⏳ In Progress

### Format

Aide format emphasizes workflow integration:

```json
{
  "aiad_version": "1.0.0",
  "aide_version": "0.1.0",
  "project": {
    "name": "Project Name",
    "version": "1.0.0"
  },
  "workflows": {
    "estimation": {
      "id": "estimation",
      "name": "Backlog Estimation",
      "description": "Estimate work items from backlog",
      "trigger": {
        "command": "/estimate",
        "pattern": "estimate *"
      },
      "agent": "estimator.v1",
      "steps": [
        {
          "id": "parse",
          "action": "Parse backlog",
          "inputs": ["backlog/**/*.md"],
          "outputs": ["parsed_items"]
        },
        {
          "id": "analyze",
          "action": "Analyze complexity",
          "inputs": ["parsed_items"],
          "outputs": ["complexity_scores"]
        }
      ],
      "outputs": {
        "reports": "reports/estimate/**/*.md"
      }
    }
  },
  "agents": {
    "estimator.v1": {
      "id": "estimator.v1",
      "type": "analysis",
      "capabilities": ["estimation", "planning"],
      "context": {
        "files": [".aiad/agents/estimator.agent.md"],
        "system_prompt": "You are an estimation expert..."
      }
    }
  },
  "commands": [
    {
      "name": "/estimate",
      "workflow": "estimation",
      "description": "Estimate work from backlog"
    }
  ],
  "configuration": {
    "auto_load": true,
    "context_aware": true,
    "file_watchers": ["backlog/**/*.md"]
  },
  "metadata": {
    "exported_at": "2025-11-11T18:00:00Z",
    "source": ".aiad"
  }
}
```

### Aide-Specific Features

1. **Workflows**: First-class workflow definitions
2. **Triggers**: Pattern matching for command activation
3. **File Watchers**: React to file changes
4. **Context Awareness**: File-based context injection

### Integration with Aide

```yaml
# .aide/config.yaml
aiad:
  enabled: true
  auto_load: true
  index_file: ".aide/aiad-index.json"
  watch_mode: true

workflows:
  load_from_aiad: true
  context_depth: 3
```

---

## Generic Adapter

**Export Path**: `.aiad/export.json`
**Status**: ⏳ In Progress

### Format

Generic format for tools without specific adapters:

```json
{
  "aiad": {
    "version": "1.0.0",
    "spec_url": "https://aiad.dev/spec/1.0.0"
  },
  "project": {
    "name": "Project Name",
    "version": "1.0.0",
    "repository": "https://github.com/...",
    "description": "..."
  },
  "entities": {
    "agents": [
      {
        "id": "estimator.v1",
        "version": "1.0.0",
        "type": "agent",
        "metadata": {
          "author": "AIAD Core Team",
          "created": "2025-11-11",
          "updated": "2025-11-11"
        },
        "specification": {
          "roles": ["estimation", "planning"],
          "capabilities": ["statistical_analysis"],
          "inputs": ["backlog/**/*.md"],
          "outputs": ["reports/estimate/**/*.md"]
        },
        "source": {
          "file": ".aiad/agents/estimator.agent.md",
          "format": "markdown",
          "checksum": "sha256:abc123..."
        }
      }
    ],
    "commands": [...],
    "pipelines": [...]
  },
  "index": {
    "by_id": {
      "estimator.v1": {
        "type": "agent",
        "ref": "#/entities/agents/0"
      }
    },
    "by_role": {
      "estimation": ["estimator.v1", "planner.v1"]
    },
    "by_capability": {
      "statistical_analysis": ["estimator.v1"]
    }
  },
  "load_order": [
    "estimator.v1",
    "planner.v1",
    "estimate",
    "plan",
    "estimation"
  ],
  "statistics": {
    "total_agents": 2,
    "total_commands": 2,
    "total_pipelines": 1,
    "total_entities": 5
  },
  "metadata": {
    "base_path": ".aiad",
    "exported_at": "2025-11-11T18:00:00Z",
    "exporter_version": "1.0.0"
  }
}
```

### Generic Format Features

1. **Rich Metadata**: Complete entity information
2. **Multiple Indexes**: By ID, role, capability
3. **Checksums**: Source file integrity
4. **Statistics**: Entity counts and distributions
5. **Self-Documenting**: Includes spec URL

### Use Cases

- Custom tooling development
- CI/CD integration
- Documentation generation
- Analysis and reporting
- Third-party integrations

---

## Adapter Implementation

### Module Structure

```elixir
defmodule AIAD.Adapters.Zed do
  @behaviour AIAD.Adapters.Behaviour

  @impl true
  def export(context, plan, opts \\ []) do
    export_data = %{
      aiad_version: "1.0.0",
      zed_version: "0.1.0",
      project: context.manifest["project"] || %{},
      agents: format_agents(context, plan),
      commands: format_commands(context, plan),
      pipelines: format_pipelines(context, plan),
      settings: build_settings(context),
      metadata: build_metadata(context)
    }

    export_path = Path.join(export_dir(), export_filename())
    File.mkdir_p!(export_dir())

    case write_json(export_path, export_data) do
      :ok -> {:ok, export_path}
      error -> error
    end
  end

  @impl true
  def export_dir, do: ".zed"

  @impl true
  def export_filename, do: "aiad-index.json"

  @impl true
  def format_version, do: "0.1.0"

  # Private functions
  defp format_agents(context, plan), do: ...
  defp format_commands(context, plan), do: ...
  defp format_pipelines(context, plan), do: ...
  defp build_settings(context), do: ...
  defp build_metadata(context), do: ...
  defp write_json(path, data), do: ...
end
```

---

## Adapter Selection

### Auto-Detection

Adapters are selected based on directory presence:

```elixir
defp detect_adapters do
  [
    {AIAD.Adapters.Claude, ".claude"},
    {AIAD.Adapters.Zed, ".zed"},
    {AIAD.Adapters.Aide, ".aide"}
  ]
  |> Enum.filter(fn {_adapter, dir} -> File.dir?(dir) end)
  |> Enum.map(fn {adapter, _dir} -> adapter end)
end
```

### Configuration

```toml
# .aiad/manifest.toml
[adapters]
enabled = ["claude", "zed", "aide", "generic"]
auto_detect = true
export_all = false  # Only export for detected tools

[adapters.claude]
enabled = true
export_path = ".claude/aiad-index.json"

[adapters.zed]
enabled = true
export_path = ".zed/aiad-index.json"
include_shortcuts = true

[adapters.aide]
enabled = true
export_path = ".aide/aiad-index.json"
workflow_mode = true

[adapters.generic]
enabled = false
export_path = ".aiad/export.json"
```

---

## Multi-Adapter Export

### Bootstrap Integration

```elixir
def export_all_adapters(context, plan, opts \\ []) do
  adapters = if opts[:auto_detect] do
    detect_adapters()
  else
    configured_adapters(context)
  end

  results = Enum.map(adapters, fn adapter ->
    case adapter.export(context, plan, opts) do
      {:ok, path} ->
        log(:info, "Exported #{adapter} to #{path}")
        {:ok, adapter, path}
      {:error, reason} ->
        log(:error, "Failed to export #{adapter}: #{inspect(reason)}")
        {:error, adapter, reason}
    end
  end)

  successes = Enum.filter(results, fn {status, _, _} -> status == :ok end)
  failures = Enum.filter(results, fn {status, _, _} -> status == :error end)

  %{
    successes: successes,
    failures: failures,
    total: length(adapters),
    success_count: length(successes),
    failure_count: length(failures)
  }
end
```

---

## Performance Targets

| Adapter | Target | Maximum |
|---------|--------|---------|
| Claude | < 5ms | 10ms |
| Zed | < 5ms | 10ms |
| Aide | < 5ms | 10ms |
| Generic | < 5ms | 10ms |
| **All (parallel)** | **< 10ms** | **20ms** |

---

## Testing Requirements

### Test Cases

1. **Single Adapter Export**
   - Export to Claude format
   - Export to Zed format
   - Export to Aide format
   - Export to Generic format

2. **Multi-Adapter Export**
   - Export to all adapters
   - Verify all files created
   - Check format validity

3. **Format Validation**
   - JSON syntax valid
   - Required fields present
   - References valid

4. **Error Handling**
   - Directory doesn't exist
   - Permission denied
   - Invalid context

5. **Performance**
   - Single export < 5ms
   - Multi-export < 10ms

---

## References

- [sequence.md](../bootstrap/sequence.md) - Bootstrap sequence
- [SPEC.md](../SPEC.md) - AIAD specification
- Claude Code API documentation
- Zed Assistant API documentation
- Aide Workflow documentation

---

**Status**: Specification Complete
**Next**: Implement adapters (W6.2-W6.4)

*Last Updated: 2025-11-11*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
