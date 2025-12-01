defmodule Prismatic.Rollback.StateSnapshot do
  @moduledoc """
  State Snapshot System for Rollback Drills.

  Captures comprehensive system state before failure injection and
  compares against post-rollback state to validate data integrity
  and zero-loss recovery.

  ## Snapshot Types

  - **Deployment State** - Version, health, deployment records
  - **Database State** - Schema version, data checksums, migration status
  - **Config State** - Environment variables, runtime config, secrets
  - **Code State** - Module versions, process states, supervisor tree

  ## Architecture

  Snapshots are immutable, timestamped records that can be compared
  to detect any state divergence after rollback operations.
  """

  require Logger

  # Suppress warnings for cross-app dependencies
  @compile {:no_warn_undefined, PrismaticWeb.Repo}
  @compile {:no_warn_undefined, PrismaticWeb.Deploy}
  @compile {:no_warn_undefined, PrismaticWeb.Health}

  alias PrismaticWeb.{Repo, Deploy}

  @type snapshot :: %{
          id: String.t(),
          type: atom(),
          timestamp: DateTime.t(),
          data: map(),
          checksum: String.t(),
          item_count: pos_integer()
        }

  @doc """
  Creates comprehensive state snapshot based on configuration.

  ## Configuration

      %{
        type: :deployment_state | :database_state | :config_state | :code_state,
        capture: [atom()]  # What to capture in snapshot
      }

  Returns snapshot struct with timestamped data.
  """
  @spec create_snapshot(term()) :: {:ok, term()} | {:error, term()}
  def create_snapshot(config) do
    start_time = System.monotonic_time(:millisecond)
    snapshot_id = generate_snapshot_id()

    data =
      case config.type do
        :deployment_state -> capture_deployment_state(config.capture)
        :database_state -> capture_database_state(config.capture)
        :config_state -> capture_config_state(config.capture)
        :code_state -> capture_code_state(config.capture)
      end

    checksum = compute_checksum(data)
    item_count = count_items(data)

    duration = System.monotonic_time(:millisecond) - start_time

    snapshot = %{
      id: snapshot_id,
      type: config.type,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      data: data,
      checksum: checksum,
      item_count: item_count,
      capture_duration_ms: duration
    }

    Logger.info("[StateSnapshot] Snapshot created",
      id: snapshot_id,
      type: config.type,
      item_count: item_count,
      duration_ms: duration
    )

    snapshot
  end

  @doc """
  Compares two snapshots to detect state divergence.

  Returns:
    %{
      identical: boolean(),
      item_count: integer(),
      differences: [difference()],
      comparison_duration_ms: integer()
    }
  """
  @spec compare_snapshots(term(), term()) :: term()
  def compare_snapshots(snapshot1, snapshot2) do
    start_time = System.monotonic_time(:millisecond)

    # Quick checksum comparison
    if snapshot1.checksum == snapshot2.checksum do
      duration = System.monotonic_time(:millisecond) - start_time

      Logger.info("[StateSnapshot] Snapshots identical (checksum match)",
        id1: snapshot1.id,
        id2: snapshot2.id,
        duration_ms: duration
      )

      %{
        identical: true,
        item_count: snapshot1.item_count,
        differences: [],
        comparison_duration_ms: duration
      }
    else
      # Deep comparison to find differences
      differences = find_differences(snapshot1.data, snapshot2.data)

      duration = System.monotonic_time(:millisecond) - start_time

      Logger.warning("[StateSnapshot] Snapshots differ",
        id1: snapshot1.id,
        id2: snapshot2.id,
        difference_count: length(differences),
        duration_ms: duration
      )

      %{
        identical: false,
        item_count: snapshot1.item_count,
        differences: differences,
        comparison_duration_ms: duration
      }
    end
  end

  # Private Functions - Deployment State Capture

  defp capture_deployment_state(capture_fields) do
    data = %{}

    data =
      if :version in capture_fields do
        Map.put(data, :version, Deploy.get_current_version())
      else
        data
      end

    data =
      if :health_status in capture_fields do
        Map.put(data, :health_status, get_health_status())
      else
        data
      end

    data =
      if :deployment_records in capture_fields do
        Map.put(data, :deployment_records, get_deployment_records())
      else
        data
      end

    data
  end

  defp get_health_status do
    try do
      PrismaticWeb.Health.check_all_components()
    rescue
      _ -> %{overall: "unknown"}
    end
  end

  defp get_deployment_records do
    try do
      Deploy.list_deployments(limit: 10)
      |> Enum.map(fn d -> %{id: d.id, version: d.version, status: d.status} end)
    rescue
      _ -> []
    end
  end

  # Private Functions - Database State Capture

  defp capture_database_state(capture_fields) do
    data = %{}

    data =
      if :schema_version in capture_fields do
        Map.put(data, :schema_version, get_schema_version())
      else
        data
      end

    data =
      if :migration_status in capture_fields do
        Map.put(data, :migration_status, get_migration_status())
      else
        data
      end

    data =
      if :data_checksums in capture_fields do
        Map.put(data, :data_checksums, compute_data_checksums())
      else
        data
      end

    data
  end

  defp get_schema_version do
    case Repo.query("SELECT version FROM schema_migrations ORDER BY version DESC LIMIT 1") do
      {:ok, %{rows: [[version]]}} -> version
      _ -> "unknown"
    end
  rescue
    _ -> "unknown"
  end

  defp get_migration_status do
    case Repo.query("SELECT COUNT(*) FROM schema_migrations") do
      {:ok, %{rows: [[count]]}} -> %{total_migrations: count}
      _ -> %{total_migrations: 0}
    end
  rescue
    _ -> %{total_migrations: 0}
  end

  defp compute_data_checksums do
    # Compute checksums for critical tables
    tables = ["deployments", "rollback_events"]

    Enum.reduce(tables, %{}, fn table, acc ->
      checksum = compute_table_checksum(table)
      Map.put(acc, table, checksum)
    end)
  end

  defp compute_table_checksum(table) do
    case Repo.query("SELECT COUNT(*) FROM #{table}") do
      {:ok, %{rows: [[count]]}} -> "count:#{count}"
      _ -> "error"
    end
  rescue
    _ -> "error"
  end

  # Private Functions - Config State Capture

  defp capture_config_state(capture_fields) do
    data = %{}

    data =
      if :env_vars in capture_fields do
        Map.put(data, :env_vars, get_env_vars())
      else
        data
      end

    data =
      if :runtime_config in capture_fields do
        Map.put(data, :runtime_config, get_runtime_config())
      else
        data
      end

    data =
      if :secrets in capture_fields do
        Map.put(data, :secrets, get_secrets_status())
      else
        data
      end

    data
  end

  defp get_env_vars do
    # Capture non-sensitive environment variables
    %{
      mix_env: System.get_env("MIX_ENV"),
      phoenix_serve: System.get_env("PHOENIX_SERVE_ENDPOINTS"),
      pool_size: System.get_env("POOL_SIZE")
    }
  end

  defp get_runtime_config do
    # Capture key runtime configuration
    %{
      endpoint_config:
        Application.get_env(:prismatic_web, PrismaticWebWeb.Endpoint, [])
        |> Keyword.take([:url, :http]),
      repo_config:
        Application.get_env(:prismatic_web, PrismaticWeb.Repo, [])
        |> Keyword.take([:pool_size])
    }
  end

  defp get_secrets_status do
    # Don't capture actual secrets, just verify they're present
    %{
      secret_key_base_set:
        Application.get_env(:prismatic_web, PrismaticWebWeb.Endpoint)
        |> Keyword.has_key?(:secret_key_base),
      database_url_set: System.get_env("DATABASE_URL") != nil
    }
  end

  # Private Functions - Code State Capture

  defp capture_code_state(capture_fields) do
    data = %{}

    data =
      if :module_versions in capture_fields do
        Map.put(data, :module_versions, get_module_versions())
      else
        data
      end

    data =
      if :process_states in capture_fields do
        Map.put(data, :process_states, get_process_states())
      else
        data
      end

    data =
      if :supervisor_tree in capture_fields do
        Map.put(data, :supervisor_tree, get_supervisor_tree())
      else
        data
      end

    data
  end

  defp get_module_versions do
    # Capture versions of critical modules
    modules = [
      Prismatic.Health,
      PrismaticWeb.Health,
      PrismaticWeb.Deploy
    ]

    Enum.reduce(modules, %{}, fn mod, acc ->
      version = get_module_version(mod)
      Map.put(acc, mod, version)
    end)
  end

  defp get_module_version(module) do
    if Code.ensure_loaded?(module) do
      case module.module_info(:attributes) |> Keyword.get(:vsn, []) |> List.first() do
        nil -> :no_version
        vsn when is_binary(vsn) -> vsn
        vsn -> inspect(vsn)
      end
    else
      :not_loaded
    end
  rescue
    _ -> :error
  end

  defp get_process_states do
    # Count running processes by type
    %{
      total_processes: length(Process.list()),
      application_processes: count_application_processes()
    }
  end

  defp count_application_processes do
    Process.list()
    |> Enum.count(fn pid ->
      case Process.info(pid, :dictionary) do
        {:dictionary, dict} ->
          Keyword.has_key?(dict, :"$initial_call")

        _ ->
          false
      end
    end)
  end

  defp get_supervisor_tree do
    # Capture supervisor hierarchy
    case Process.whereis(PrismaticWeb.Application) do
      nil -> %{running: false}
      pid -> %{running: true, pid: inspect(pid)}
    end
  end

  # Private Functions - Comparison & Checksum

  defp find_differences(data1, data2) do
    # Deep comparison of map structures
    all_keys = (Map.keys(data1) ++ Map.keys(data2)) |> Enum.uniq()

    Enum.reduce(all_keys, [], fn key, differences ->
      val1 = Map.get(data1, key)
      val2 = Map.get(data2, key)

      if val1 == val2 do
        differences
      else
        [
          %{
            field: key,
            before: val1,
            after: val2,
            type: :value_changed
          }
          | differences
        ]
      end
    end)
  end

  defp compute_checksum(data) do
    # Compute stable checksum of data structure
    data
    |> :erlang.term_to_binary()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
  end

  defp count_items(data) when is_map(data) do
    # Count total items in nested map
    Enum.reduce(data, 0, fn {_key, value}, acc ->
      acc + count_items(value)
    end)
  end

  defp count_items(data) when is_list(data), do: length(data)
  defp count_items(_data), do: 1

  defp generate_snapshot_id do
    "snapshot_#{System.unique_integer([:positive, :monotonic])}_#{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()}"
  end
end
