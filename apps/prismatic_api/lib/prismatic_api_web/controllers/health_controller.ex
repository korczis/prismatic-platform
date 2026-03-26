defmodule PrismaticApiWeb.HealthController do
  @moduledoc """
  Health monitoring REST endpoints for zero-downtime deployments.

  Provides comprehensive health status across the platform with deployment
  readiness checks, tier-based breakdowns, and recovery coordination.

  ## Endpoints

  - `GET /api/v1/health` - API health status
  - `GET /api/v1/health/platform` - Complete platform health
  - `GET /api/v1/health/deployment` - Deployment readiness check
  - `GET /api/v1/health/tiers` - Tier-based health breakdown
  - `GET /api/v1/health/apps/:app` - Individual app health
  - `POST /api/v1/health/recovery/:app` - Trigger recovery for app
  """

  use PrismaticApiWeb, :controller

  alias PrismaticApi.Health

  require Logger

  ## Health Status Endpoints

  @doc """
  Get API application health status.

  Returns basic health information about the PrismaticAPI service itself.
  """
  @spec index(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def index(conn, _params) do
    {:ok, health} = Health.api_health()

    json(conn, %{
      status: "healthy",
      timestamp: DateTime.utc_now(),
      health: health
    })
  end

  @doc """
  Get comprehensive platform health status.

  Returns detailed health information across all platform tiers with
  deployment readiness assessment.
  """
  @spec platform(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def platform(conn, _params) do
    Logger.debug("Health platform check requested")

    case Health.platform_health() do
      {:ok, platform_health} ->
        # Determine HTTP status based on health
        http_status =
          case platform_health.overall_score do
            score when score >= 0.95 -> 200
            # Partial Content
            score when score >= 0.80 -> 206
            # Service Unavailable
            _ -> 503
          end

        conn
        |> put_status(http_status)
        |> json(%{
          status: "success",
          timestamp: DateTime.utc_now(),
          platform_health: platform_health
        })

      {:error, reason} ->
        Logger.error("Platform health check failed: #{inspect(reason)}")

        conn
        |> put_status(503)
        |> json(%{
          status: "error",
          timestamp: DateTime.utc_now(),
          error: %{
            type: "platform_health_check_failed",
            details: inspect(reason)
          }
        })
    end
  end

  @doc """
  Check deployment readiness for zero-downtime deployments.

  Returns a boolean readiness status with blocking issues if any.
  """
  @spec deployment(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def deployment(conn, _params) do
    Logger.info("Deployment readiness check requested")

    case Health.deployment_readiness() do
      {:ok, readiness} ->
        # HTTP status based on deployment readiness
        http_status = if readiness.ready, do: 200, else: 422

        conn
        |> put_status(http_status)
        |> json(%{
          status: "success",
          timestamp: DateTime.utc_now(),
          deployment_readiness: readiness
        })

      {:error, reason} ->
        Logger.error("Deployment readiness check failed: #{inspect(reason)}")

        conn
        |> put_status(503)
        |> json(%{
          status: "error",
          timestamp: DateTime.utc_now(),
          deployment_readiness: %{
            ready: false,
            blocking_issues: [
              %{
                type: :readiness_check_failed,
                message: "Could not assess deployment readiness",
                details: inspect(reason)
              }
            ],
            recommendation: "EMERGENCY_BLOCK"
          }
        })
    end
  end

  @doc """
  Get tier-based health breakdown.

  Returns health scores and application counts for each tier.
  """
  @spec tiers(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def tiers(conn, _params) do
    case Health.tier_health() do
      {:ok, tier_health} ->
        json(conn, %{
          status: "success",
          timestamp: DateTime.utc_now(),
          tier_health: tier_health
        })

      {:error, reason} ->
        conn
        |> put_status(503)
        |> json(%{
          status: "error",
          timestamp: DateTime.utc_now(),
          error: %{
            type: "tier_health_check_failed",
            details: inspect(reason)
          }
        })
    end
  end

  @doc """
  Get health status for a specific application.
  """
  @spec app_health(Plug.Conn.t(), %{String.t() => String.t()}) :: Plug.Conn.t()
  def app_health(conn, %{"app" => app_name}) do
    Logger.debug("App health check requested for: #{app_name}")

    case Health.app_health(app_name) do
      {:ok, %{status: status, health: health_data}} ->
        # HTTP status based on app health
        http_status =
          case status do
            :healthy -> 200
            :degraded -> 206
            :unhealthy -> 503
            :unknown -> 503
          end

        conn
        |> put_status(http_status)
        |> json(%{
          status: "success",
          timestamp: DateTime.utc_now(),
          app: app_name,
          health_status: status,
          health: health_data
        })

      {:error, reason} ->
        Logger.warning("App health check failed for #{app_name}: #{inspect(reason)}")

        conn
        |> put_status(404)
        |> json(%{
          status: "error",
          timestamp: DateTime.utc_now(),
          app: app_name,
          error: %{
            type: "app_health_check_failed",
            details: inspect(reason)
          }
        })
    end
  end

  ## Recovery Endpoints

  @doc """
  Trigger recovery action for a specific application.

  Initiates automated recovery procedures via PlatformCoordinator.
  """
  @spec trigger_recovery(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def trigger_recovery(conn, %{"app" => app_name} = params) do
    Logger.info("Recovery triggered for app: #{app_name}")

    recovery_params = Map.drop(params, ["app"])

    case Health.trigger_recovery(app_name, recovery_params) do
      {:ok, recovery_result} ->
        json(conn, %{
          status: "success",
          timestamp: DateTime.utc_now(),
          recovery: recovery_result
        })

      {:error, reason} ->
        Logger.error("Recovery failed for #{app_name}: #{inspect(reason)}")

        conn
        |> put_status(422)
        |> json(%{
          status: "error",
          timestamp: DateTime.utc_now(),
          app: app_name,
          error: %{
            type: "recovery_failed",
            details: inspect(reason)
          }
        })
    end
  end

  ## Health Endpoint Discovery

  @doc """
  List all available health endpoints across the platform.

  Returns discovered health-related endpoints from all applications.
  """
  @spec health_endpoints(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def health_endpoints(conn, _params) do
    {:ok, endpoints} = Health.health_endpoints()

    json(conn, %{
      status: "success",
      timestamp: DateTime.utc_now(),
      health_endpoints: %{
        count: length(endpoints),
        endpoints: endpoints
      }
    })
  end

  ## Utility Actions

  @doc """
  Refresh health data across the platform.

  Forces a rescan of all health checks and updates cached data.
  """
  @spec refresh(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def refresh(conn, _params) do
    Logger.info("Health data refresh requested")

    try do
      # Trigger health refresh in PlatformCoordinator
      :ok = PrismaticHealth.PlatformCoordinator.start_monitoring()

      if Code.ensure_loaded?(PrismaticApi.Discovery.Registry) and
           function_exported?(PrismaticApi.Discovery.Registry, :rescan, 0) do
        PrismaticApi.Discovery.Registry.rescan()
      else
        :ok
      end

      json(conn, %{
        status: "success",
        timestamp: DateTime.utc_now(),
        message: "Health data refresh completed"
      })
    rescue
      error in [RuntimeError, Ecto.QueryError, ArgumentError] ->
        Logger.error("Health refresh failed: #{inspect(error)}")

        conn
        |> put_status(500)
        |> json(%{
          status: "error",
          timestamp: DateTime.utc_now(),
          error: %{
            type: "health_refresh_failed",
            details: Exception.message(error)
          }
        })
    end
  end

  ## OpenAPI Documentation Support

  @doc """
  Get OpenAPI schema definitions for health endpoints.

  Used by the auto-generated OpenAPI specification.
  """
  @spec openapi_schemas() :: map()
  def openapi_schemas do
    %{
      "HealthStatus" => %{
        type: :object,
        properties: %{
          status: %{type: :string, enum: ["healthy", "degraded", "unhealthy", "unknown"]},
          timestamp: %{type: :string, format: :"date-time"},
          health: %{type: :object}
        },
        required: [:status, :timestamp, :health]
      },
      "PlatformHealth" => %{
        type: :object,
        properties: %{
          overall_score: %{type: :number, minimum: 0.0, maximum: 1.0},
          tier_1: %{type: :object},
          tier_2: %{type: :object},
          tier_3: %{type: :object},
          tier_4: %{type: :object},
          tier_5: %{type: :object},
          critical_failures: %{type: :array, items: %{type: :string}},
          degraded_services: %{type: :array, items: %{type: :string}}
        },
        required: [:overall_score]
      },
      "DeploymentReadiness" => %{
        type: :object,
        properties: %{
          ready: %{type: :boolean},
          blocking_issues: %{
            type: :array,
            items: %{
              type: :object,
              properties: %{
                type: %{type: :string},
                message: %{type: :string},
                score: %{type: :number},
                threshold: %{type: :number}
              }
            }
          },
          tier1_score: %{type: :number},
          tier2_score: %{type: :number},
          overall_score: %{type: :number},
          recommendation: %{
            type: :string,
            enum: ["DEPLOY", "DEPLOY_WITH_CAUTION", "BLOCK", "EMERGENCY_BLOCK"]
          }
        },
        required: [:ready, :blocking_issues, :recommendation]
      },
      "RecoveryResult" => %{
        type: :object,
        properties: %{
          app: %{type: :string},
          recovery_initiated: %{type: :boolean},
          recovery_result: %{type: :object},
          timestamp: %{type: :string, format: :"date-time"}
        },
        required: [:app, :recovery_initiated, :timestamp]
      }
    }
  end
end
