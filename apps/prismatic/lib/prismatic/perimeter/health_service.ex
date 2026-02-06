defmodule Prismatic.Perimeter.HealthService do
  @moduledoc """
  Domain service for health checks.
  This isolates database-specific checks from the web layer.
  """

  @doc """
  Check database health by verifying the Ecto.Repo process is running.

  Returns:
  - {:ok, :healthy} if database is accessible
  - {:error, reason} if database is unavailable
  """
  def check_database_health do
    # Check if Prismatic.Repo is running (domain-specific check)
    case Process.whereis(Prismatic.Repo) do
      nil ->
        {:error, "Database connection pool not found"}

      _pid ->
        # Could add a simple query here to truly verify connectivity
        {:ok, :healthy}
    end
  rescue
    error ->
      {:error, "Database check failed: #{inspect(error)}"}
  end
end
