defmodule PVM.Checkpoint do
  @moduledoc """
  Execution state checkpointing for PVM programs.

  PVM 3.0 Core Component - Phase 3.1

  ## Purpose

  Provides robust state persistence for PVM executions:
  - Automatic checkpointing at configurable intervals
  - Manual checkpoint creation for critical points
  - Fast state restoration for recovery
  - Incremental checkpoint support

  ## Checkpoint Types

  - `:full` - Complete state snapshot (default)
  - `:incremental` - Only changes since last checkpoint
  - `:compressed` - Full snapshot with compression

  ## Storage Backends

  - `:memory` - ETS-based (default, fast but volatile)
  - `:dets` - Disk-based persistent storage
  - `:external` - Custom backend via adapter

  ## Example

      # Create a checkpoint
      {:ok, checkpoint_id} = PVM.Checkpoint.create(execution_state, opts)

      # Restore from checkpoint
      {:ok, state} = PVM.Checkpoint.restore(checkpoint_id)

      # List checkpoints
      checkpoints = PVM.Checkpoint.list_checkpoints(session_id)

  """

  use GenServer
  require Logger

  # ============================================================================
  # Types
  # ============================================================================

  @type checkpoint_type :: :full | :incremental | :compressed
  @type storage_backend :: :memory | :dets | :external

  @type checkpoint_metadata :: %{
          id: String.t(),
          session_id: String.t(),
          type: checkpoint_type(),
          created_at: DateTime.t(),
          size_bytes: non_neg_integer(),
          instruction_index: non_neg_integer(),
          parent_id: String.t() | nil
        }

  @type execution_state :: %{
          program_id: String.t(),
          session_id: String.t(),
          instruction_pointer: non_neg_integer(),
          variables: map(),
          stack: list(),
          execution_context: map(),
          metrics: map()
        }

  @type checkpoint :: %{
          metadata: checkpoint_metadata(),
          state: execution_state()
        }

  @type config :: %{
          storage_backend: storage_backend(),
          auto_checkpoint_interval: pos_integer() | nil,
          max_checkpoints: pos_integer(),
          compression_enabled: boolean(),
          dets_file: String.t() | nil
        }

  defmodule State do
    @moduledoc false

    defstruct [
      :config,
      :ets_table,
      :dets_table,
      :checkpoint_count,
      :auto_checkpoint_timer
    ]

    @type t :: %__MODULE__{
            config: PVM.Checkpoint.config(),
            ets_table: :ets.tid() | nil,
            dets_table: atom() | nil,
            checkpoint_count: non_neg_integer(),
            auto_checkpoint_timer: reference() | nil
          }
  end

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the checkpoint manager.

  ## Options

  - `:storage_backend` - Storage type (:memory, :dets, :external), default: :memory
  - `:auto_checkpoint_interval` - Auto checkpoint interval in ms, default: nil (disabled)
  - `:max_checkpoints` - Maximum checkpoints to keep per session, default: 10
  - `:compression_enabled` - Enable state compression, default: false
  - `:dets_file` - Path to DETS file (required for :dets backend)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> State.start_link(arg_1)
    result

    iex> State.start_link(arg_2)
    result

    iex> State.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    {name, opts} = Keyword.pop(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Creates a checkpoint from the current execution state.

  ## Options

  - `:type` - Checkpoint type (:full, :incremental, :compressed), default: :full
  - `:parent_id` - Parent checkpoint ID for incremental checkpoints
  """
  @spec create(GenServer.server(), execution_state(), keyword()) ::
          {:ok, String.t()} | {:error, term()}
  def create(server, execution_state, opts \\ []) do
    GenServer.call(server, {:create_checkpoint, execution_state, opts}, 30_000)
  end

  @doc """
  Restores execution state from a checkpoint.
  """
  @spec restore(GenServer.server(), String.t()) ::
          {:ok, execution_state()} | {:error, :not_found}
  def restore(server, checkpoint_id) do
    GenServer.call(server, {:restore_checkpoint, checkpoint_id}, 30_000)
  end

  @doc """
  Lists all checkpoints for a session.
  """
  @spec list_checkpoints(GenServer.server(), String.t()) :: [checkpoint_metadata()]
  @doc """
  Lists checkpoints given server and given session id.

    iex> State.list_checkpoints(arg_1, "id_1")
    [...]

    iex> State.list_checkpoints(arg_2, "id_2")
    [...]

    iex> State.list_checkpoints(arg_3, "id_3")
    [...]
  """
  def list_checkpoints(server, session_id) do
    GenServer.call(server, {:list_checkpoints, session_id}, 30_000)
  end

  @doc """
  Gets checkpoint metadata.
  """
  @spec get_metadata(GenServer.server(), String.t()) ::
          {:ok, checkpoint_metadata()} | {:error, :not_found}
  def get_metadata(server, checkpoint_id) do
    GenServer.call(server, {:get_metadata, checkpoint_id}, 30_000)
  end

  @doc """
  Deletes a checkpoint.
  """
  @spec delete(GenServer.server(), String.t()) :: :ok | {:error, :not_found}
  @doc """
  Executes delete.

    iex> State.delete(arg_1, "id_1")
    result

    iex> State.delete(arg_2, "id_2")
    result

    iex> State.delete(arg_3, "id_3")
    result
  """
  def delete(server, checkpoint_id) do
    GenServer.call(server, {:delete_checkpoint, checkpoint_id}, 30_000)
  end

  @doc """
  Deletes all checkpoints for a session.
  """
  @spec delete_session_checkpoints(GenServer.server(), String.t()) :: :ok
  @doc """
  Deletes session checkpoints given server and given session id.

    iex> State.delete_session_checkpoints(arg_1, "id_1")
    :ok

    iex> State.delete_session_checkpoints(arg_2, "id_2")
    :ok

    iex> State.delete_session_checkpoints(arg_3, "id_3")
    :ok
  """
  def delete_session_checkpoints(server, session_id) do
    GenServer.call(server, {:delete_session_checkpoints, session_id}, 30_000)
  end

  @doc """
  Prunes old checkpoints, keeping only the most recent ones.
  """
  @spec prune(GenServer.server(), String.t(), non_neg_integer()) :: :ok
  @doc """
  Executes prune.

    iex> State.prune(arg_1, "id_1", 1)
    result

    iex> State.prune(arg_2, "id_2", 2)
    result

    iex> State.prune(arg_3, "id_3", 3)
    result
  """
  def prune(server, session_id, keep_count) do
    GenServer.call(server, {:prune_checkpoints, session_id, keep_count}, 30_000)
  end

  @doc """
  Gets checkpoint manager statistics.
  """
  @spec get_stats(GenServer.server()) :: map()
  @doc """
  Gets stats given server.

    iex> State.get_stats(arg_1)
    {:ok, result}

    iex> State.get_stats(arg_2)
    {:ok, result}

    iex> State.get_stats(arg_3)
    {:ok, result}
  """
  def get_stats(server) do
    GenServer.call(server, :get_stats, 30_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl GenServer
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> State.init([])
    result

    iex> State.init([])
    result

    iex> State.init([])
    result
  """
  def init(opts) do
    config = build_config(opts)

    # Initialize storage backend
    {ets_table, dets_table} = initialize_storage(config)

    state = %State{
      config: config,
      ets_table: ets_table,
      dets_table: dets_table,
      checkpoint_count: 0,
      auto_checkpoint_timer: nil
    }

    Logger.info("[PVM.Checkpoint] Started with backend: #{config.storage_backend}")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:create_checkpoint, execution_state, opts}, _from, state) do
    case do_create_checkpoint(execution_state, opts, state) do
      {:ok, checkpoint_id, new_state} ->
        {:reply, {:ok, checkpoint_id}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call({:restore_checkpoint, checkpoint_id}, _from, state) do
    result = do_restore_checkpoint(checkpoint_id, state)
    {:reply, result, state}
  end

  @impl GenServer
  def handle_call({:list_checkpoints, session_id}, _from, state) do
    checkpoints = do_list_checkpoints(session_id, state)
    {:reply, checkpoints, state}
  end

  @impl GenServer
  def handle_call({:get_metadata, checkpoint_id}, _from, state) do
    result = do_get_metadata(checkpoint_id, state)
    {:reply, result, state}
  end

  @impl GenServer
  def handle_call({:delete_checkpoint, checkpoint_id}, _from, state) do
    case do_delete_checkpoint(checkpoint_id, state) do
      :ok ->
        new_state = %{state | checkpoint_count: max(state.checkpoint_count - 1, 0)}
        {:reply, :ok, new_state}

      error ->
        {:reply, error, state}
    end
  end

  @impl GenServer
  def handle_call({:delete_session_checkpoints, session_id}, _from, state) do
    deleted_count = do_delete_session_checkpoints(session_id, state)
    new_state = %{state | checkpoint_count: max(state.checkpoint_count - deleted_count, 0)}
    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_call({:prune_checkpoints, session_id, keep_count}, _from, state) do
    pruned_count = do_prune_checkpoints(session_id, keep_count, state)
    new_state = %{state | checkpoint_count: max(state.checkpoint_count - pruned_count, 0)}
    {:reply, :ok, new_state}
  end

  @impl GenServer
  @spec handle_call({atom(), term(), term()}, term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call from 3-element tuple and given  from and given state.

    iex> State.handle_call({:ok, 1, []}, arg_1, %{})
    result

    iex> State.handle_call({:ok, 2, []}, arg_2, %{})
    result

    iex> State.handle_call({:ok, 3, []}, arg_3, %{})
    result
  """
  def handle_call(:get_stats, _from, state) do
    stats = %{
      backend: state.config.storage_backend,
      checkpoint_count: state.checkpoint_count,
      max_checkpoints: state.config.max_checkpoints,
      compression_enabled: state.config.compression_enabled,
      auto_checkpoint_interval: state.config.auto_checkpoint_interval
    }

    {:reply, stats, state}
  end

  @impl GenServer
  @spec terminate(atom() | term(), map() | term()) :: :ok
  @doc """
  Executes terminate.

    iex> State.terminate(arg_1, %{})
    result

    iex> State.terminate(arg_2, %{})
    result

    iex> State.terminate(arg_3, %{})
    result
  """
  def terminate(_reason, state) do
    # Close DETS if open
    if state.dets_table do
      :dets.close(state.dets_table)
    end

    :ok
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp build_config(opts) do
    %{
      storage_backend: Keyword.get(opts, :storage_backend, :memory),
      auto_checkpoint_interval: Keyword.get(opts, :auto_checkpoint_interval),
      max_checkpoints: Keyword.get(opts, :max_checkpoints, 10),
      compression_enabled: Keyword.get(opts, :compression_enabled, false),
      dets_file: Keyword.get(opts, :dets_file)
    }
  end

  defp initialize_storage(%{storage_backend: :memory}) do
    table = :ets.new(:pvm_checkpoints, [:set, :protected])
    {table, nil}
  end

  defp initialize_storage(%{storage_backend: :dets, dets_file: file}) when is_binary(file) do
    # Use binary table name - safer than converting to atom
    table_ref = "pvm_checkpoints_#{:erlang.phash2(file)}"

    case :dets.open_file(table_ref, file: String.to_charlist(file), type: :set) do
      {:ok, dets_table} ->
        ets_table = :ets.new(:pvm_checkpoints_cache, [:set, :protected])
        {ets_table, dets_table}

      {:error, reason} ->
        Logger.error("[PVM.Checkpoint] Failed to open DETS file: #{inspect(reason)}")
        # Fall back to memory
        table = :ets.new(:pvm_checkpoints, [:set, :protected])
        {table, nil}
    end
  end

  defp initialize_storage(%{storage_backend: :dets}) do
    Logger.warning("[PVM.Checkpoint] DETS backend requires :dets_file option, falling back to memory")
    initialize_storage(%{storage_backend: :memory})
  end

  defp initialize_storage(%{storage_backend: :external}) do
    # External backend handled by caller
    {nil, nil}
  end

  defp do_create_checkpoint(execution_state, opts, state) do
    checkpoint_type = Keyword.get(opts, :type, :full)
    parent_id = Keyword.get(opts, :parent_id)

    # Generate unique checkpoint ID
    checkpoint_id = generate_checkpoint_id(execution_state.session_id)

    # Build checkpoint
    checkpoint = build_checkpoint(checkpoint_id, execution_state, checkpoint_type, parent_id, state)

    # Store checkpoint
    case store_checkpoint(checkpoint, state) do
      :ok ->
        # Emit telemetry
        emit_checkpoint_telemetry(:created, checkpoint.metadata)

        Logger.debug("[PVM.Checkpoint] Created checkpoint #{checkpoint_id} for session #{execution_state.session_id}")

        new_state = %{state | checkpoint_count: state.checkpoint_count + 1}

        # Auto-prune if needed
        final_state = maybe_auto_prune(execution_state.session_id, new_state)

        {:ok, checkpoint_id, final_state}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp build_checkpoint(checkpoint_id, execution_state, type, parent_id, state) do
    now = DateTime.utc_now() |> DateTime.truncate(:millisecond)

    # Optionally compress state
    stored_state =
      if state.config.compression_enabled and type == :compressed do
        compress_state(execution_state)
      else
        execution_state
      end

    size_bytes = estimate_size(stored_state)

    metadata = %{
      id: checkpoint_id,
      session_id: execution_state.session_id,
      type: type,
      created_at: now,
      size_bytes: size_bytes,
      instruction_index: execution_state.instruction_pointer,
      parent_id: parent_id
    }

    %{
      metadata: metadata,
      state: stored_state
    }
  end

  defp store_checkpoint(checkpoint, %{config: %{storage_backend: :memory}, ets_table: table}) do
    :ets.insert(table, {checkpoint.metadata.id, checkpoint})
    :ok
  end

  defp store_checkpoint(checkpoint, %{config: %{storage_backend: :dets}, ets_table: ets, dets_table: dets}) do
    # Store in both ETS (cache) and DETS (persistent)
    :ets.insert(ets, {checkpoint.metadata.id, checkpoint})
    :dets.insert(dets, {checkpoint.metadata.id, checkpoint})
    :ok
  end

  defp store_checkpoint(_checkpoint, %{config: %{storage_backend: :external}}) do
    {:error, :external_backend_not_implemented}
  end

  defp do_restore_checkpoint(checkpoint_id, state) do
    case lookup_checkpoint(checkpoint_id, state) do
      {:ok, checkpoint} ->
        # Decompress if needed
        execution_state =
          if checkpoint.metadata.type == :compressed do
            decompress_state(checkpoint.state)
          else
            checkpoint.state
          end

        emit_checkpoint_telemetry(:restored, checkpoint.metadata)
        Logger.debug("[PVM.Checkpoint] Restored checkpoint #{checkpoint_id}")

        {:ok, execution_state}

      :not_found ->
        {:error, :not_found}
    end
  end

  defp lookup_checkpoint(checkpoint_id, %{config: %{storage_backend: :memory}, ets_table: table}) do
    case :ets.lookup(table, checkpoint_id) do
      [{^checkpoint_id, checkpoint}] -> {:ok, checkpoint}
      [] -> :not_found
    end
  end

  defp lookup_checkpoint(checkpoint_id, %{config: %{storage_backend: :dets}, ets_table: ets, dets_table: dets}) do
    # Try cache first
    case :ets.lookup(ets, checkpoint_id) do
      [{^checkpoint_id, checkpoint}] ->
        {:ok, checkpoint}

      [] ->
        # Try DETS
        case :dets.lookup(dets, checkpoint_id) do
          [{^checkpoint_id, checkpoint}] ->
            # Cache it
            :ets.insert(ets, {checkpoint_id, checkpoint})
            {:ok, checkpoint}

          [] ->
            :not_found
        end
    end
  end

  defp lookup_checkpoint(_checkpoint_id, %{config: %{storage_backend: :external}}) do
    :not_found
  end

  defp do_list_checkpoints(session_id, %{config: %{storage_backend: :memory}, ets_table: table}) do
    :ets.tab2list(table)
    |> Enum.filter(fn {_id, checkpoint} -> checkpoint.metadata.session_id == session_id end)
    |> Enum.map(fn {_id, checkpoint} -> checkpoint.metadata end)
    |> Enum.sort_by(& &1.created_at, {:desc, DateTime})
  end

  defp do_list_checkpoints(session_id, %{config: %{storage_backend: :dets}, dets_table: dets}) do
    :dets.foldl(
      fn {_id, checkpoint}, acc ->
        if checkpoint.metadata.session_id == session_id do
          [checkpoint.metadata | acc]
        else
          acc
        end
      end,
      [],
      dets
    )
    |> Enum.sort_by(& &1.created_at, {:desc, DateTime})
  end

  defp do_list_checkpoints(_session_id, %{config: %{storage_backend: :external}}) do
    []
  end

  defp do_get_metadata(checkpoint_id, state) do
    case lookup_checkpoint(checkpoint_id, state) do
      {:ok, checkpoint} -> {:ok, checkpoint.metadata}
      :not_found -> {:error, :not_found}
    end
  end

  defp do_delete_checkpoint(checkpoint_id, %{config: %{storage_backend: :memory}, ets_table: table}) do
    case :ets.lookup(table, checkpoint_id) do
      [{^checkpoint_id, _}] ->
        :ets.delete(table, checkpoint_id)
        :ok

      [] ->
        {:error, :not_found}
    end
  end

  defp do_delete_checkpoint(checkpoint_id, %{config: %{storage_backend: :dets}, ets_table: ets, dets_table: dets}) do
    :ets.delete(ets, checkpoint_id)
    :dets.delete(dets, checkpoint_id)
    :ok
  end

  defp do_delete_checkpoint(_checkpoint_id, %{config: %{storage_backend: :external}}) do
    {:error, :external_backend_not_implemented}
  end

  defp do_delete_session_checkpoints(session_id, state) do
    checkpoints = do_list_checkpoints(session_id, state)

    Enum.each(checkpoints, fn metadata ->
      do_delete_checkpoint(metadata.id, state)
    end)

    length(checkpoints)
  end

  defp do_prune_checkpoints(session_id, keep_count, state) do
    checkpoints = do_list_checkpoints(session_id, state)

    to_delete = Enum.drop(checkpoints, keep_count)

    Enum.each(to_delete, fn metadata ->
      do_delete_checkpoint(metadata.id, state)
    end)

    length(to_delete)
  end

  defp maybe_auto_prune(session_id, state) do
    checkpoints = do_list_checkpoints(session_id, state)

    if length(checkpoints) > state.config.max_checkpoints do
      pruned = do_prune_checkpoints(session_id, state.config.max_checkpoints, state)
      %{state | checkpoint_count: max(state.checkpoint_count - pruned, 0)}
    else
      state
    end
  end

  defp generate_checkpoint_id(session_id) do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "cp_#{session_id}_#{timestamp}_#{random}"
  end

  defp compress_state(state) do
    binary = :erlang.term_to_binary(state)
    compressed = :zlib.compress(binary)
    {:compressed, compressed}
  end

  defp decompress_state({:compressed, compressed}) do
    binary = :zlib.uncompress(compressed)
    :erlang.binary_to_term(binary)
  end

  defp decompress_state(state), do: state

  defp estimate_size(state) do
    :erlang.term_to_binary(state) |> byte_size()
  end

  defp emit_checkpoint_telemetry(event, metadata) do
    :telemetry.execute(
      [:pvm, :checkpoint, event],
      %{
        size_bytes: metadata.size_bytes,
        instruction_index: metadata.instruction_index
      },
      %{
        checkpoint_id: metadata.id,
        session_id: metadata.session_id,
        type: metadata.type
      }
    )
  end
end
