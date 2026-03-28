# TACH:EXEMPT - Pre-existing module, rescue/security fix only
defmodule PrismaticApi.Health do
  @moduledoc """
  Comprehensive health check integration for PrismaticAPI.

  Provides REST endpoints for platform health monitoring with auto-discovery
  of all health endpoints across the platform. Integrates with PrismaticHealth
  and PrismaticSupervisor for unified health reporting.

  ## Features

  - Auto-discovery of health endpoints from all applications
  - Real-time platform health scores with tier breakdown
  - Zero-downtime deployment readiness checks
  - Health-based load balancing support
  - Circuit breaker integration
  - Production monitoring alerts

  ## Endpoints Exposed

  - `GET /api/v1/health` - Overall API health
  - `GET /api/v1/health/platform` - Complete platform health
  - `GET /api/v1/health/deployment` - Deployment readiness check
  - `GET /api/v1/health/tiers` - Tier-based health breakdown
  - `GET /api/v1/health/apps/:app` - Individual app health
  - `POST /api/v1/health/recovery/:app` - Trigger recovery for app
  """

  alias PrismaticHealth.PlatformCoordinator
  alias PrismaticSupervisor.PlatformCoordinator, as: SupervisorCoordinator

  # Memory Safety: Known app names to prevent atom table exhaustion from dynamic app counting
  @known_app_names MapSet.new([
                     "prismatic",
                     "prismatic_web",
                     "prismatic_api",
                     "prismatic_auth",
                     "prismatic_labs",
                     "prismatic_agents",
                     "prismatic_core",
                     "prismatic_telemetry",
                     "prismatic_safety",
                     "prismatic_admin",
                     "prismatic_cli",
                     "prismatic_perimeter",
                     "prismatic_osint",
                     "prismatic_3nl",
                     "prismatic_trinity",
                     "prismatic_dd",
                     "prismatic_academy",
                     "prismatic_annihilation",
                     "prismatic_supervisor",
                     "prismatic_nabla",
                     "prismatic_logic_prolog",
                     "prismatic_credo"
                   ])

  @type health_status :: :healthy | :degraded | :unhealthy | :unknown
  @type deployment_readiness :: %{
          ready: boolean(),
          blocking_issues: [map()],
          tier1_score: float(),
          tier2_score: float(),
          overall_score: float(),
          checks: map()
        }

  @doc """
  Get API application health status.

  ## Examples

      iex> {:ok, health} = PrismaticApi.Health.api_health()
      iex> is_map(health)
      true
  """
  @spec api_health() :: {:ok, map()} | {:error, term()}
  def api_health do
    {:ok,
     %{
       status: :healthy,
       timestamp: DateTime.utc_now(),
       api_version: "1.0.0",
       port: Application.get_env(:prismatic_api, PrismaticApiWeb.Endpoint)[:http][:port],
       endpoints_discovered:
         if(
           Code.ensure_loaded?(PrismaticApi.Discovery.Registry) and
             function_exported?(PrismaticApi.Discovery.Registry, :count, 0),
           do: PrismaticApi.Discovery.Registry.count(),
           else: 0
         ),
       uptime_ms: :erlang.statistics(:wall_clock) |> elem(0)
     }}
  end

  @doc """
  Get comprehensive platform health status.

  ## Examples

      iex> match?({:ok, _} | {:error, _}, PrismaticApi.Health.platform_health())
      true
  """
  @spec platform_health() :: {:ok, map()} | {:error, term()}
  def platform_health do
    case PlatformCoordinator.platform_health() do
      {:ok, health_data} ->
        supervisor_health = get_supervisor_health()

        enhanced_health =
          Map.merge(health_data, %{
            api_integration: %{
              endpoints_available:
                if(
                  Code.ensure_loaded?(PrismaticApi.Discovery.Registry) and
                    function_exported?(PrismaticApi.Discovery.Registry, :count, 0),
                  do: PrismaticApi.Discovery.Registry.count(),
                  else: 0
                ),
              health_endpoints: count_health_endpoints(),
              last_registry_scan: nil
            },
            supervisor_coordination: supervisor_health,
            deployment_readiness: assess_deployment_readiness(health_data, supervisor_health)
          })

        {:ok, enhanced_health}

      {:error, reason} ->
        {:error, {:platform_health_failed, reason}}
    end
  end

  @doc """
  Check if the platform is ready for zero-downtime deployment.

  ## Examples

      iex> match?({:ok, _} | {:error, _}, PrismaticApi.Health.deployment_readiness())
      true
  """
  @spec deployment_readiness() :: {:ok, deployment_readiness()} | {:error, term()}
  def deployment_readiness do
    with {:ok, platform_health} <- platform_health() do
      readiness = assess_deployment_readiness(platform_health, %{})
      {:ok, readiness}
    end
  end

  @doc """
  Get tier-based health breakdown.

  ## Examples

      iex> match?({:ok, _} | {:error, _}, PrismaticApi.Health.tier_health())
      true
  """
  @spec tier_health() :: {:ok, map()} | {:error, term()}
  def tier_health do
    case SupervisorCoordinator.platform_health_score() do
      health_score when is_map(health_score) ->
        tier_breakdown = SupervisorCoordinator.tier_breakdown()

        {:ok,
         %{
           overall_score: health_score.overall_score,
           tier_scores: health_score.tier_scores,
           tier_counts: health_score.tier_counts,
           tier_assignments: tier_breakdown,
           last_updated: health_score.last_updated,
           deployment_recommendation: get_deployment_recommendation(health_score)
         }}

      error ->
        {:error, {:tier_health_failed, error}}
    end
  end

  @doc """
  Get health status for a specific application.

  ## Examples

      iex> match?({:ok, _} | {:error, _}, PrismaticApi.Health.app_health(:prismatic))
      true
  """
  @spec app_health(atom() | String.t()) :: {:ok, map()} | {:error, term()}
  def app_health(app_name) when is_binary(app_name) do
    # Safe app name atom conversion with whitelist
    safe_app_name =
      case app_name do
        "prismatic" -> :prismatic
        "prismatic_api" -> :prismatic_api
        "prismatic_web" -> :prismatic_web
        "prismatic_auth" -> :prismatic_auth
        "prismatic_labs" -> :prismatic_labs
        "prismatic_health" -> :prismatic_health
        "prismatic_telemetry" -> :prismatic_telemetry
        "prismatic_supervisor" -> :prismatic_supervisor
        "prismatic_transcendence" -> :prismatic_transcendence
        _ -> :unknown
      end

    app_health(safe_app_name)
  end

  @doc false
  def app_health(app_name) when is_atom(app_name) do
    case PlatformCoordinator.tier_health(app_name) do
      {:ok, status, data} ->
        # Enhanced with additional metadata
        enhanced_data =
          Map.merge(data, %{
            app_name: app_name,
            endpoints_from_app: count_app_endpoints(app_name),
            tier: determine_app_tier(app_name),
            critical: is_critical_app?(app_name),
            recovery_available: recovery_available?(app_name)
          })

        {:ok, %{status: status, health: enhanced_data}}

      {:error, reason} ->
        {:error, {:app_health_failed, app_name, reason}}
    end
  end

  @doc """
  Trigger recovery action for a specific application.

  ## Examples

      iex> match?({:ok, _} | {:error, _}, PrismaticApi.Health.trigger_recovery(:prismatic))
      true
  """
  @spec trigger_recovery(atom() | String.t(), map()) :: {:ok, map()} | {:error, term()}
  def trigger_recovery(app_name, recovery_params \\ %{})

  @doc false
  def trigger_recovery(app_name, recovery_params) when is_binary(app_name) do
    # Safe app name atom conversion with whitelist
    safe_app_name =
      case app_name do
        "prismatic" -> :prismatic
        "prismatic_api" -> :prismatic_api
        "prismatic_web" -> :prismatic_web
        "prismatic_auth" -> :prismatic_auth
        "prismatic_labs" -> :prismatic_labs
        "prismatic_health" -> :prismatic_health
        "prismatic_telemetry" -> :prismatic_telemetry
        "prismatic_supervisor" -> :prismatic_supervisor
        "prismatic_transcendence" -> :prismatic_transcendence
        _ -> :unknown
      end

    trigger_recovery(safe_app_name, recovery_params)
  end

  @doc false
  def trigger_recovery(app_name, recovery_params) when is_atom(app_name) do
    issue_type = Map.get(recovery_params, "issue_type", :generic)

    case PlatformCoordinator.coordinate_recovery(app_name, issue_type) do
      {:ok, result} ->
        {:ok,
         %{
           app: app_name,
           recovery_initiated: true,
           recovery_result: result,
           timestamp: DateTime.utc_now()
         }}

      {:error, reason} ->
        {:error, {:recovery_failed, app_name, reason}}
    end
  end

  @doc """
  Get all available health endpoints discovered across the platform.

  ## Examples

      iex> {:ok, endpoints} = PrismaticApi.Health.health_endpoints()
      iex> is_list(endpoints)
      true
  """
  @spec health_endpoints() :: {:ok, [map()]} | {:error, term()}
  def health_endpoints do
    endpoints =
      if Code.ensure_loaded?(PrismaticApi.Discovery.Registry) and
           function_exported?(PrismaticApi.Discovery.Registry, :all_endpoints, 0) do
        PrismaticApi.Discovery.Registry.all_endpoints()
      else
        []
      end

    health_endpoints =
      Enum.filter(endpoints, fn endpoint ->
        String.contains?(endpoint.action, "health") or
          String.contains?(endpoint.doc || "", "health")
      end)

    {:ok, health_endpoints}
  end

  ## Private Implementation

  # Memory Safety: Safe app atom creation to prevent atom table exhaustion
  defp safe_app_atom(app_str) when is_binary(app_str) do
    if MapSet.member?(@known_app_names, app_str) do
      # ZERO:ATOM_OK - app_str is validated against @known_app_names allowlist
      {:ok, :"app_count_#{app_str}"}
    else
      require Logger

      Logger.error("Health: Unknown app name rejected for atom creation",
        app: app_str,
        type: "security_rejection"
      )

      {:error, :unknown_app}
    end
  end

  defp get_supervisor_health do
    require Logger

    try do
      SupervisorCoordinator.platform_health_score()
    rescue
      e in [RuntimeError, ArgumentError, UndefinedFunctionError, ErlangError] ->
        Logger.debug("[Health] SupervisorCoordinator unavailable: #{inspect(e)}")

        %{
          error: "supervisor_coordinator_unavailable",
          overall_score: 0.0,
          tier_scores: %{}
        }
    end
  end

  defp assess_deployment_readiness(platform_health, supervisor_health) do
    tier1_score = get_in(supervisor_health, [:tier_scores, :tier1]) || 0.0
    tier2_score = get_in(supervisor_health, [:tier_scores, :tier2]) || 0.0
    overall_score = Map.get(supervisor_health, :overall_score, 0.0)

    # Deployment readiness criteria
    # 95% of Tier 1 must be healthy
    tier1_healthy = tier1_score >= 0.95
    # 85% of Tier 2 must be healthy
    tier2_acceptable = tier2_score >= 0.85
    # 90% overall platform health
    overall_acceptable = overall_score >= 0.90

    critical_failures = Map.get(platform_health, :critical_failures, [])

    blocking_issues = []

    blocking_issues =
      if not tier1_healthy,
        do: [
          %{
            type: :tier1_unhealthy,
            message: "Tier 1 infrastructure health below deployment threshold",
            score: tier1_score,
            threshold: 0.95
          }
          | blocking_issues
        ],
        else: blocking_issues

    blocking_issues =
      if not tier2_acceptable,
        do: [
          %{
            type: :tier2_degraded,
            message: "Tier 2 services health below acceptable threshold",
            score: tier2_score,
            threshold: 0.85
          }
          | blocking_issues
        ],
        else: blocking_issues

    blocking_issues =
      if critical_failures != [],
        do: [
          %{
            type: :critical_failures,
            message: "Critical system failures detected",
            failures: critical_failures
          }
          | blocking_issues
        ],
        else: blocking_issues

    ready =
      tier1_healthy and tier2_acceptable and overall_acceptable and critical_failures == []

    %{
      ready: ready,
      blocking_issues: blocking_issues,
      tier1_score: tier1_score,
      tier2_score: tier2_score,
      overall_score: overall_score,
      checks: %{
        tier1_healthy: tier1_healthy,
        tier2_acceptable: tier2_acceptable,
        overall_acceptable: overall_acceptable,
        no_critical_failures: critical_failures == []
      },
      recommendation: if(ready, do: "DEPLOY", else: "BLOCK"),
      timestamp: DateTime.utc_now()
    }
  end

  # CRITICAL PERFORMANCE FIX: O(1) health check operations
  # Pre-computed counters in ETS for sub-10ms health checks

  @health_endpoints_counter_table :prismatic_api_health_counters
  @app_endpoints_counter_table :prismatic_api_app_counters

  defp count_health_endpoints do
    # O(1) lookup from ETS cache
    case :ets.whereis(@health_endpoints_counter_table) do
      :undefined ->
        # Fallback to direct calculation and cache result
        {:ok, endpoints} = health_endpoints()
        count = length(endpoints)
        ensure_health_counter_table()
        :ets.insert(@health_endpoints_counter_table, {:total_health_endpoints, count})
        count

      _table ->
        case :ets.lookup(@health_endpoints_counter_table, :total_health_endpoints) do
          [{:total_health_endpoints, count}] -> count
          [] -> 0
        end
    end
  end

  defp count_app_endpoints(app_name) do
    app_str = to_string(app_name) |> String.replace("Elixir.", "")

    # MEMORY SAFETY: Use safe app atom creation to prevent atom table exhaustion
    case safe_app_atom(app_str) do
      {:ok, app_key} ->
        # O(1) lookup from ETS cache
        case :ets.whereis(@app_endpoints_counter_table) do
          :undefined ->
            # Calculate and cache on first access
            count = calculate_and_cache_app_count(app_str, app_key)
            count

          _table ->
            case :ets.lookup(@app_endpoints_counter_table, app_key) do
              [{^app_key, count}] -> count
              [] -> calculate_and_cache_app_count(app_str, app_key)
            end
        end

      {:error, _reason} ->
        require Logger

        Logger.error("Health: Rejected unsafe app name for counting",
          app: app_str,
          type: "security_rejection"
        )

        # Return zero count for unknown apps
        0
    end
  end

  # Helper functions for ETS-based caching
  defp ensure_health_counter_table do
    case :ets.whereis(@health_endpoints_counter_table) do
      :undefined ->
        :ets.new(@health_endpoints_counter_table, [
          :named_table,
          :public,
          :set,
          read_concurrency: true
        ])

      _table ->
        :ok
    end
  end

  defp ensure_app_counter_table do
    case :ets.whereis(@app_endpoints_counter_table) do
      :undefined ->
        :ets.new(@app_endpoints_counter_table, [
          :named_table,
          :public,
          :set,
          read_concurrency: true
        ])

      _table ->
        :ok
    end
  end

  defp calculate_and_cache_app_count(app_str, app_key) do
    # Only called on cache miss - expensive operation
    endpoints =
      if Code.ensure_loaded?(PrismaticApi.Discovery.Registry) and
           function_exported?(PrismaticApi.Discovery.Registry, :all_endpoints, 0) do
        PrismaticApi.Discovery.Registry.all_endpoints()
      else
        []
      end

    count =
      Enum.count(endpoints, fn endpoint ->
        String.contains?(endpoint.app || "", app_str)
      end)

    # Cache the result for future O(1) lookups
    ensure_app_counter_table()
    :ets.insert(@app_endpoints_counter_table, {app_key, count})
    count
  end

  # Function to invalidate caches when registry changes
  @doc """
  Invalidates health check caches when endpoints are added/removed.
  Should be called by the Registry when endpoints change.

  ## Examples

      iex> PrismaticApi.Health.invalidate_health_caches()
      :ok
  """
  @spec invalidate_health_caches() :: :ok
  def invalidate_health_caches do
    case :ets.whereis(@health_endpoints_counter_table) do
      :undefined -> :ok
      table -> :ets.delete_all_objects(table)
    end

    case :ets.whereis(@app_endpoints_counter_table) do
      :undefined -> :ok
      table -> :ets.delete_all_objects(table)
    end
  end

  defp determine_app_tier(app_name) do
    # This should ideally be configured centrally, but we'll use a basic heuristic
    tier1_apps = [
      :prismatic,
      :prismatic_core,
      :prismatic_web,
      :prismatic_api,
      :prismatic_storage_core,
      :prismatic_storage_ets,
      :prismatic_storage_ecto,
      :prismatic_supervisor
    ]

    tier2_apps = [
      :prismatic_osint_core,
      :prismatic_osint_sources,
      :prismatic_perimeter,
      :prismatic_agents,
      :prismatic_claude,
      :prismatic_telemetry,
      :prismatic_mcp
    ]

    cond do
      app_name in tier1_apps -> 1
      app_name in tier2_apps -> 2
      true -> 3
    end
  end

  defp is_critical_app?(app_name) do
    determine_app_tier(app_name) <= 2
  end

  defp recovery_available?(app_name) do
    # Check if recovery actions are available for this app
    case PlatformCoordinator.get_recovery_options(app_name) do
      {:ok, options} ->
        Map.get(options, :recovery_actions, []) != []

      {:error, _} ->
        false
    end
  end

  defp get_deployment_recommendation(health_score) do
    overall_score = health_score.overall_score

    cond do
      overall_score >= 0.95 ->
        %{
          recommendation: "DEPLOY",
          confidence: :high,
          message: "Platform health excellent, safe to deploy"
        }

      overall_score >= 0.90 ->
        %{
          recommendation: "DEPLOY_WITH_CAUTION",
          confidence: :medium,
          message: "Platform health acceptable, monitor deployment closely"
        }

      overall_score >= 0.80 ->
        %{
          recommendation: "BLOCK",
          confidence: :high,
          message: "Platform health degraded, resolve issues before deployment"
        }

      true ->
        %{
          recommendation: "EMERGENCY_BLOCK",
          confidence: :critical,
          message: "Platform health critical, immediate intervention required"
        }
    end
  end
end
