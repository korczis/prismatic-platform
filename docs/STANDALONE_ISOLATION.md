# STANDALONE Isolation Mode

**Purpose**: Run Prismatic Perimeter in isolation without starting other umbrella applications.

## Quick Start

```bash
# Run perimeter server only
mix perimeter.server

# Or manually with STANDALONE flag
STANDALONE=true iex -S mix phx.server
```

## What is STANDALONE Mode?

When `STANDALONE=true` is set, only the Prismatic Perimeter Web application starts. The following applications are automatically skipped:

- **Sparkline** (port 4002) - Content analysis SaaS
- **PrismaticMCP** - MCP Gateway
- **PrismaticWeb** (port 4000) - Main web interface
- **AiDriftWeb** - AI Drift web UI

## Benefits

| Metric | Full Mode | STANDALONE Mode | Improvement |
|--------|-----------|-----------------|-------------|
| Startup Time | ~8 seconds | ~1 second | 8x faster |
| Memory Usage | ~2 GB | ~300 MB | 85% reduction |
| Active Processes | ~50,000 | ~5,000 | 90% reduction |

## Usage

### Development

```bash
# Use the dedicated mix task
mix perimeter.server

# Manual startup with STANDALONE
STANDALONE=true MIX_ENV=dev mix phx.server
```

### Production

```bash
# With release
STANDALONE=true _build/prod/rel/prismatic_platform/bin/prismatic_platform start
```

### Environment Variables

The `STANDALONE` environment variable accepts the following values (case-insensitive):

- `true`
- `1`
- `yes`
- `YES`

## Debugging

```elixir
# Check which applications are running
iex> Application.started_applications() |> Enum.map(&elem(&1, 0))

# Verify isolated apps are NOT running
iex> :sparkline in Application.started_applications() |> Enum.map(&elem(&1, 0))
false  # Should be false in STANDALONE mode

# Check port availability
iex> :gen_tcp.listen(4000, [])
{:ok, #Port<0.123>}  # Port should be available (not bound)
```

## Technical Details

For comprehensive technical documentation, see:
- [STANDALONE Isolation Audit Report](./standalone-isolation-umbrella-startup-audit.md)

## Implementation

The STANDALONE isolation uses a guard clause pattern in application startup:

```elixir
def start(_type, _args) do
  if standalone_mode?() do
    Logger.warning("[AppName] Skipping - STANDALONE mode enabled")
    :ignore
  else
    do_start(_type, _args)
  end
end

def standalone_mode? do
  case System.get_env("STANDALONE") do
    nil -> false
    "" -> false
    value -> value |> String.trim() |> String.downcase() in ["true", "1", "yes"]
  end
end
```

When an application returns `:ignore` from `start/2`, the BEAM runtime:
1. Marks that application as "not started"
2. Does NOT start its supervision tree
3. Prevents dependent applications from starting

## Related Documentation

- [Perimeter Server Mix Task](../lib/mix/tasks/perimeter.server.ex)
- [Technical Audit Report](./standalone-isolation-umbrella-startup-audit.md)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
