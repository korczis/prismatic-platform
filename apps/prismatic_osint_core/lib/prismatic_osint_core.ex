defmodule PrismaticOsintCore do
  @moduledoc """
  Core OSINT investigation infrastructure for the Prismatic Platform.

  This application provides the foundational components for OSINT (Open Source Intelligence)
  investigations, including behaviors, schemas, and infrastructure services.

  ## Purpose

  This application provides:

  - **Core behavior definitions** that all OSINT providers and sources must implement
  - **Schema specifications** for investigation findings and results
  - **Infrastructure services** like rate limiting, circuit breakers, and telemetry
  - **Investigation orchestration** for coordinating multi-source intelligence gathering

  ## Architecture

  ### Key Components

  #### 1. Behaviours System

  The core behaviour definitions that providers and sources implement:

  - `PrismaticOsintCore.Behaviours.Provider` - OSINT provider interface
  - `PrismaticOsintCore.Behaviours.Source` - Intelligence source interface
  - `PrismaticOsintCore.Behaviours.Client` - API client interface (planned)

  #### 2. Schemas

  Type-safe data structures for intelligence data:

  - `PrismaticOsintCore.Schemas.Finding` - Individual intelligence findings
  - `PrismaticOsintCore.Schemas.SourceResult` - Source query results (planned)

  #### 3. Infrastructure

  Shared infrastructure services:

  - `PrismaticOsintCore.Infrastructure.RateLimiter` - Token bucket rate limiting
  - `PrismaticOsintCore.Infrastructure.CircuitBreaker` - Fault tolerance (planned)
  - `PrismaticOsintCore.Infrastructure.Telemetry` - Metrics and monitoring (planned)

  #### 4. Investigation

  Investigation orchestration and coordination:

  - `PrismaticOsintCore.Investigation.Orchestrator` - Multi-source coordination (planned)
  - `PrismaticOsintCore.Investigation.Supervisor` - OTP supervision (planned)

  ## Dependencies

  - **Elixir**: 1.17+
  - **OTP**: 25+
  - **Ecto**: For schemas and changesets
  - **Phoenix.PubSub**: For event broadcasting
  - **Telemetry**: For metrics and monitoring

  ## Usage Examples

  ### Using Behaviors

  ```elixir
  defmodule MyApp.Providers.CustomProvider do
    @behaviour PrismaticOsintCore.Behaviours.Provider

    alias PrismaticOsintCore.Schemas.Finding

    @impl true
    def init(opts) do
      {:ok, %{api_key: Keyword.fetch!(opts, :api_key)}}
    end

    @impl true
    def run(subject, state) do
      findings = [
        Finding.new(
          title: "Data Found",
          category: :identity,
          risk_level: :low,
          confidence: 0.95
        )
      ]
      {:ok, findings}
    end

    @impl true
    def name, do: :custom_provider
  end
  ```

  ### Using Rate Limiter

  ```elixir
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  case RateLimiter.check_rate_limit("my_api") do
    :ok ->
      make_api_call()
    {:error, :rate_limited} ->
      {:error, :rate_limited}
  end
  ```

  ## Testing

  ### Contract Testing

  The core provides contract tests that all providers and sources must pass.

  ## Performance Characteristics

  - **Zero runtime overhead** for behavior dispatch (compile-time resolution)
  - **Minimal memory footprint** (no runtime behavior objects)
  - **Efficient protocol dispatch** using Elixir's native protocol system

  ## Links

  - **[Main Project Documentation](../../CLAUDE.md)** - Overall project architecture
  - **[OSINT Sources Documentation](../prismatic_osint_sources/CLAUDE.md)** - Source adapters

  ## Alpha Squad - Day 1 Deliverable

  This module was created as part of the ALPHA SQUAD Day 1 mission to establish
  the core OSINT investigation infrastructure for the Prismatic Platform.
  """

  @doc """
  Returns the version of the OSINT Core application.
  """
  @spec version() :: String.t()
  def version do
    Application.spec(:prismatic_osint_core, :vsn) |> to_string()
  end
end
