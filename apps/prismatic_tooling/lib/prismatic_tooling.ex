defmodule PrismaticTooling do
  @moduledoc """
  Unified tooling spine infrastructure for the Prismatic Platform.

  This is the single source of truth for platform health monitoring, quality
  enforcement, and operational intelligence. It aggregates functionality from
  three core subsystems:

  - **Quality**: Code quality gates and assessment
  - **MCP**: MCP infrastructure health monitoring
  - **Context**: Session context management and validation

  ## Architecture

  PrismaticTooling follows a stateless design where all logic lives in pure
  Elixir modules. External systems (Mix tasks, CI/CD, AI agents, UI dashboards)
  are thin clients that consume this module's functions.

  ## Design Principle

  **Single Source of Truth**: Eliminates scattered bash/YAML/JavaScript
  implementations for quality gates, MCP health checks, and context management.
  All platform tooling logic is centralized here.

  ## Usage

  The primary entry point is the `health/0` function which provides a complete
  platform health assessment:

      iex> {:ok, health} = PrismaticTooling.health()
      iex> health.overall_status
      :healthy
      iex> health.quality_score
      95
      iex> health.mcp_servers_healthy
      6

  ## Subsystem Access

  Individual subsystems can be accessed directly:

      # Quality gates
      {:ok, quality} = PrismaticTooling.Quality.check_all()
      score = PrismaticTooling.Quality.calculate_score(quality)

      # MCP infrastructure
      {:ok, mcp_status} = PrismaticTooling.Mcp.health()
      verdict = PrismaticTooling.Mcp.verdict()

      # Context management
      {:ok, context_health} = PrismaticTooling.Context.health()
      staleness = PrismaticTooling.Context.check_staleness(context)
  """

  alias PrismaticTooling.{Context, Mcp, Quality}

  @type overall_health :: :healthy | :degraded | :unhealthy | :critical
  @type health_result :: %{
          overall_status: overall_health(),
          quality_score: non_neg_integer(),
          quality_verdict: :ok | :error,
          mcp_status: :ok | :error,
          mcp_servers_healthy: non_neg_integer(),
          context_health: overall_health(),
          active_sessions: non_neg_integer(),
          timestamp: DateTime.t(),
          details: %{
            quality: map(),
            mcp: map(),
            context: map()
          }
        }

  @doc """
  Provides comprehensive platform health assessment.

  This is the primary entry point for all platform health monitoring. It
  aggregates health data from all three subsystems (Quality, MCP, Context)
  and provides an overall health verdict suitable for:

  - Production monitoring dashboards
  - CI/CD pipeline health checks
  - AI agent development environment status
  - Operational status reporting

  ## Health Assessment Logic

  1. **Quality Gates**: Check compilation, tests, code quality, memory safety
  2. **MCP Infrastructure**: Monitor server health and connectivity
  3. **Context Management**: Validate session integrity and staleness
  4. **Overall Status**: Aggregate health calculation

  ## Overall Status Calculation

  - **Healthy**: All subsystems healthy, quality score > 90
  - **Degraded**: Minor issues in 1+ subsystems, quality score 70-90
  - **Unhealthy**: Major issues in 1+ subsystems, quality score 50-70
  - **Critical**: Critical failures or quality score < 50

  ## Examples

      iex> {:ok, health} = PrismaticTooling.health()
      iex> health.overall_status
      :healthy
      iex> health.quality_score
      95

      # During development with failing tests
      iex> {:ok, health} = PrismaticTooling.health()
      iex> health.overall_status
      :degraded
      iex> health.quality_verdict
      :error

  ## Returns

  - `{:ok, health_result}` - Complete platform health assessment
  - `{:error, reason}` - If health check fails

  ## Performance

  - **Duration**: Typically 100-500ms depending on test suite size
  - **Caching**: No caching - always returns current state
  - **Concurrency**: Subsystem checks run in parallel for optimal performance
  """
  @spec health() :: {:ok, health_result()} | {:error, term()}
  def health do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Execute all health checks in parallel for optimal performance
      tasks = [
        Task.async(fn -> {:quality, Quality.check_all()} end),
        Task.async(fn -> {:mcp, Mcp.health()} end),
        Task.async(fn -> {:context, Context.health()} end)
      ]

      # Wait for all results with timeout
      results =
        Task.await_many(tasks, 30_000)
        |> Enum.into(%{}, fn {subsystem, result} -> {subsystem, result} end)

      # Calculate overall health
      health_result = build_health_result(results, start_time)

      {:ok, health_result}
    rescue
      error ->
        {:error, {:health_check_failed, error}}
    end
  end

  @doc """
  Provides a binary health verdict for CI/CD systems.

  Returns `:ok` if the platform is healthy enough for deployment,
  `:error` if critical issues are detected that should block deployment.

  ## Health Criteria

  - Quality gates must pass (especially critical gates)
  - MCP infrastructure must be functional
  - No corrupted context sessions

  ## Examples

      iex> PrismaticTooling.verdict()
      :ok

      # With compilation failures
      iex> PrismaticTooling.verdict()
      :error

  ## Returns

  - `:ok` - Platform ready for deployment
  - `:error` - Critical issues detected, block deployment
  """
  @spec verdict() :: :ok | :error
  def verdict do
    case health() do
      {:ok, health_result} ->
        if health_result.overall_status in [:healthy, :degraded] do
          :ok
        else
          :error
        end

      {:error, _} ->
        :error
    end
  end

  @doc """
  Gets simplified status for monitoring systems.

  Returns a lightweight status check suitable for frequent polling
  by monitoring systems that need minimal overhead.

  ## Examples

      iex> PrismaticTooling.status()
      %{
        platform: :healthy,
        quality: 95,
        mcp: :connected,
        context: :healthy,
        timestamp: ~U[2025-11-22 10:30:00Z]
      }

  ## Returns

  - Status map with key health indicators
  """
  @spec status() :: map()
  def status do
    case health() do
      {:ok, health_result} ->
        %{
          platform: health_result.overall_status,
          quality: health_result.quality_score,
          mcp: if(health_result.mcp_status == :ok, do: :connected, else: :disconnected),
          context: health_result.context_health,
          active_sessions: health_result.active_sessions,
          timestamp: health_result.timestamp
        }

      {:error, _} ->
        %{
          platform: :critical,
          quality: 0,
          mcp: :disconnected,
          context: :critical,
          active_sessions: 0,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }
    end
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp build_health_result(results, start_time) do
    # Extract results with error handling
    quality_result = get_result_safely(results, :quality)
    mcp_result = get_result_safely(results, :mcp)
    context_result = get_result_safely(results, :context)

    # Calculate quality metrics
    quality_score = calculate_quality_score(quality_result)
    quality_verdict = calculate_quality_verdict(quality_result)

    # Calculate MCP metrics
    mcp_status = calculate_mcp_status(mcp_result)
    mcp_servers_healthy = count_healthy_mcp_servers(mcp_result)

    # Calculate context metrics
    context_health = calculate_context_health(context_result)
    active_sessions = count_active_sessions(context_result)

    # Calculate overall status
    overall_status = calculate_overall_status(quality_result, mcp_result, context_result)

    # Build final result
    duration = System.monotonic_time(:millisecond) - start_time

    %{
      overall_status: overall_status,
      quality_score: quality_score,
      quality_verdict: quality_verdict,
      mcp_status: mcp_status,
      mcp_servers_healthy: mcp_servers_healthy,
      context_health: context_health,
      active_sessions: active_sessions,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      duration_ms: duration,
      details: %{
        quality: quality_result,
        mcp: mcp_result,
        context: context_result
      }
    }
  end

  defp get_result_safely(results, subsystem) do
    case Map.get(results, subsystem) do
      {:ok, result} -> result
      {:error, reason} -> %{error: reason, subsystem: subsystem}
      nil -> %{error: :not_found, subsystem: subsystem}
    end
  end

  defp calculate_quality_score(quality_result) do
    if Map.has_key?(quality_result, :error) do
      0
    else
      Quality.calculate_score(quality_result)
    end
  end

  defp calculate_quality_verdict(quality_result) do
    if Map.has_key?(quality_result, :error) do
      :error
    else
      Quality.verdict(quality_result)
    end
  end

  defp calculate_mcp_status(mcp_result) do
    if Map.has_key?(mcp_result, :error) do
      :error
    else
      Mcp.verdict()
    end
  end

  defp count_healthy_mcp_servers(mcp_result) do
    if Map.has_key?(mcp_result, :error) do
      0
    else
      mcp_result
      |> Map.get(:servers, [])
      |> Enum.count(fn server -> Map.get(server, :health) == :healthy end)
    end
  end

  defp calculate_context_health(context_result) do
    if Map.has_key?(context_result, :error) do
      :critical
    else
      Map.get(context_result, :overall_health, :unknown)
    end
  end

  defp count_active_sessions(context_result) do
    if Map.has_key?(context_result, :error) do
      0
    else
      Map.get(context_result, :active_sessions, 0)
    end
  end

  defp calculate_overall_status(quality_result, mcp_result, context_result) do
    # Check for critical failures first
    cond do
      any_critical_errors?(quality_result, mcp_result, context_result) ->
        :critical

      any_unhealthy_subsystems?(quality_result, mcp_result, context_result) ->
        :unhealthy

      any_degraded_subsystems?(quality_result, mcp_result, context_result) ->
        :degraded

      true ->
        :healthy
    end
  end

  defp any_critical_errors?(quality_result, mcp_result, context_result) do
    # Critical errors that should immediately fail the platform
    critical_quality_failure?(quality_result) or
      Map.has_key?(mcp_result, :error) or
      Map.has_key?(context_result, :error) or
      Map.get(context_result, :overall_health) == :critical
  end

  defp critical_quality_failure?(quality_result) do
    if Map.has_key?(quality_result, :error) do
      true
    else
      # Check for critical gate failures
      critical_gates = [:memory_safety, :compilation_dev, :compilation_test, :compilation_prod]

      Enum.any?(critical_gates, fn gate ->
        case Map.get(quality_result, gate) do
          %{status: :error} -> true
          _ -> false
        end
      end)
    end
  end

  defp any_unhealthy_subsystems?(quality_result, mcp_result, context_result) do
    quality_unhealthy?(quality_result) or
      mcp_unhealthy?(mcp_result) or
      Map.get(context_result, :overall_health) == :unhealthy
  end

  defp quality_unhealthy?(quality_result) do
    if Map.has_key?(quality_result, :error) do
      false # Already covered by critical errors
    else
      Quality.calculate_score(quality_result) < 70
    end
  end

  defp mcp_unhealthy?(mcp_result) do
    if Map.has_key?(mcp_result, :error) do
      false # Already covered by critical errors
    else
      # Check if MCP infrastructure is unhealthy
      case Map.get(mcp_result, :summary, %{}) do
        %{overall_health: health} -> health == :unhealthy
        _ -> false
      end
    end
  end

  defp any_degraded_subsystems?(quality_result, mcp_result, context_result) do
    quality_degraded?(quality_result) or
      mcp_degraded?(mcp_result) or
      Map.get(context_result, :overall_health) == :degraded
  end

  defp quality_degraded?(quality_result) do
    if Map.has_key?(quality_result, :error) do
      false
    else
      score = Quality.calculate_score(quality_result)
      score >= 70 and score < 90
    end
  end

  defp mcp_degraded?(mcp_result) do
    if Map.has_key?(mcp_result, :error) do
      false
    else
      case Map.get(mcp_result, :summary, %{}) do
        %{overall_health: health} -> health == :degraded
        _ -> false
      end
    end
  end
end
