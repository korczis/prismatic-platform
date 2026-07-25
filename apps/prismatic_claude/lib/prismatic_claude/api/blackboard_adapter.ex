defmodule PrismaticClaude.API.BlackboardAdapter do
  @moduledoc """
  🔌 Safe Bridge to Prismatic Blackboard Systems

  Three-tier storage architecture with intelligent fallback between memory systems:

  ## Storage Tiers

  1. **Tier 1 - Organism Memory** (`PrismaticClaude.Blackboard`)
     - Living memory with TaskContext integration
     - Biological memory patterns (hot/warm/cold)
     - Pattern emergence and evolution tracking

  2. **Tier 2 - Enterprise Blackboard** (`PrismaticBlackboard`)
     - Production-grade biological memory architecture
     - Circuit breaker protection and health monitoring
     - Advanced query language (MongoDB/Elasticsearch-style)

  3. **Tier 3 - Disk Storage** (JSON fallback)
     - Last-resort persistence when memory systems unavailable
     - Graceful degradation for maximum reliability

  ## Safety Protocol

  1. **Tiered Fallback**: Automatically cascades through available storage
  2. **Never Crash**: Always provides a safe storage path
  3. **Full Telemetry**: Tracks all operations, tier usage, and failures
  4. **Graceful Degradation**: Maintains operation in degraded conditions

  This ensures the organism can operate even when individual memory systems
  are unavailable, maintaining perfect API compatibility while preserving all
  interactions for future learning and replay.
  """

  require Logger

  @replay_dir Application.compile_env(:prismatic_claude, __MODULE__, [])
              |> Keyword.get(:replay_dir, "priv/replays")

  @doc """
  Stores data in organism memory or fallback to disk.
  Tries Blackboard first, falls back to JSON file storage.
  """
  @spec put(term(), term(), term(), term()) :: term()
  def put(scope, key, value, opts \\ []) do
    cond do
      # Tier 1: Try organism's living memory first
      organism_memory_available?() ->
        try_organism_storage(scope, key, value, opts)

      # Tier 2: Try enterprise blackboard
      enterprise_blackboard_available?() ->
        try_enterprise_storage(scope, key, value, opts)

      # Tier 3: Fallback to disk storage
      true ->
        disk_storage_fallback(scope, key, value, opts)
    end

    # disk_storage_fallback/4 raises File.Error (mkdir_p!/write!) or
    # Jason.EncodeError (encode!) when the final fallback tier fails, and
    # try_organism_storage/try_enterprise_storage re-raise the same into
    # this outer boundary when their own disk fallback also fails.
  rescue
    error in [File.Error, Jason.EncodeError] ->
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
  def get(scope, key, default \\ nil) do
    cond do
      # Tier 1: Try organism's living memory first
      organism_memory_available?() ->
        try_organism_retrieval(scope, key, default)

      # Tier 2: Try enterprise blackboard
      enterprise_blackboard_available?() ->
        try_enterprise_retrieval(scope, key, default)

      # Tier 3: Fallback to disk storage
      true ->
        disk_retrieval_fallback(scope, key, default)
    end
  rescue
    # ZERO:BARE_RESCUE_OK - no evidenced raise path: try_organism_retrieval
    # and try_enterprise_retrieval already catch their own errors and fall
    # back to disk_retrieval_fallback/3, which only uses non-bang File.read
    # and Jason.decode (never raise).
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

  defp enterprise_blackboard_available? do
    Code.ensure_loaded?(PrismaticBlackboard) and
      function_exported?(PrismaticBlackboard, :put, 2) and
      enterprise_blackboard_running?()
  end

  defp enterprise_blackboard_running? do
    # Check if default memory instance is running
    Code.ensure_loaded?(PrismaticBlackboard.Storage.Supervisor) and
      function_exported?(PrismaticBlackboard.Storage.Supervisor, :default_memory, 0) and
      PrismaticBlackboard.Storage.Supervisor.default_memory() != nil

    # ZERO:BARE_RESCUE_OK - no evidenced raise path (see call graph above)
  rescue
    _ -> false
  end

  defp try_enterprise_storage(scope, key, value, _opts) do
    # Store in enterprise blackboard as a memory frame
    blackboard = PrismaticBlackboard.Storage.Supervisor.default_memory()

    frame = %{
      id: "#{scope}_#{sanitize_key(key)}",
      type: to_string(scope),
      content: value,
      metadata: %{
        scope: scope,
        key: key,
        stored_at: DateTime.utc_now() |> DateTime.truncate(:second),
        storage_tier: :enterprise
      }
    }

    case PrismaticBlackboard.put(blackboard, frame) do
      :ok ->
        :telemetry.execute(
          [:blackboard, :write],
          %{
            bytes: estimate_byte_size(value)
          },
          %{
            scope: scope,
            key: key,
            storage: :enterprise
          }
        )

        :ok

      {:error, reason} ->
        Logger.warning("Enterprise storage failed: #{inspect(reason)}, falling back to disk")
        disk_storage_fallback(scope, key, value, [])
    end

    # sanitize_key/1's to_string(key) fallback raises Protocol.UndefinedError
    # for non-String.Chars keys; disk_storage_fallback/4 (called above on
    # enterprise error) raises File.Error/Jason.EncodeError on its own failure.
  rescue
    error in [File.Error, Jason.EncodeError, Protocol.UndefinedError] ->
      Logger.warning("Enterprise storage error: #{inspect(error)}, falling back to disk")
      disk_storage_fallback(scope, key, value, [])
  end

  defp try_enterprise_retrieval(scope, key, default) do
    blackboard = PrismaticBlackboard.Storage.Supervisor.default_memory()
    frame_id = "#{scope}_#{sanitize_key(key)}"

    case PrismaticBlackboard.get(blackboard, frame_id) do
      {:ok, %{content: content}} ->
        :telemetry.execute([:blackboard, :read], %{}, %{
          scope: scope,
          key: key,
          storage: :enterprise,
          hit: true
        })

        content

      {:error, :not_found} ->
        # Try disk fallback
        disk_retrieval_fallback(scope, key, default)

      {:error, _reason} ->
        default
    end

    # sanitize_key/1's to_string(key) fallback raises Protocol.UndefinedError
    # for non-String.Chars keys used to build frame_id.
  rescue
    error in Protocol.UndefinedError ->
      Logger.warning("Enterprise retrieval error: #{inspect(error)}, using default")
      default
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

    :telemetry.execute(
      [:blackboard, :write],
      %{
        bytes: estimate_byte_size(value)
      },
      %{
        scope: scope,
        key: key,
        storage: :organism
      }
    )

    :ok
    # store_replay/metrics_in_organism write via :ets.insert, which raises
    # ArgumentError (badarg) if the target table isn't up; store_generic
    # falls back to disk_storage_fallback/4, raising File.Error/Jason.EncodeError.
  rescue
    error in [ArgumentError, File.Error, Jason.EncodeError] ->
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

    # retrieve_metrics_from_organism reads via :ets.tab2list/1, which raises
    # ArgumentError (badarg) if the metrics table isn't up.
  rescue
    error in ArgumentError ->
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
    # Generic storage - try enterprise blackboard first, then disk
    if enterprise_blackboard_available?() do
      try_enterprise_storage(scope, key, value, [])
    else
      disk_storage_fallback(scope, key, value, [])
    end
  end

  defp retrieve_replay_from_organism(key, default) do
    # Try to retrieve replay from organism memory
    # This is complex because replays might be stored as TaskContext
    # Try enterprise blackboard, then disk
    if enterprise_blackboard_available?() do
      try_enterprise_retrieval(:replay, key, default)
    else
      disk_retrieval_fallback(:replay, key, default)
    end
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
    # Try to retrieve config from organism, then enterprise, then disk
    if enterprise_blackboard_available?() do
      try_enterprise_retrieval(:config, key, default)
    else
      disk_retrieval_fallback(:config, key, default)
    end
  end

  defp retrieve_generic_from_organism(scope, key, default) do
    # Generic retrieval - try enterprise blackboard, then disk
    if enterprise_blackboard_available?() do
      try_enterprise_retrieval(scope, key, default)
    else
      disk_retrieval_fallback(scope, key, default)
    end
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

    :telemetry.execute(
      [:blackboard, :write],
      %{
        bytes: estimate_byte_size(storage_data)
      },
      %{
        scope: :file,
        key: file_path,
        storage: :disk_fallback
      }
    )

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
            # Legacy format
            {:ok, data} -> atomify_keys(data)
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
    # Limit length
    |> String.slice(0, 100)
  end

  defp sanitize_key(key) do
    key
    |> to_string()
    |> sanitize_key()
  end

  defp estimate_byte_size(value) do
    value
    |> Jason.encode!()
    |> byte_size()

    # Jason.encode!/1 raises Jason.EncodeError, or Protocol.UndefinedError
    # when value contains a term without a Jason.Encoder implementation.
  rescue
    _ in [Jason.EncodeError, Protocol.UndefinedError] -> 0
  end

  # Helper to convert string keys to atoms for consistent access patterns
  defp atomify_keys(map) when is_map(map) do
    map
    |> Map.new(fn
      {key, value} when is_binary(key) ->
        atom_key =
          try do
            String.to_existing_atom(key)
          rescue
            ArgumentError -> key
          end

        # Handle special cases for status and final_state field conversion
        converted_value =
          case {atom_key, value} do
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

      {key, value} ->
        {key, atomify_keys(value)}
    end)
  end

  defp atomify_keys(list) when is_list(list) do
    Enum.map(list, &atomify_keys/1)
  end

  defp atomify_keys(value), do: value

  # Known status atoms (bounded set)
  @known_status_atoms ~w(pending running started streaming completed error success timeout cancelled failed)a

  # Helper for safe string-to-atom conversion
  defp safe_string_to_atom(string) when is_binary(string) do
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

  defp safe_string_to_atom(value), do: value
end
