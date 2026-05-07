# credo:disable-for-this-file Credo.Check.Warning.IoPutsInProduction
# Why: Mycelialize CLI helper — stdout output is intentional.
defmodule Prismatic.Mycelium.Helpers do
  @moduledoc """
  Helper Functions for Mycelialize Operations.

  Provides high-level, easy-to-use functions for common mycelialize operations.
  This module wraps the lower-level MCPClient and Commander APIs with
  sensible defaults and improved ergonomics.

  ## Features

  - **Quick Status Checks**: One-liner status queries
  - **Propagation Helpers**: Simplified propagation with MCP integration
  - **Health Monitoring**: Comprehensive health check utilities
  - **Event Emission**: Easy mycelial event broadcasting
  - **Connection Management**: Domain connection helpers

  ## Usage in Mix Tasks

      alias Prismatic.Mycelium.Helpers

      # Quick health check
      if Helpers.mcp_healthy?() do
        Helpers.propagate_with_mcp(:platform)
      end

  ## Usage in IEx

      iex> import Prismatic.Mycelium.Helpers
      iex> status()
      {:ok, %{mcp: :healthy, commander: :active, ...}}

  AUTHORITY: Mycelium Infrastructure
  CLASSIFICATION: Developer Experience
  DOCTRINE: NO MERCY, NO DOUBTS
  """

  require Logger

  alias Prismatic.Mycelium.Commander
  alias Prismatic.Mycelium.MCPClient

  @valid_scopes ~w(osint nabla catch societies storage web agents platform all)a

  # ============================================================================
  # Status & Health
  # ============================================================================

  @doc """
  Returns comprehensive mycelium status including MCP and Commander.

  ## Examples

      iex> Helpers.status()
      {:ok, %{
        mcp: :healthy,
        commander: :active,
        network_health: 0.95,
        last_propagation: ~U[2026-01-21 12:00:00Z]
      }}

  """
  @spec status() :: {:ok, map()} | {:error, term()}
  def status do
    mcp_status = mcp_status()
    commander_status = commander_status()

    {:ok,
     %{
       mcp: mcp_status,
       commander: commander_status.status,
       commander_id: commander_status.commander_id,
       uptime_seconds: commander_status.uptime_seconds,
       metrics: commander_status.metrics,
       evolution_generation: commander_status.evolution_generation,
       timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
     }}
  rescue
    e ->
      Logger.error("[Helpers] Status check error: #{inspect(e)}")
      {:error, e}
  end

  @doc """
  Returns detailed status as formatted string for CLI output.

  ## Examples

      iex> Helpers.status_string()
      "MCP: HEALTHY | Commander: ACTIVE | Health: 95%"

  """
  @spec status_string() :: String.t()
  def status_string do
    case status() do
      {:ok, s} ->
        mcp_str = s.mcp |> to_string() |> String.upcase()
        cmd_str = s.commander |> to_string() |> String.upcase()
        "MCP: #{mcp_str} | Commander: #{cmd_str} | Uptime: #{s.uptime_seconds}s"

      {:error, reason} ->
        "ERROR: #{inspect(reason)}"
    end
  end

  @doc """
  Returns MCP health status as an atom.

  ## Examples

      iex> Helpers.mcp_status()
      :healthy

      iex> Helpers.mcp_status()
      :unreachable

  """
  @spec mcp_status() :: :healthy | :unhealthy | :unreachable
  def mcp_status do
    case MCPClient.health() do
      {:ok, %{"status" => "healthy"}} -> :healthy
      {:ok, _} -> :unhealthy
      {:error, :connection_refused} -> :unreachable
      {:error, _} -> :unreachable
    end
  end

  @doc """
  Returns true if MCP is healthy.
  """
  @spec mcp_healthy?() :: boolean()
  def mcp_healthy?, do: mcp_status() == :healthy

  @doc """
  Returns Commander status.

  Gracefully handles cases where Commander GenServer is not running.
  """
  @spec commander_status() :: map()
  def commander_status do
    case Commander.status() do
      {:ok, status} ->
        status

      {:error, _} ->
        default_commander_status()
    end
  catch
    :exit, _ ->
      Logger.debug("[Helpers] Commander not running, returning default status")
      default_commander_status()
  end

  defp default_commander_status do
    %{
      status: :unavailable,
      commander_id: nil,
      uptime_seconds: 0,
      metrics: %{},
      evolution_generation: 0
    }
  end

  @doc """
  Returns true if Commander is active.

  Returns false if Commander GenServer is not running.
  """
  @spec commander_active?() :: boolean()
  def commander_active? do
    case Commander.status() do
      {:ok, %{status: :active}} -> true
      _ -> false
    end
  catch
    :exit, _ -> false
  end

  @doc """
  Checks if the entire mycelium system is ready for operations.

  Requires both MCP healthy and Commander active.
  """
  @spec ready?() :: boolean()
  def ready?, do: mcp_healthy?() and commander_active?()

  @doc """
  Ensures the mycelium system is ready, raising if not.

  ## Examples

      iex> Helpers.ensure_ready!()
      :ok

      iex> Helpers.ensure_ready!()
      ** (RuntimeError) Mycelium not ready: MCP unreachable

  """
  @spec ensure_ready!() :: :ok | no_return()
  def ensure_ready! do
    unless mcp_healthy?() do
      raise "Mycelium not ready: MCP #{mcp_status()}"
    end

    unless commander_active?() do
      raise "Mycelium not ready: Commander not active"
    end

    :ok
  end

  # ============================================================================
  # Propagation Helpers
  # ============================================================================

  @doc """
  Propagates patterns with full MCP integration.

  Emits start/complete/error events to MCP during propagation.

  ## Parameters

    * `scope` - Propagation scope (:platform, :osint, :nabla, etc.)
    * `opts` - Options passed to Commander.propagate/2

  ## Examples

      iex> Helpers.propagate_with_mcp(:platform)
      {:ok, %{patterns_discovered: 42, ...}}

      iex> Helpers.propagate_with_mcp(:osint, bidirectional: true)
      {:ok, %{patterns_discovered: 15, ...}}

  """
  @spec propagate_with_mcp(atom() | [atom()], keyword()) :: {:ok, map()} | {:error, term()}
  def propagate_with_mcp(scope, opts \\ []) do
    # Emit start event
    MCPClient.emit_mycelial_event("propagate", "start", %{
      scope: scope,
      opts: inspect(opts),
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    })

    # Execute propagation
    result = Commander.propagate(scope, opts)

    # Emit result event
    case result do
      {:ok, data} ->
        MCPClient.emit_mycelial_event("propagate", "complete", %{
          scope: scope,
          patterns_discovered: Map.get(data, :patterns_discovered, 0),
          success_rate: Map.get(data, :success_rate, 0.0),
          duration_ms: Map.get(data, :duration_ms, 0)
        })

        # Record to blackboard
        MCPClient.record_propagation_result(%{
          scope: scope,
          patterns: Map.get(data, :patterns_discovered, 0),
          success_rate: Map.get(data, :success_rate, 0.0)
        })

        {:ok, data}

      {:error, reason} = error ->
        MCPClient.emit_mycelial_event("propagate", "error", %{
          scope: scope,
          error: inspect(reason)
        })

        error
    end
  end

  @doc """
  Quick propagation for a specific scope with sensible defaults.

  ## Examples

      iex> Helpers.quick_propagate(:osint)
      {:ok, %{patterns_discovered: 12, ...}}

  """
  @spec quick_propagate(atom()) :: {:ok, map()} | {:error, term()}
  def quick_propagate(scope) when is_atom(scope) do
    propagate_with_mcp(scope, async: true, bidirectional: false)
  end

  @doc """
  Propagates patterns across all domains (platform-wide).

  ## Examples

      iex> Helpers.propagate_all()
      {:ok, %{patterns_discovered: 85, ...}}

  """
  @spec propagate_all(keyword()) :: {:ok, map()} | {:error, term()}
  def propagate_all(opts \\ []) do
    propagate_with_mcp(:platform, opts)
  end

  # ============================================================================
  # Evolution Helpers
  # ============================================================================

  @doc """
  Triggers evolution with MCP event emission.

  ## Examples

      iex> Helpers.evolve_with_mcp(generation: 2)
      {:ok, %{patterns_evolved: 25, ...}}

  """
  @spec evolve_with_mcp(keyword()) :: {:ok, map()} | {:error, term()}
  def evolve_with_mcp(opts \\ []) do
    generation = Keyword.get(opts, :generation, 1)

    MCPClient.emit_mycelial_event("evolve", "start", %{
      generation: generation,
      opts: inspect(opts)
    })

    result = Commander.evolve(opts)

    case result do
      {:ok, data} ->
        MCPClient.emit_mycelial_event("evolve", "complete", %{
          generation: Map.get(data, :generation, generation),
          patterns_evolved: Map.get(data, :patterns_evolved, 0),
          fitness_improvement: Map.get(data, :fitness_improvement, 0.0)
        })

        {:ok, data}

      {:error, reason} = error ->
        MCPClient.emit_mycelial_event("evolve", "error", %{
          generation: generation,
          error: inspect(reason)
        })

        error
    end
  end

  # ============================================================================
  # Healing Helpers
  # ============================================================================

  @doc """
  Heals network with MCP event emission.

  ## Examples

      iex> Helpers.heal_with_mcp()
      {:ok, %{issues_healed: 3, ...}}

  """
  @spec heal_with_mcp(keyword()) :: {:ok, map()} | {:error, term()}
  def heal_with_mcp(opts \\ []) do
    target = Keyword.get(opts, :target, "all")

    MCPClient.emit_mycelial_event("heal", "start", %{
      target: target,
      opts: inspect(opts)
    })

    result = Commander.heal_network(opts)

    case result do
      {:ok, data} ->
        MCPClient.emit_mycelial_event("heal", "complete", %{
          target: target,
          issues_healed: Map.get(data, :issues_healed, 0),
          health_before: Map.get(data, :health_before, 0.0),
          health_after: Map.get(data, :health_after, 0.0)
        })

        {:ok, data}

      {:error, reason} = error ->
        MCPClient.emit_mycelial_event("heal", "error", %{
          target: target,
          error: inspect(reason)
        })

        error
    end
  end

  # ============================================================================
  # Analysis Helpers
  # ============================================================================

  @doc """
  Analyzes network with MCP event emission.

  ## Examples

      iex> Helpers.analyze_with_mcp(discover_emergence: true)
      {:ok, %{emergent_patterns: [...], ...}}

  """
  @spec analyze_with_mcp(keyword()) :: {:ok, map()} | {:error, term()}
  def analyze_with_mcp(opts \\ []) do
    MCPClient.emit_mycelial_event("analyze", "start", %{opts: inspect(opts)})

    result = Commander.analyze(opts)

    case result do
      {:ok, data} ->
        pattern_count = data |> Map.get(:emergent_patterns, []) |> length()

        MCPClient.emit_mycelial_event("analyze", "complete", %{
          emergent_patterns: pattern_count,
          domains_analyzed: Map.get(data, :domains_analyzed, [])
        })

        {:ok, data}

      {:error, reason} = error ->
        MCPClient.emit_mycelial_event("analyze", "error", %{error: inspect(reason)})
        error
    end
  end

  # ============================================================================
  # Connection Helpers
  # ============================================================================

  @doc """
  Connects domains with MCP event emission.

  ## Examples

      iex> Helpers.connect_with_mcp([:osint, :nabla])
      {:ok, %{connections_created: 2}}

  """
  @spec connect_with_mcp([atom()], keyword()) :: :ok | {:ok, map()} | {:error, term()}
  def connect_with_mcp(domains, opts \\ []) do
    MCPClient.emit_mycelial_event("connect", "start", %{
      domains: domains,
      opts: inspect(opts)
    })

    result = Commander.connect_domains(domains, opts)

    case result do
      :ok ->
        MCPClient.emit_mycelial_event("connect", "complete", %{domains: domains})
        :ok

      {:ok, data} ->
        MCPClient.emit_mycelial_event("connect", "complete", %{
          domains: domains,
          connections_created: Map.get(data, :connections_created, 0)
        })

        {:ok, data}

      {:error, reason} = error ->
        MCPClient.emit_mycelial_event("connect", "error", %{
          domains: domains,
          error: inspect(reason)
        })

        error
    end
  end

  # ============================================================================
  # Network Health Helpers
  # ============================================================================

  @doc """
  Gets comprehensive network health and records to MCP.

  ## Examples

      iex> Helpers.get_and_record_health()
      {:ok, %{overall_health: 0.95, ...}}

  """
  @spec get_and_record_health() :: {:ok, map()} | {:error, term()}
  def get_and_record_health do
    case Commander.get_network_health() do
      {:ok, health} ->
        MCPClient.record_network_health(health)
        {:ok, health}

      {:error, _} = error ->
        error
    end
  end

  @doc """
  Returns network health as a percentage (0-100).

  ## Examples

      iex> Helpers.health_percent()
      95.0

  """
  @spec health_percent() :: float()
  def health_percent do
    case Commander.get_network_health() do
      {:ok, %{overall_health: health}} -> Float.round(health * 100, 1)
      _ -> 0.0
    end
  end

  # ============================================================================
  # Scope Validation Helpers
  # ============================================================================

  @doc """
  Validates a scope string/atom.

  ## Examples

      iex> Helpers.valid_scope?(:osint)
      true

      iex> Helpers.valid_scope?("invalid")
      false

  """
  @spec valid_scope?(atom() | String.t()) :: boolean()
  def valid_scope?(scope) when is_atom(scope), do: scope in @valid_scopes

  def valid_scope?(scope) when is_binary(scope) do
    case safe_scope_atom(scope) do
      {:ok, _} -> true
      :error -> false
    end
  end

  @doc """
  Converts a string to a valid scope atom.

  ## Examples

      iex> Helpers.safe_scope_atom("osint")
      {:ok, :osint}

      iex> Helpers.safe_scope_atom("invalid")
      :error

  """
  @spec safe_scope_atom(String.t()) :: {:ok, atom()} | :error
  def safe_scope_atom(scope) when is_binary(scope) do
    case Enum.find(@valid_scopes, fn s -> Atom.to_string(s) == scope end) do
      nil -> :error
      atom -> {:ok, atom}
    end
  end

  @doc """
  Returns list of valid scopes.
  """
  @spec valid_scopes() :: [atom()]
  def valid_scopes, do: @valid_scopes

  # ============================================================================
  # Convenience Functions for IEx
  # ============================================================================

  @doc """
  Prints a quick status summary to console (for IEx use).

  ## Examples

      iex> Helpers.print_status()
      === MYCELIUM STATUS ===
      MCP: HEALTHY
      Commander: ACTIVE
      Health: 95.0%
      :ok

  """
  @spec print_status() :: :ok
  def print_status do
    IO.puts("\n=== MYCELIUM STATUS ===")

    case status() do
      {:ok, s} ->
        IO.puts("MCP: #{s.mcp |> to_string() |> String.upcase()}")
        IO.puts("Commander: #{s.commander |> to_string() |> String.upcase()}")
        IO.puts("Uptime: #{s.uptime_seconds}s")
        IO.puts("Generation: #{s.evolution_generation}")

        health = health_percent()
        IO.puts("Health: #{health}%")
        IO.puts("")

      {:error, reason} ->
        IO.puts("ERROR: #{inspect(reason)}")
    end

    :ok
  end

  @doc """
  Runs a quick diagnostic and prints results.

  ## Examples

      iex> Helpers.diagnose()
      === MYCELIUM DIAGNOSTIC ===
      [OK] MCP Server: healthy
      [OK] Commander: active
      [OK] Network Health: 95%
      :ok

  """
  @spec diagnose() :: :ok
  def diagnose do
    IO.puts("\n=== MYCELIUM DIAGNOSTIC ===")

    # MCP Check
    mcp = mcp_status()
    mcp_icon = if mcp == :healthy, do: "[OK]", else: "[!!]"
    IO.puts("#{mcp_icon} MCP Server: #{mcp}")

    # Commander Check
    cmd = commander_status()
    cmd_icon = if cmd.status == :active, do: "[OK]", else: "[!!]"
    IO.puts("#{cmd_icon} Commander: #{cmd.status}")

    # Health Check
    health = health_percent()
    health_icon = if health >= 80.0, do: "[OK]", else: "[!!]"
    IO.puts("#{health_icon} Network Health: #{health}%")

    # Overall
    overall = if ready?(), do: "[OK] READY", else: "[!!] NOT READY"
    IO.puts("\n#{overall}")
    IO.puts("")

    :ok
  end
end
