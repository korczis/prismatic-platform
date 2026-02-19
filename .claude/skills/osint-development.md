# OSINT Development Skill

Patterns for developing OSINT (Open Source Intelligence) adapters and integrations on the Prismatic Platform.

## Architecture

OSINT functionality spans multiple apps:
- `prismatic_osint_core` - Core OSINT traits, protocols, and behaviors
- `prismatic_osint_czech` - Czech legal registry adapters (ARES, Justice, ISIR, etc.)
- `prismatic_osint_global` - Global OSINT adapters (Shodan, VirusTotal, Censys, etc.)
- `prismatic_osint_sanctions` - Sanctions list adapters (EU, OFAC, UN)
- `prismatic_intel` - Intelligence coordination and analysis
- `prismatic_investigation` - Investigation orchestration

## Adapter Count

- Czech: 28 adapters
- Global: 84 adapters
- Sanctions: 3 adapters
- EU: 1 adapter
- UK: 1 adapter
- US: 1 adapter
- Universal: 2 adapters
- Total: 120 OSINT tools

## Adapter Pattern

### Czech Adapters (search/2)

```elixir
defmodule PrismaticOsintCzech.Adapters.AresAdapter do
  @moduledoc "ARES (Administrative Register of Economic Subjects) adapter."

  @behaviour PrismaticOsintCore.Adapter

  @spec search(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def search(query, opts \\ []) do
    # Implementation
    {:ok, %{results: [], metadata: %{}}}
  end
end
```

### Global Adapters (run/2)

```elixir
defmodule PrismaticOsintGlobal.Adapters.ShodanAdapter do
  @moduledoc "Shodan internet device search adapter."

  @behaviour PrismaticOsintCore.Adapter

  @spec run(map(), keyword()) :: {:ok, map()} | {:error, term()}
  def run(params, opts \\ []) do
    # Implementation
    {:ok, %{results: [], metadata: %{}}}
  end
end
```

## UI Integration

OSINT Toolbox LiveView at `/osint/toolbox`:
- `apps/prismatic_web/lib/prismatic_web/live/osint/toolbox_live.ex`
- Routes: `/osint/toolbox`, `/osint/toolbox/:category`, `/osint/toolbox/:category/:tool`

## Rate Limiting

All OSINT adapters must implement rate limiting:
- Token bucket algorithm (configurable per-adapter)
- Exponential backoff for retries
- Circuit breaker pattern for resilience

## Testing OSINT Adapters

```elixir
defmodule PrismaticOsintCzech.Adapters.AresAdapterTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintCzech.Adapters.AresAdapter

  describe "search/2" do
    test "returns results for valid ICO" do
      assert {:ok, %{results: _}} = AresAdapter.search("12345678")
    end

    test "returns error for invalid input" do
      assert {:error, _} = AresAdapter.search("")
    end
  end
end
```
