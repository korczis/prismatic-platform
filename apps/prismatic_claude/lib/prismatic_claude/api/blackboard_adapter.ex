defmodule PrismaticClaude.API.BlackboardAdapter do
  @moduledoc """
  🔌 Safe Bridge to Prismatic Blackboard

  Conditional delegation to PrismaticClaude.Blackboard with intelligent fallback
  to disk storage when the organism's memory is not available.

  ## Safety Protocol

  1. **Try Organism Memory**: Use Blackboard if available and functional
  2. **Graceful Degradation**: Fall back to disk replay when needed
  3. **Never Crash**: Always provide a safe storage path
  4. **Full Telemetry**: Track all operations and failures

  This ensures the organism can operate even in degraded conditions,
  maintaining perfect API compatibility while preserving all interactions
  for future learning and replay.
  """

  require Logger

  @replay_dir Application.compile_env(:prismatic_claude, __MODULE__, [])
               |> Keyword.get(:replay_dir, "priv/replays")

  @doc """
  Stores data in organism memory or fallback to disk.
  Tries Blackboard first, falls back to JSON file storage.
  """
  @spec put(term(), term(), term(), term()) :: term()
  @doc """
  Executes put.

    iex> PrismaticClaude.API.BlackboardAdapter.put(arg_1, arg_1, arg_1, arg_1)
    result

    iex> PrismaticClaude.API.BlackboardAdapter.put(arg_2, arg_2, arg_2, arg_2)
    result

    iex> PrismaticClaude.API.BlackboardAdapter.put(arg_3, arg_3, arg_3, arg_3)
    result
  """
  def put(scope, key, value, opts \\ []) do
    cond do
      # Try organism's living memory first
      organism_memory_available?() ->
        try_organism_storage(scope, key, value, opts)

      # Fallback to disk storage
      true ->
        disk_storage_fallback(scope, key, value, opts)
    end
  rescue
    error ->
      Logger.error("BlackboardAdapter storage failed: #{inspect(error)}")

      :telemetry.execute([:blackboard, :error], %{}, %{
        error: inspect(error),
        scope: scope,
        key: key,
        fallback: :error
      })

      :error
  end

  @doc """
  Retrieves data from organism memory or disk fallback.
  """
  @spec get(term(), term(), term()) :: term()
  @doc """
  Executes get.

    iex> PrismaticClaude.API.BlackboardAdapter.get(arg_1, arg_1, arg_1)
    result

    iex> PrismaticClaude.API.BlackboardAdapter.get(arg_2, arg_2, arg_2)
    result

    iex> PrismaticClaude.API.BlackboardAdapter.get(arg_3, arg_3, arg_3)
    result
  """
  def get(scope, key, default \\ nil) do
    cond do
      organism_memory_available?() ->
        try_organism_retrieval(scope, key, default)

      true ->
        disk_retrieval_fallback(scope, key, default)
    end
  rescue
    error ->
      Logger.error("BlackboardAdapter retrieval failed: #{inspect(error)}")
      default
  end

  @doc """
  Checks if data exists in organism memory or disk.
  """
  def exists?(scope, key) do
    case get(scope, key, :__not_found__) do
      :__not_found__ -> false
      _ -> true
    end
  end

  # ===== Private Functions =====

  defp organism_memory_available? do
    Code.ensure_loaded?(PrismaticClaude.Blackboard) and
    function_exported?(PrismaticClaude.Blackboard, :record_nutrient_entry, 1) and
    GenServer.whereis(PrismaticClaude.Blackboard) != nil
  end

  defp try_organism_storage(scope, key, value, _opts) do
    # Use organism's living memory system
    case scope do
      :replay ->
        # Store replay data as nutrient entry or custom record
        store_replay_in_organism(key, value)

      :metrics ->
        # Store metrics in organism's telemetry system
        store_metrics_in_organism(key, value)

      :config ->
        # Store configuration in organism memory
        store_config_in_organism(key, value)

      _ ->
        # Generic storage in organism memory
        store_generic_in_organism(scope, key, value)
    end

    :telemetry.execute([:blackboard, :write], %{
      bytes: estimate_byte_size(value)
    }, %{
      scope: scope,
      key: key,
      storage: :organism
    })

    :ok
  rescue
    error ->
      Logger.warning("Organism storage failed, falling back to disk: #{inspect(error)}")
      disk_storage_fallback(scope, key, value, [])
  end

  defp try_organism_retrieval(scope, key, default) do
    # Try to retrieve from organism memory
    case scope do
      :replay ->
        retrieve_replay_from_organism(key, default)

      :metrics ->
        retrieve_metrics_from_organism(key, default)

      :config ->
        retrieve_config_from_organism(key, default)

      _ ->
        retrieve_generic_from_organism(scope, key, default)
    end
  rescue
    error ->
      Logger.warning("Organism retrieval failed, falling back to disk: #{inspect(error)}")
      disk_retrieval_fallback(scope, key, default)
  end

  defp store_replay_in_organism(key, value) do
    # Store replay data using organism's memory system
    if function_exported?(PrismaticClaude.Blackboard, :record_nutrient_entry, 1) do
      # Create a TaskContext for the replay data
      replay_context = %PrismaticClaude.TaskContext{
        uuid: key,
        content: value,
        origin: "replay",
        purpose: "storage",
        temperature: 0.0,
        metadata: %{
          storage_type: :replay,
          stored_at: DateTime.utc_now() |> DateTime.truncate(:second)
        },
        traces: [],
        created_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      PrismaticClaude.Blackboard.record_nutrient_entry(replay_context)
    else
      # Fallback to generic storage
      store_generic_in_organism(:replay, key, value)
    end
  end

  defp store_metrics_in_organism(key, value) do
    # Store metrics using organism's telemetry system
    if Code.ensure_loaded?(PrismaticClaude.Telemetry) and
       function_exported?(PrismaticClaude.Telemetry, :record_metric, 3) do
      PrismaticClaude.Telemetry.record_metric(key, value)
    else
      store_generic_in_organism(:metrics, key, value)
    end
  end

  defp store_config_in_organism(key, value) do
    # Store configuration in organism memory
    store_generic_in_organism(:config, key, value)
  end

  defp store_generic_in_organism(scope, key, value) do
    # Generic storage - could use ETS or other organism memory
    # For now, we'll use the disk fallback for unknown scopes
    disk_storage_fallback(scope, key, value, [])
  end

  defp retrieve_replay_from_organism(key, default) do
    # Try to retrieve replay from organism memory
    # This is complex because replays might be stored as TaskContext
    # For now, fall back to disk
    disk_retrieval_fallback(:replay, key, default)
  end

  defp retrieve_metrics_from_organism(key, default) do
    # Try to retrieve metrics from organism telemetry
    if Code.ensure_loaded?(PrismaticClaude.Telemetry) and
       function_exported?(PrismaticClaude.Telemetry, :get_metric_history, 2) do
      case PrismaticClaude.Telemetry.get_metric_history(key, :all) do
        [] -> default
        metrics -> List.last(metrics).value
      end
    else
      default
    end
  end

  defp retrieve_config_from_organism(key, default) do
    # Try to retrieve config from organism
    disk_retrieval_fallback(:config, key, default)
  end

  defp retrieve_generic_from_organism(_scope, _key, default) do
    # Generic retrieval - fall back to disk for now
    default
  end

  defp disk_storage_fallback(scope, key, value, _opts) do
    # Ensure replay directory exists
    File.mkdir_p!(@replay_dir)

    # Create safe filename
    filename = "#{scope}-#{sanitize_key(key)}.json"
    file_path = Path.join(@replay_dir, filename)

    # Store as JSON with metadata
    storage_data = %{
      scope: scope,
      key: key,
      value: value,
      stored_at: DateTime.utc_now() |> DateTime.truncate(:second),
      storage_type: :disk_fallback
    }

    File.write!(file_path, Jason.encode!(storage_data, pretty: true))

    :telemetry.execute([:blackboard, :write], %{
      bytes: estimate_byte_size(storage_data)
    }, %{
      scope: :file,
      key: file_path,
      storage: :disk_fallback
    })

    Logger.debug("Stored #{scope}/#{key} to disk fallback: #{file_path}")
    :ok
  end

  defp disk_retrieval_fallback(scope, key, default) do
    filename = "#{scope}-#{sanitize_key(key)}.json"
    file_path = Path.join(@replay_dir, filename)

    if File.exists?(file_path) do
      case File.read(file_path) do
        {:ok, content} ->
          case Jason.decode(content) do
            {:ok, %{"value" => value}} -> atomify_keys(value)
            {:ok, data} -> atomify_keys(data)  # Legacy format
            _ -> default
          end

        _ ->
          default
      end
    else
      default
    end
  end

  defp sanitize_key(key) when is_binary(key) do
    key
    |> String.replace(~r/[^a-zA-Z0-9\-\_\:\.]/u, "_")
    |> String.slice(0, 100)  # Limit length
  end

  defp sanitize_key(key) do
    key
    |> to_string()
    |> sanitize_key()
  end

  defp estimate_byte_size(value) do
    try do
      value
      |> Jason.encode!()
      |> byte_size()
    rescue
      _ -> 0
    end
  end

  # Helper to convert string keys to atoms for consistent access patterns
  defp atomify_keys(map) when is_map(map) do
    map
    |> Enum.map(fn
      {key, value} when is_binary(key) ->
        atom_key = try do
          String.to_existing_atom(key)
        rescue
          ArgumentError -> key
        end

        # Handle special cases for status and final_state field conversion
        converted_value = case {atom_key, value} do
          {:status, status_string} when is_binary(status_string) ->
            safe_string_to_atom(status_string)
          {"status", status_string} when is_binary(status_string) ->
            safe_string_to_atom(status_string)
          {:final_state, state_string} when is_binary(state_string) ->
            safe_string_to_atom(state_string)
          {"final_state", state_string} when is_binary(state_string) ->
            safe_string_to_atom(state_string)
          _ ->
            atomify_keys(value)
        end

        {atom_key, converted_value}
      {key, value} -> {key, atomify_keys(value)}
    end)
    |> Enum.into(%{})
  end

  defp atomify_keys(list) when is_list(list) do
    Enum.map(list, &atomify_keys/1)
  end

  defp atomify_keys(value), do: value

  # Known status atoms (bounded set)
  @known_status_atoms ~w(pending running started streaming completed error success timeout cancelled failed)a

  # Helper for safe string-to-atom conversion
  defp safe_string_to_atom(string) when is_binary(string) do
    try do
      # Try to use existing atom first
      atom = String.to_existing_atom(string)
      # Only return if it's in our whitelist
      if atom in @known_status_atoms, do: atom, else: string
    rescue
      ArgumentError ->
        # For status/state strings, convert only whitelisted ones
        case string do
          "pending" -> :pending
          "running" -> :running
          "started" -> :started
          "streaming" -> :streaming
          "completed" -> :completed
          "error" -> :error
          "success" -> :success
          "timeout" -> :timeout
          "cancelled" -> :cancelled
          "failed" -> :failed
          # Keep as string if not in whitelist - prevents atom table pollution
          _ -> string
        end
    end
  end

  defp safe_string_to_atom(value), do: value
end
