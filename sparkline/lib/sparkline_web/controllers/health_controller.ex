defmodule SparklineWeb.HealthController do
  @moduledoc """
  Health check endpoints for monitoring and orchestration.
  """

  use SparklineWeb, :controller

  alias Sparkline.Services.HealthCheck

  def health(conn, _params) do
    case HealthCheck.status() do
      %{status: :healthy} = status ->
        json(conn, %{
          status: "healthy",
          timestamp: DateTime.utc_now(),
          checks: status.checks,
          uptime: status.uptime
        })

      %{status: :unhealthy} = status ->
        conn
        |> put_status(:service_unavailable)
        |> json(%{
          status: "unhealthy",
          timestamp: DateTime.utc_now(),
          failures: status.failures,
          checks: status.checks,
          uptime: status.uptime
        })

      _ ->
        conn
        |> put_status(:internal_server_error)
        |> json(%{
          status: "unknown",
          timestamp: DateTime.utc_now()
        })
    end
  end

  def ready(conn, _params) do
    if HealthCheck.ready?() do
      json(conn, %{
        ready: true,
        timestamp: DateTime.utc_now()
      })
    else
      conn
      |> put_status(:service_unavailable)
      |> json(%{
        ready: false,
        timestamp: DateTime.utc_now()
      })
    end
  end

  def liveness(conn, _params) do
    # Simple liveness check - if we can respond, we're alive
    json(conn, %{
      alive: true,
      timestamp: DateTime.utc_now()
    })
  end

  def metrics(conn, _params) do
    # Basic metrics endpoint
    memory = :erlang.memory()

    system_info = %{
      otp_release: :erlang.system_info(:otp_release),
      version: :erlang.system_info(:version),
      process_count: :erlang.system_info(:process_count),
      port_count: :erlang.system_info(:port_count)
    }

    json(conn, %{
      memory: %{
        total_mb: Float.round(Keyword.get(memory, :total, 0) / 1024 / 1024, 2),
        processes_mb: Float.round(Keyword.get(memory, :processes, 0) / 1024 / 1024, 2),
        system_mb: Float.round(Keyword.get(memory, :system, 0) / 1024 / 1024, 2),
        atom_mb: Float.round(Keyword.get(memory, :atom, 0) / 1024 / 1024, 2),
        ets_mb: Float.round(Keyword.get(memory, :ets, 0) / 1024 / 1024, 2),
        binary_mb: Float.round(Keyword.get(memory, :binary, 0) / 1024 / 1024, 2)
      },
      system: system_info,
      timestamp: DateTime.utc_now()
    })
  end

  def version(conn, _params) do
    json(conn, %{
      version: Application.spec(:sparkline, :vsn) |> to_string(),
      environment: Application.get_env(:sparkline, :environment, "development"),
      build_time: Application.get_env(:sparkline, :build_time, "unknown"),
      git_sha: Application.get_env(:sparkline, :git_sha, "unknown")
    })
  end
end
