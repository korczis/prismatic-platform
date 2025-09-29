defmodule Prismatic.Blackboard.Store do
  @moduledoc """
  Storage behaviour and contract for Blackboard persistence.

  This module defines the storage interface that all Blackboard storage adapters
  must implement. It provides a clean abstraction over the underlying storage
  mechanism while ensuring consistency, transactions, and observability.

  ## Storage Requirements

  - **Frame persistence**: Store and retrieve frames with full metadata
  - **Query capabilities**: Pattern matching and filtering on frame attributes
  - **Transactions**: ACID operations for consistency
  - **Indexing**: Efficient lookups by level, type, tags, and timestamps
  - **TTL support**: Automatic expiration of frames
  - **Watch/Subscribe**: Real-time notifications of frame changes

  ## Usage

      # Get the configured storage adapter
      store = Prismatic.Blackboard.Store.adapter()

      # Store a frame
      frame = Prismatic.Blackboard.Types.Frame.new("f1", :raw, :input, %{text: "Hello"})
      :ok = Prismatic.Blackboard.Store.put_frame(store, frame)

      # Retrieve a frame
      {:ok, frame} = Prismatic.Blackboard.Store.get_frame(store, "f1")

      # Query frames
      {:ok, frames} = Prismatic.Blackboard.Store.list_frames(store, level: :raw)

  ## Configuration

      config :prismatic, Prismatic.Blackboard.Store,
        adapter: Prismatic.Blackboard.Store.Mnesia,
        pool_size: 10,
        timeout: 5000,
        indexes: [:level, :type, :tags, :created_at]

  """

  alias Prismatic.Blackboard.Types.{Frame, Activation, Transcript, Event}

  @type store :: term()
  @type frame_id :: String.t()
  @type activation_id :: String.t()
  @type transcript_id :: String.t()
  @type query :: term()
  @type watch_ref :: reference()

  @doc """
  Callback for storing a frame.

  Must handle:
  - Unique ID constraints
  - Index updates
  - TTL scheduling
  - Event emission

  Returns `:ok` on success, `{:error, reason}` on failure.
  """
  @callback put_frame(store, Frame.t()) :: :ok | {:error, term()}

  @doc """
  Callback for retrieving a frame by ID.

  Must handle:
  - TTL expiration check
  - Not found cases
  - Metrics tracking

  Returns `{:ok, frame}` if found and valid, `{:error, :not_found}` otherwise.
  """
  @callback get_frame(store, frame_id()) :: {:ok, Frame.t()} | {:error, :not_found}

  @doc """
  Callback for deleting a frame by ID.

  Must handle:
  - Index cleanup
  - Event emission
  - Cascade deletion of related data

  Returns `:ok` on success, `{:error, reason}` on failure.
  """
  @callback delete_frame(store, frame_id()) :: :ok | {:error, term()}

  @doc """
  Callback for listing frames matching criteria.

  Supports filtering by:
  - `:level` - Frame processing level
  - `:type` - Frame semantic type
  - `:tags` - Tags (intersection match)
  - `:created_after` / `:created_before` - Timestamp ranges
  - `:limit` / `:offset` - Pagination

  Returns `{:ok, frames}` with matching frames.
  """
  @callback list_frames(store, keyword()) :: {:ok, [Frame.t()]}

  @doc """
  Callback for scanning frames with pattern matching.

  Supports:
  - Pattern guards on frame attributes
  - Slot value matching
  - Complex boolean expressions

  Returns `{:ok, frames}` with matching frames.
  """
  @callback scan_frames(store, query()) :: {:ok, [Frame.t()]}

  @doc """
  Callback for subscribing to frame changes.

  Supports pattern-based subscriptions:
  - Level/type filters
  - Tag-based filtering
  - Frame ID patterns

  Returns `{:ok, watch_ref}` for subscription management.
  """
  @callback watch_frames(store, query()) :: {:ok, watch_ref()}

  @doc """
  Callback for unsubscribing from frame changes.

  Cleans up subscription resources.
  """
  @callback unwatch_frames(store, watch_ref()) :: :ok

  @doc """
  Callback for executing operations within a transaction.

  Ensures ACID properties for multi-frame operations.
  Supports:
  - Optimistic locking
  - Rollback on error
  - Deadlock detection

  Returns result of transaction function or `{:error, reason}`.
  """
  @callback transaction(store, (store -> term())) :: {:ok, term()} | {:error, term()}

  @doc """
  Callback for setting TTL on a frame.

  Schedules automatic deletion after the specified time.
  Returns `:ok` on success.
  """
  @callback set_ttl(store, frame_id(), non_neg_integer()) :: :ok | {:error, term()}

  @doc """
  Callback for getting storage statistics.

  Returns metrics like:
  - Frame count by level/type
  - Storage size
  - Index statistics
  - Performance metrics

  Returns `{:ok, stats}` map.
  """
  @callback get_stats(store) :: {:ok, map()}

  # Storage adapter implementation delegation

  @doc """
  Gets the configured storage adapter instance.

  ## Examples

      iex> store = Prismatic.Blackboard.Store.adapter()
      iex> is_pid(store) or is_atom(store)
      true

  """
  @spec adapter() :: store()
  def adapter do
    case Application.get_env(:prismatic, __MODULE__, []) do
      config when is_list(config) ->
        adapter_module = Keyword.get(config, :adapter, Prismatic.Blackboard.Store.Mnesia)
        adapter_module.start_link(config)

      adapter when is_atom(adapter) ->
        adapter

      other ->
        raise ArgumentError, "Invalid blackboard store configuration: #{inspect(other)}"
    end
  end

  @doc """
  Stores a frame in the blackboard.

  Validates the frame before storage and emits appropriate events.

  ## Examples

      iex> store = Prismatic.Blackboard.Store.adapter()
      iex> frame = Prismatic.Blackboard.Types.Frame.new("f1", :raw, :input, %{text: "Hello"})
      iex> Prismatic.Blackboard.Store.put_frame(store, frame)
      :ok

  """
  @spec put_frame(store(), Frame.t()) :: :ok | {:error, term()}
  def put_frame(store, %Frame{} = frame) do
    with :ok <- Frame.validate(frame) do
      adapter_module = get_adapter_module(store)
      adapter_module.put_frame(store, frame)
    end
  end

  @doc """
  Retrieves a frame by ID.

  ## Examples

      iex> store = Prismatic.Blackboard.Store.adapter()
      iex> frame = Prismatic.Blackboard.Types.Frame.new("f1", :raw, :input, %{})
      iex> :ok = Prismatic.Blackboard.Store.put_frame(store, frame)
      iex> {:ok, retrieved} = Prismatic.Blackboard.Store.get_frame(store, "f1")
      iex> retrieved.id
      "f1"

  """
  @spec get_frame(store(), frame_id()) :: {:ok, Frame.t()} | {:error, :not_found}
  def get_frame(store, frame_id) when is_binary(frame_id) do
    adapter_module = get_adapter_module(store)
    adapter_module.get_frame(store, frame_id)
  end

  @doc """
  Deletes a frame by ID.

  ## Examples

      iex> store = Prismatic.Blackboard.Store.adapter()
      iex> frame = Prismatic.Blackboard.Types.Frame.new("f1", :raw, :input, %{})
      iex> :ok = Prismatic.Blackboard.Store.put_frame(store, frame)
      iex> :ok = Prismatic.Blackboard.Store.delete_frame(store, "f1")
      iex> {:error, :not_found} = Prismatic.Blackboard.Store.get_frame(store, "f1")

  """
  @spec delete_frame(store(), frame_id()) :: :ok | {:error, term()}
  def delete_frame(store, frame_id) when is_binary(frame_id) do
    adapter_module = get_adapter_module(store)
    adapter_module.delete_frame(store, frame_id)
  end

  @doc """
  Lists frames matching the given criteria.

  ## Examples

      iex> store = Prismatic.Blackboard.Store.adapter()
      iex> frame1 = Prismatic.Blackboard.Types.Frame.new("f1", :raw, :input, %{})
      iex> frame2 = Prismatic.Blackboard.Types.Frame.new("f2", :features, :output, %{})
      iex> :ok = Prismatic.Blackboard.Store.put_frame(store, frame1)
      iex> :ok = Prismatic.Blackboard.Store.put_frame(store, frame2)
      iex> {:ok, raw_frames} = Prismatic.Blackboard.Store.list_frames(store, level: :raw)
      iex> length(raw_frames)
      1

  """
  @spec list_frames(store(), keyword()) :: {:ok, [Frame.t()]}
  def list_frames(store, criteria \\ []) do
    adapter_module = get_adapter_module(store)
    adapter_module.list_frames(store, criteria)
  end

  @doc """
  Scans frames using pattern matching.

  ## Examples

      iex> store = Prismatic.Blackboard.Store.adapter()
      iex> query = {:slot_match, :text, "Hello"}
      iex> {:ok, frames} = Prismatic.Blackboard.Store.scan_frames(store, query)
      iex> is_list(frames)
      true

  """
  @spec scan_frames(store(), query()) :: {:ok, [Frame.t()]}
  def scan_frames(store, query) do
    adapter_module = get_adapter_module(store)
    adapter_module.scan_frames(store, query)
  end

  @doc """
  Subscribes to frame changes matching a pattern.

  ## Examples

      iex> store = Prismatic.Blackboard.Store.adapter()
      iex> {:ok, ref} = Prismatic.Blackboard.Store.watch_frames(store, level: :raw)
      iex> is_reference(ref)
      true

  """
  @spec watch_frames(store(), query()) :: {:ok, watch_ref()}
  def watch_frames(store, pattern) do
    adapter_module = get_adapter_module(store)
    adapter_module.watch_frames(store, pattern)
  end

  @doc """
  Unsubscribes from frame changes.

  ## Examples

      iex> store = Prismatic.Blackboard.Store.adapter()
      iex> {:ok, ref} = Prismatic.Blackboard.Store.watch_frames(store, level: :raw)
      iex> :ok = Prismatic.Blackboard.Store.unwatch_frames(store, ref)

  """
  @spec unwatch_frames(store(), watch_ref()) :: :ok
  def unwatch_frames(store, watch_ref) when is_reference(watch_ref) do
    adapter_module = get_adapter_module(store)
    adapter_module.unwatch_frames(store, watch_ref)
  end

  @doc """
  Executes a function within a transaction.

  ## Examples

      iex> store = Prismatic.Blackboard.Store.adapter()
      iex> result = Prismatic.Blackboard.Store.transaction(store, fn store ->
      ...>   frame = Prismatic.Blackboard.Types.Frame.new("f1", :raw, :input, %{})
      ...>   :ok = Prismatic.Blackboard.Store.put_frame(store, frame)
      ...>   "success"
      ...> end)
      iex> result
      {:ok, "success"}

  """
  @spec transaction(store(), (store() -> term())) :: {:ok, term()} | {:error, term()}
  def transaction(store, fun) when is_function(fun, 1) do
    adapter_module = get_adapter_module(store)
    adapter_module.transaction(store, fun)
  end

  @doc """
  Sets TTL for a frame.

  ## Examples

      iex> store = Prismatic.Blackboard.Store.adapter()
      iex> frame = Prismatic.Blackboard.Types.Frame.new("f1", :raw, :input, %{})
      iex> :ok = Prismatic.Blackboard.Store.put_frame(store, frame)
      iex> :ok = Prismatic.Blackboard.Store.set_ttl(store, "f1", 3600)

  """
  @spec set_ttl(store(), frame_id(), non_neg_integer()) :: :ok | {:error, term()}
  def set_ttl(store, frame_id, ttl_seconds) when is_binary(frame_id) and is_integer(ttl_seconds) do
    adapter_module = get_adapter_module(store)
    adapter_module.set_ttl(store, frame_id, ttl_seconds)
  end

  @doc """
  Gets storage statistics.

  ## Examples

      iex> store = Prismatic.Blackboard.Store.adapter()
      iex> {:ok, stats} = Prismatic.Blackboard.Store.get_stats(store)
      iex> is_map(stats)
      true
      iex> Map.has_key?(stats, :frame_count)
      true

  """
  @spec get_stats(store()) :: {:ok, map()}
  def get_stats(store) do
    adapter_module = get_adapter_module(store)
    adapter_module.get_stats(store)
  end

  # Activation storage methods

  @doc """
  Stores an activation record.
  """
  @spec put_activation(store(), Activation.t()) :: :ok | {:error, term()}
  def put_activation(store, %Activation{} = activation) do
    adapter_module = get_adapter_module(store)
    adapter_module.put_activation(store, activation)
  end

  @doc """
  Retrieves an activation by ID.
  """
  @spec get_activation(store(), activation_id()) :: {:ok, Activation.t()} | {:error, :not_found}
  def get_activation(store, activation_id) do
    adapter_module = get_adapter_module(store)
    adapter_module.get_activation(store, activation_id)
  end

  @doc """
  Lists activations by status or other criteria.
  """
  @spec list_activations(store(), keyword()) :: {:ok, [Activation.t()]}
  def list_activations(store, criteria \\ []) do
    adapter_module = get_adapter_module(store)
    adapter_module.list_activations(store, criteria)
  end

  @doc """
  Updates activation status.
  """
  @spec update_activation(store(), Activation.t()) :: :ok | {:error, term()}
  def update_activation(store, %Activation{} = activation) do
    adapter_module = get_adapter_module(store)
    adapter_module.update_activation(store, activation)
  end

  # Transcript storage methods

  @doc """
  Stores a transcript record.
  """
  @spec put_transcript(store(), Transcript.t()) :: :ok | {:error, term()}
  def put_transcript(store, %Transcript{} = transcript) do
    adapter_module = get_adapter_module(store)
    adapter_module.put_transcript(store, transcript)
  end

  @doc """
  Retrieves a transcript by ID.
  """
  @spec get_transcript(store(), transcript_id()) :: {:ok, Transcript.t()} | {:error, :not_found}
  def get_transcript(store, transcript_id) do
    adapter_module = get_adapter_module(store)
    adapter_module.get_transcript(store, transcript_id)
  end

  @doc """
  Lists available transcripts.
  """
  @spec list_transcripts(store(), keyword()) :: {:ok, [Transcript.t()]}
  def list_transcripts(store, criteria \\ []) do
    adapter_module = get_adapter_module(store)
    adapter_module.list_transcripts(store, criteria)
  end

  # Private helpers

  defp get_adapter_module(store) when is_atom(store) do
    store
  end

  defp get_adapter_module(store) when is_pid(store) do
    case Process.info(store, :registered_name) do
      {:registered_name, name} when is_atom(name) ->
        # Extract module from registered name
        name
        |> Atom.to_string()
        |> String.split(".")
        |> List.last()
        |> String.to_atom()

      _ ->
        # Fallback - get module from process dictionary
        case :sys.get_state(store) do
          %{__struct__: module} -> module
          _ -> raise ArgumentError, "Cannot determine adapter module for store: #{inspect(store)}"
        end
    end
  end

  defp get_adapter_module(store) do
    raise ArgumentError, "Invalid store type: #{inspect(store)}"
  end
end