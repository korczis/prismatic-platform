defmodule PrismaticWeb.HealthController do
  @moduledoc """
  Operational health check endpoint for monitoring server availability.

  Returns 200 OK if server is responsive, with basic component health status.
  This is separate from the documentation health checker (`Docs.HealthController`).
  """

  use PrismaticWeb, :controller

  def health(conn, _params) do
    health_status = %{
      status: "healthy",
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      components: %{
        web_server: %{status: "healthy"},
        database: check_database(),
        ets_tables: check_ets_tables(),
        supervisors: check_supervisors(),
        pubsub: check_pubsub()
      },
      version: Application.spec(:prismatic_web, :vsn) |> to_string()
    }

    overall_healthy = all_healthy?(health_status)
    status_code = if overall_healthy, do: 200, else: 503

    conn
    |> put_status(status_code)
    |> json(health_status)
  end

  defp check_database do
    case Prismatic.Repo.query("SELECT 1", [], timeout: 1000) do
      {:ok, _} -> %{status: "healthy"}
      {:error, reason} -> %{status: "unhealthy", reason: inspect(reason)}
    end
  rescue
    error -> %{status: "unhealthy", reason: Exception.message(error)}
  end

  defp check_ets_tables do
    required_tables = [:rbac_data, :user_roles, :user_permissions]

    statuses =
      Enum.map(required_tables, fn table ->
        case :ets.info(table) do
          :undefined -> {table, %{status: "missing"}}
          info when is_list(info) -> {table, %{status: "healthy", size: info[:size]}}
        end
      end)
      |> Map.new()

    all_healthy = Enum.all?(statuses, fn {_table, %{status: status}} -> status == "healthy" end)

    %{
      status: if(all_healthy, do: "healthy", else: "degraded"),
      tables: statuses
    }
  end

  defp check_supervisors do
    supervisors = [
      Prismatic.Application,
      PrismaticWeb.Endpoint,
      Prismatic.Repo
    ]

    statuses =
      Enum.map(supervisors, fn sup ->
        status = if Process.whereis(sup), do: %{status: "running"}, else: %{status: "stopped"}
        {sup, status}
      end)
      |> Map.new()

    all_running = Enum.all?(statuses, fn {_sup, %{status: status}} -> status == "running" end)

    %{
      status: if(all_running, do: "healthy", else: "critical"),
      supervisors: statuses
    }
  end

  defp check_pubsub do
    case Process.whereis(Prismatic.PubSub) do
      nil -> %{status: "stopped"}
      _pid -> %{status: "healthy"}
    end
  end

  defp all_healthy?(%{components: components}) do
    Enum.all?(components, fn
      {:web_server, %{status: status}} -> status == "healthy"
      {_key, %{status: status}} -> status in ["healthy", "running"]
      _ -> true
    end)
  end
end
