defprotocol PrismaticMycelialNx.Core.Protocols.Stageable do
  @moduledoc """
  Protocol for entities that can be processed in Flow/Broadway stages.

  Defines the contract for seamless integration with data processing
  pipelines, including partitioning, batching, transformation, and acknowledgment.

  ## Stage Processing Model

  ```
  Input --> Partition --> Process --> Batch --> Output
              |              |           |
              +--> key()     +--> transform()
                             +--> acknowledge()
  ```

  ## Implementation Requirements

  Implementations must provide:
  - `partition_key/1` - Key for distributing work across stages
  - `transform/1` - Main processing logic
  - `acknowledge/2` - Completion acknowledgment
  - `batch_key/1` - Key for grouping into batches

  ## Broadway Integration Example

      defimpl PrismaticMycelialNx.Core.Protocols.Stageable, for: MyApp.Event do
        def partition_key(event), do: event.user_id
        def transform(event), do: enrich_event(event)
        def acknowledge(event, :ok), do: mark_processed(event)
        def acknowledge(event, {:failed, reason}), do: requeue(event, reason)
        def batch_key(event), do: event.type
      end

  ## Flow Integration Example

      events
      |> Flow.from_enumerable()
      |> Flow.partition(key: &Stageable.partition_key/1)
      |> Flow.map(&Stageable.transform/1)

  ## Property Tests

  All implementations should satisfy:
  - `partition_key/1` is deterministic for same input
  - `transform/1` is pure (no side effects) when possible
  - `acknowledge/2` handles both `:ok` and `{:failed, _}` results
  - `batch_key/1` groups related items together

  ## Benchmarks

  Target performance:
  - `partition_key/1`: < 1us
  - `transform/1`: varies by use case
  - `acknowledge/2`: < 10us for local, < 100ms for remote
  - `batch_key/1`: < 1us
  """

  @doc """
  Returns the partition key for distributing work.

  Entities with the same partition key are processed by the same
  stage/worker, ensuring ordering guarantees within a partition.

  ## Returns

  Term used for consistent hashing/partitioning. Common types:
  - String: User ID, session ID
  - Integer: Modulo for round-robin
  - Tuple: Composite key for multi-level partitioning

  ## Examples

      iex> Stageable.partition_key(%Event{user_id: "user-123"})
      "user-123"

      iex> Stageable.partition_key(%Task{domain: :osint, id: 5})
      {:osint, 5}

  ## Ordering Guarantees

  - All items with same partition key processed in order
  - Different partition keys may be processed in parallel
  - Use `nil` or `:random` for no ordering requirement

  ## Performance

  - Time complexity: O(1) - should be simple field access
  - Hot path - called for every message
  """
  @spec partition_key(t()) :: term()
  def partition_key(entity)

  @doc """
  Transforms the entity during stage processing.

  This is the main processing logic applied in Flow.map or
  Broadway processors. Should be pure when possible.

  ## Returns

  Transformed entity. May return:
  - Same type: Enriched/modified entity
  - Different type: Converted entity
  - List: One-to-many expansion
  - `nil`: Filter out (when used with compact)

  ## Examples

      iex> Stageable.transform(%RawEvent{data: "..."})
      %ProcessedEvent{parsed: %{...}, timestamp: ~U[...]}

      iex> Stageable.transform(%AggregationEvent{items: items})
      Enum.map(items, &process/1)  # One-to-many

  ## Side Effects

  - Prefer pure transformations
  - Side effects should be idempotent
  - External calls should have timeout/retry

  ## Performance

  - Time complexity: varies by transformation
  - Consider caching for expensive operations
  """
  @spec transform(t()) :: term()
  def transform(entity)

  @doc """
  Acknowledges processing completion.

  Called by Broadway after batch processing completes.
  Used for at-least-once delivery guarantees.

  ## Parameters

  - `entity` - The processed entity
  - `result` - Processing result:
    - `:ok` - Successfully processed
    - `{:failed, reason}` - Processing failed

  ## Returns

  - `:ok` - Acknowledgment successful
  - `{:error, reason}` - Acknowledgment failed

  ## Examples

      iex> Stageable.acknowledge(%Event{}, :ok)
      :ok

      iex> Stageable.acknowledge(%Event{}, {:failed, :timeout})
      {:error, :requeue_failed}

  ## Failure Handling

  - `:ok` result: Mark as processed, remove from queue
  - `{:failed, _}` result: May requeue, dead-letter, or log

  ## Performance

  - Time complexity: O(1) for local, O(network) for remote
  - May be batched for efficiency
  """
  @spec acknowledge(t(), :ok | {:failed, term()}) :: :ok | {:error, term()}
  def acknowledge(entity, result)

  @doc """
  Returns the batch key for grouping entities.

  Entities with the same batch key are processed together
  in Broadway batchers. Used for efficient batch operations.

  ## Returns

  Term used for batch grouping. Common keys:
  - Atom: Domain or type (`:osint`, `:write_db`)
  - Tuple: Multi-dimensional batching
  - `:default` - Default batcher

  ## Examples

      iex> Stageable.batch_key(%Event{type: :click})
      :click

      iex> Stageable.batch_key(%DBWrite{table: "users"})
      {:db_write, "users"}

  ## Batching Strategy

  - Same batch_key = same batcher
  - Different keys may have different batch sizes
  - Consider downstream system requirements

  ## Performance

  - Time complexity: O(1)
  - Called for every message
  """
  @spec batch_key(t()) :: term()
  def batch_key(entity)
end

# Default implementation for Maps
defimpl PrismaticMycelialNx.Core.Protocols.Stageable, for: Map do
  @doc """
  Map implementation - uses convention-based keys.
  """
  def partition_key(map) do
    Map.get(map, :partition_key) ||
      Map.get(map, :user_id) ||
      Map.get(map, :id) ||
      :default
  end

  def transform(map), do: map

  def acknowledge(_map, _result), do: :ok

  def batch_key(map) do
    Map.get(map, :batch_key) ||
      Map.get(map, :domain) ||
      Map.get(map, :type) ||
      :default
  end
end

# Broadway.Message implementation
defimpl PrismaticMycelialNx.Core.Protocols.Stageable, for: Broadway.Message do
  alias PrismaticMycelialNx.Core.Protocols.Stageable

  def partition_key(%Broadway.Message{data: data}) when is_map(data) do
    Stageable.partition_key(data)
  end

  def partition_key(%Broadway.Message{data: data}), do: data

  def transform(%Broadway.Message{data: data} = msg) when is_map(data) do
    %{msg | data: Stageable.transform(data)}
  end

  def transform(msg), do: msg

  def acknowledge(%Broadway.Message{acknowledger: {mod, ack_ref, ack_data}}, result) do
    case result do
      :ok -> mod.ack(ack_ref, [ack_data], [])
      {:failed, _reason} -> mod.ack(ack_ref, [], [ack_data])
    end

    :ok
  rescue
    _ -> {:error, :ack_failed}
  end

  def batch_key(%Broadway.Message{data: data}) when is_map(data) do
    Stageable.batch_key(data)
  end

  def batch_key(_msg), do: :default
end
