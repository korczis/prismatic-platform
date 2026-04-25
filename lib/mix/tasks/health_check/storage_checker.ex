defmodule Mix.Tasks.Health.Check.StorageChecker do
  @moduledoc """
  Storage system health checker for the doctor task.

  Validates all storage adapters and underlying systems:
  - PostgreSQL database connectivity
  - Redis cache functionality
  - ETS tables health
  - Meilisearch search engine
  - KuzuDB graph database
  """

  def check_all(opts) do
    [
      check_database(opts),
      check_redis(opts),
      check_ets(opts),
      check_meilisearch(opts),
      check_kuzudb(opts)
    ]
    |> List.flatten()
  end

  def check_database(_opts) do
    try do
      case Ecto.Adapters.SQL.query(Prismatic.Repo, "SELECT 1 as health_check", []) do
        {:ok, %{rows: [[1]]}} ->
          %{
            name: "PostgreSQL Database",
            status: :ok,
            message: "Database connectivity confirmed"
          }

        {:error, reason} ->
          %{
            name: "PostgreSQL Database",
            status: :error,
            message: "Database query failed",
            details: inspect(reason)
          }
      end
    rescue
      error ->
        %{
          name: "PostgreSQL Database",
          status: :critical,
          message: "Database connection failed",
          details: inspect(error)
        }
    end
  end

  def check_redis(_opts) do
    try do
      case Redix.command(:redix, ["PING"]) do
        {:ok, "PONG"} ->
          %{
            name: "Redis Cache",
            status: :ok,
            message: "Redis responding normally"
          }

        {:error, reason} ->
          %{
            name: "Redis Cache",
            status: :error,
            message: "Redis command failed",
            details: inspect(reason)
          }
      end
    rescue
      error ->
        %{
          name: "Redis Cache",
          status: :critical,
          message: "Redis connection failed",
          details: inspect(error)
        }
    end
  end

  def check_ets(_opts) do
    try do
      # Check critical ETS tables exist
      critical_tables = [
        :prismatic_cache,
        :agent_registry,
        :feature_flags
      ]

      table_checks =
        Enum.map(critical_tables, fn table_name ->
          case :ets.info(table_name) do
            :undefined ->
              %{
                name: "ETS Table: #{table_name}",
                status: :warning,
                message: "Table not found (may not be created yet)"
              }

            info when is_list(info) ->
              size = Keyword.get(info, :size, 0)

              %{
                name: "ETS Table: #{table_name}",
                status: :ok,
                message: "Table healthy (#{size} entries)"
              }
          end
        end)

      # Overall ETS system check
      all_tables = :ets.all()
      system_check = %{
        name: "ETS System",
        status: :ok,
        message: "#{length(all_tables)} ETS tables active"
      }

      [system_check | table_checks]
    rescue
      error ->
        [
          %{
            name: "ETS System",
            status: :critical,
            message: "ETS system check failed",
            details: inspect(error)
          }
        ]
    end
  end

  def check_meilisearch(_opts) do
    try do
      # Try to connect to Meilisearch
      case HTTPoison.get("http://localhost:7700/health", [], timeout: 5000) do
        {:ok, %{status_code: 200}} ->
          %{
            name: "Meilisearch",
            status: :ok,
            message: "Search engine healthy"
          }

        {:ok, %{status_code: status_code}} ->
          %{
            name: "Meilisearch",
            status: :warning,
            message: "Search engine responding with status #{status_code}"
          }

        {:error, %{reason: :econnrefused}} ->
          %{
            name: "Meilisearch",
            status: :warning,
            message: "Search engine not running (service may be down)"
          }

        {:error, reason} ->
          %{
            name: "Meilisearch",
            status: :error,
            message: "Search engine connection failed",
            details: inspect(reason)
          }
      end
    rescue
      error ->
        %{
          name: "Meilisearch",
          status: :critical,
          message: "Search engine check failed",
          details: inspect(error)
        }
    end
  end

  def check_kuzudb(_opts) do
    try do
      # Check if KuzuDB process is accessible
      # This is a placeholder - actual implementation depends on KuzuDB integration
      case Process.whereis(Prismatic.Storage.KuzuDB) do
        nil ->
          %{
            name: "KuzuDB",
            status: :warning,
            message: "Graph database process not found (may not be started)"
          }

        _pid ->
          %{
            name: "KuzuDB",
            status: :ok,
            message: "Graph database process active"
          }
      end
    rescue
      error ->
        %{
          name: "KuzuDB",
          status: :critical,
          message: "Graph database check failed",
          details: inspect(error)
        }
    end
  end
end
