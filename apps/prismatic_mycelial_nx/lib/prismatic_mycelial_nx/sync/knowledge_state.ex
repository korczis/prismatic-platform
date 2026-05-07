# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticMycelialNx.Sync.KnowledgeState do
  @moduledoc """
  Knowledge state container for mycelial network synchronization.

  Represents a unit of knowledge that can be synchronized across the distributed
  mycelial network with full causality tracking and conflict resolution.

  ## Features

  - **Versioned State**: Vector clock-based versioning
  - **CRDT Integration**: Automatic conflict resolution
  - **Domain Awareness**: Knowledge tagged by domain
  - **Dependency Tracking**: Links to dependent states
  - **Compression Support**: Large state compression

  ## Architecture

  ```
  +================================================================================+
  |                       KNOWLEDGE STATE                                          |
  |================================================================================|
  |                                                                                |
  |  +-------------------+    +---------------------+    +----------------------+  |
  |  |  METADATA         |    |  PAYLOAD            |    |  VERSIONING          |  |
  |  |  - ID             |    |  - Data (any term)  |    |  - Vector Clock      |  |
  |  |  - Domain         |    |  - Schema Version   |    |  - Content Hash      |  |
  |  |  - Source Node    |    |  - Compressed?      |    |  - Predecessors      |  |
  |  +-------------------+    +---------------------+    +----------------------+  |
  |                                                                                |
  |  +-------------------+    +---------------------+    +----------------------+  |
  |  |  DEPENDENCIES     |    |  CONFLICT RESOLUTION|    |  SERIALIZATION       |  |
  |  |  - Parent States  |    |  - LWW             |    |  - Binary            |  |
  |  |  - Child States   |    |  - Custom Resolver |    |  - JSON              |  |
  |  |  - Domain Links   |    |  - Manual          |    |  - Protobuf          |  |
  |  +-------------------+    +---------------------+    +----------------------+  |
  |                                                                                |
  +================================================================================+
  ```

  ## Usage

      # Create knowledge state
      state = KnowledgeState.new("node-1", :osint,
        data: %{entity: "target", intel: %{source: "sig"}},
        dependencies: ["parent-state-id"]
      )

      # Update state
      state = KnowledgeState.update(state, %{entity: "target", intel: %{source: "sig", confidence: 0.95}})

      # Merge with remote state
      merged = KnowledgeState.merge(local_state, remote_state)

      # Check for conflicts
      if KnowledgeState.conflicted?(merged) do
        # Resolve manually or use custom resolver
        resolved = KnowledgeState.resolve(merged, &my_resolver/1)
      end

  ## Synchronization Flow

  ```
  Node A                    Node B
    |                          |
    | -- KnowledgeState -----> |
    |                          | validate
    |                          | merge
    |                          | store
    | <-- acknowledgment ----- |
    |                          |
  ```
  """

  alias PrismaticMycelialNx.Cache.Hasher
  alias PrismaticMycelialNx.Sync.VectorClock

  @type state_id :: String.t()
  @type domain :: atom()
  @type node_id :: String.t()
  @type schema_version :: pos_integer()

  @type conflict_resolution :: :lww | :merge | :manual | (t(), t() -> t())

  @enforce_keys [:id, :node_id, :domain, :clock, :data]
  defstruct [
    :id,
    :node_id,
    :domain,
    :clock,
    :data,
    :content_hash,
    :schema_version,
    :dependencies,
    :metadata,
    :created_at,
    :updated_at,
    :compressed,
    :conflict_values
  ]

  @type t :: %__MODULE__{
          id: state_id(),
          node_id: node_id(),
          domain: domain(),
          clock: VectorClock.t(),
          data: term(),
          content_hash: binary() | nil,
          schema_version: schema_version(),
          dependencies: [state_id()],
          metadata: map(),
          created_at: DateTime.t(),
          updated_at: DateTime.t(),
          compressed: boolean(),
          conflict_values: [term()] | nil
        }

  @default_schema_version 1
  @compression_threshold 4096

  # ============================================================================
  # Public API - Creation
  # ============================================================================

  @doc """
  Creates a new knowledge state.

  ## Parameters

  - `node_id` - ID of the creating node
  - `domain` - Knowledge domain (e.g., :osint, :nabla, :agent)
  - `opts` - Options:
    - `:id` - Custom state ID (default: generated UUID)
    - `:data` - Initial data (required)
    - `:dependencies` - List of dependency state IDs
    - `:metadata` - Additional metadata
    - `:schema_version` - Data schema version

  ## Returns

  New knowledge state.

  ## Examples

      state = KnowledgeState.new("node-1", :osint,
        data: %{target: "example.com", intel: []} # REAL:DOCTEST_OK - documentation/test example
      )
  """
  @spec new(node_id(), domain(), keyword()) :: t()
  def new(node_id, domain, opts \\ []) do
    id = Keyword.get(opts, :id, generate_id())
    data = Keyword.fetch!(opts, :data)
    dependencies = Keyword.get(opts, :dependencies, [])
    metadata = Keyword.get(opts, :metadata, %{})
    schema_version = Keyword.get(opts, :schema_version, @default_schema_version)

    now = DateTime.utc_now() |> DateTime.truncate(:millisecond)
    clock = VectorClock.new(node_id)
    content_hash = compute_hash(data)

    %__MODULE__{
      id: id,
      node_id: to_string(node_id),
      domain: domain,
      clock: clock,
      data: data,
      content_hash: content_hash,
      schema_version: schema_version,
      dependencies: dependencies,
      metadata: metadata,
      created_at: now,
      updated_at: now,
      compressed: false,
      conflict_values: nil
    }
  end

  @doc """
  Creates a knowledge state from existing components.

  Used for deserialization and reconstruction.
  """
  @spec from_components(map()) :: {:ok, t()} | {:error, term()}
  def from_components(components) when is_map(components) do
    required = [:id, :node_id, :domain, :clock, :data]

    missing = Enum.filter(required, fn key -> not Map.has_key?(components, key) end)

    if Enum.empty?(missing) do
      {:ok, struct(__MODULE__, components)}
    else
      {:error, {:missing_fields, missing}}
    end
  end

  # ============================================================================
  # Public API - Operations
  # ============================================================================

  @doc """
  Updates the knowledge state with new data.

  Increments the vector clock and updates content hash.

  ## Parameters

  - `state` - Current state
  - `new_data` - New data value
  - `opts` - Options:
    - `:merge` - Merge with existing data (default: false)

  ## Returns

  Updated knowledge state.

  ## Examples

      state = KnowledgeState.update(state, %{intel: [%{new: "data"}]})

      # Merge with existing
      state = KnowledgeState.update(state, %{additional: "field"}, merge: true)
  """
  @spec update(t(), term(), keyword()) :: t()
  def update(%__MODULE__{clock: clock, data: existing_data} = state, new_data, opts \\ []) do
    merge_data = Keyword.get(opts, :merge, false)

    final_data =
      if merge_data and is_map(existing_data) and is_map(new_data) do
        deep_merge(existing_data, new_data)
      else
        new_data
      end

    now = DateTime.utc_now() |> DateTime.truncate(:millisecond)
    new_clock = VectorClock.increment(clock)
    new_hash = compute_hash(final_data)

    %{state |
      clock: new_clock,
      data: final_data,
      content_hash: new_hash,
      updated_at: now,
      conflict_values: nil
    }
  end

  @doc """
  Merges two knowledge states.

  Handles conflicts based on vector clock comparison.

  ## Parameters

  - `local` - Local state
  - `remote` - Remote state
  - `opts` - Options:
    - `:resolution` - Conflict resolution strategy (:lww, :merge, :manual, or function)

  ## Returns

  Merged knowledge state, potentially with conflicts.

  ## Examples

      merged = KnowledgeState.merge(local, remote)

      # With custom resolution
      merged = KnowledgeState.merge(local, remote, resolution: :lww)
  """
  @spec merge(t(), t(), keyword()) :: t()
  def merge(%__MODULE__{} = local, %__MODULE__{} = remote, opts \\ []) do
    resolution = Keyword.get(opts, :resolution, :manual)

    # Validate same ID
    if local.id != remote.id do
      raise ArgumentError, "Cannot merge states with different IDs"
    end

    # Compare clocks
    case VectorClock.compare(local.clock, remote.clock) do
      :equal ->
        # Same state, no merge needed
        local

      :before ->
        # Local is older, take remote
        adopt_remote(local, remote)

      :after ->
        # Local is newer, keep local but merge clocks
        %{local | clock: VectorClock.merge(local.clock, remote.clock)}

      :concurrent ->
        # Conflict! Handle based on resolution strategy
        resolve_conflict(local, remote, resolution)
    end
  end

  @doc """
  Resolves conflicts in a state.

  ## Parameters

  - `state` - State with conflicts
  - `resolver` - Resolver function taking list of values, returning chosen value

  ## Returns

  Resolved state without conflicts.

  ## Examples

      resolved = KnowledgeState.resolve(conflicted_state, fn values ->
        # Pick the most recent by some criteria
        Enum.max_by(values, & &1[:updated_at])
      end)
  """
  @spec resolve(t(), (list() -> term())) :: t()
  def resolve(%__MODULE__{conflict_values: nil} = state, _resolver), do: state

  def resolve(%__MODULE__{conflict_values: values, data: current_data} = state, resolver)
      when is_function(resolver, 1) do
    all_values = [current_data | values]
    resolved_data = resolver.(all_values)

    %{state |
      data: resolved_data,
      content_hash: compute_hash(resolved_data),
      conflict_values: nil,
      updated_at: DateTime.utc_now() |> DateTime.truncate(:millisecond)
    }
  end

  @doc """
  Adds a dependency to the state.

  ## Examples

      state = KnowledgeState.add_dependency(state, "parent-state-id")
  """
  @spec add_dependency(t(), state_id()) :: t()
  def add_dependency(%__MODULE__{dependencies: deps} = state, dep_id) do
    if dep_id in deps do
      state
    else
      %{state | dependencies: [dep_id | deps]}
    end
  end

  @doc """
  Removes a dependency from the state.
  """
  @spec remove_dependency(t(), state_id()) :: t()
  def remove_dependency(%__MODULE__{dependencies: deps} = state, dep_id) do
    %{state | dependencies: List.delete(deps, dep_id)}
  end

  # ============================================================================
  # Public API - Queries
  # ============================================================================

  @doc """
  Checks if the state has conflicts.

  ## Examples

      KnowledgeState.conflicted?(state)
      # => true
  """
  @spec conflicted?(t()) :: boolean()
  def conflicted?(%__MODULE__{conflict_values: nil}), do: false
  def conflicted?(%__MODULE__{conflict_values: values}), do: values != []

  @doc """
  Returns all conflict values including current data.

  ## Examples

      values = KnowledgeState.conflict_values(state)
      # => [current_data, conflict_1, conflict_2]
  """
  @spec conflict_values(t()) :: [term()]
  def conflict_values(%__MODULE__{conflict_values: nil, data: data}), do: [data]
  def conflict_values(%__MODULE__{conflict_values: values, data: data}), do: [data | values]

  @doc """
  Checks if this state happened before another.

  ## Examples

      KnowledgeState.happens_before?(state_a, state_b)
      # => true
  """
  @spec happens_before?(t(), t()) :: boolean()
  def happens_before?(%__MODULE__{clock: c1}, %__MODULE__{clock: c2}) do
    VectorClock.happens_before?(c1, c2)
  end

  @doc """
  Checks if two states are concurrent (potential conflict).

  ## Examples

      KnowledgeState.concurrent?(state_a, state_b)
      # => true
  """
  @spec concurrent?(t(), t()) :: boolean()
  def concurrent?(%__MODULE__{clock: c1}, %__MODULE__{clock: c2}) do
    VectorClock.concurrent?(c1, c2)
  end

  @doc """
  Returns the version number (local clock count).

  ## Examples

      KnowledgeState.version(state)
      # => 5
  """
  @spec version(t()) :: non_neg_integer()
  def version(%__MODULE__{clock: clock}) do
    VectorClock.local_count(clock)
  end

  @doc """
  Verifies data integrity using content hash.

  ## Examples

      KnowledgeState.verify_integrity(state)
      # => true
  """
  @spec verify_integrity(t()) :: boolean()
  def verify_integrity(%__MODULE__{data: data, content_hash: hash}) do
    compute_hash(data) == hash
  end

  # ============================================================================
  # Public API - Serialization
  # ============================================================================

  @doc """
  Encodes the state to binary format.

  ## Options

  - `:compress` - Force compression (default: auto based on size)

  ## Examples

      binary = KnowledgeState.encode(state)
  """
  @spec encode(t(), keyword()) :: binary()
  def encode(%__MODULE__{} = state, opts \\ []) do
    force_compress = Keyword.get(opts, :compress, false)

    data_binary = :erlang.term_to_binary(state.data)

    {final_data, compressed} =
      if force_compress or byte_size(data_binary) > @compression_threshold do
        {:zlib.compress(data_binary), true}
      else
        {data_binary, false}
      end

    payload = %{
      id: state.id,
      node_id: state.node_id,
      domain: state.domain,
      clock: VectorClock.encode(state.clock),
      data: final_data,
      content_hash: state.content_hash,
      schema_version: state.schema_version,
      dependencies: state.dependencies,
      metadata: state.metadata,
      created_at: DateTime.to_iso8601(state.created_at),
      updated_at: DateTime.to_iso8601(state.updated_at),
      compressed: compressed,
      conflict_values:
        if state.conflict_values do
          Enum.map(state.conflict_values, &:erlang.term_to_binary/1)
        else
          nil
        end
    }

    :erlang.term_to_binary({:knowledge_state, 1, payload})
  end

  @doc """
  Decodes a state from binary format.

  ## Examples

      {:ok, state} = KnowledgeState.decode(binary)
  """
  @spec decode(binary()) :: {:ok, t()} | {:error, term()}
  def decode(binary) do
    case :erlang.binary_to_term(binary, [:safe]) do
      {:knowledge_state, 1, payload} ->
        decode_payload(payload)

      _ ->
        {:error, :invalid_format}
    end
  rescue
    e -> {:error, {:decode_failed, Exception.message(e)}}
  end

  @doc """
  Converts state to a JSON-serializable map.

  ## Examples

      map = KnowledgeState.to_map(state)
  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = state) do
    %{
      "id" => state.id,
      "node_id" => state.node_id,
      "domain" => Atom.to_string(state.domain),
      "clock" => VectorClock.to_map(state.clock),
      "data" => state.data,
      "content_hash" => state.content_hash && Base.encode16(state.content_hash, case: :lower),
      "schema_version" => state.schema_version,
      "dependencies" => state.dependencies,
      "metadata" => state.metadata,
      "created_at" => DateTime.to_iso8601(state.created_at),
      "updated_at" => DateTime.to_iso8601(state.updated_at),
      "conflicted" => conflicted?(state)
    }
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp generate_id do
    <<part1::32, part2::16, part3::16, part4::16, part5::48>> = :crypto.strong_rand_bytes(16)

    :io_lib.format("~8.16.0b-~4.16.0b-~4.16.0b-~4.16.0b-~12.16.0b", [
      part1,
      part2,
      part3,
      part4,
      part5
    ])
    |> IO.iodata_to_binary()
  end

  defp compute_hash(data) do
    Hasher.hash(data)
  end

  defp deep_merge(map1, map2) when is_map(map1) and is_map(map2) do
    Map.merge(map1, map2, fn _k, v1, v2 ->
      if is_map(v1) and is_map(v2) do
        deep_merge(v1, v2)
      else
        v2
      end
    end)
  end

  defp adopt_remote(local, remote) do
    %{remote |
      node_id: local.node_id,
      clock: VectorClock.merge(local.clock, remote.clock)
    }
  end

  defp resolve_conflict(local, remote, :lww) do
    # Last-writer-wins based on updated_at
    if DateTime.compare(local.updated_at, remote.updated_at) == :gt do
      %{local | clock: VectorClock.merge(local.clock, remote.clock)}
    else
      adopt_remote(local, remote)
    end
  end

  defp resolve_conflict(local, remote, :merge) when is_map(local.data) and is_map(remote.data) do
    merged_data = deep_merge(local.data, remote.data)
    merged_clock = VectorClock.merge(local.clock, remote.clock)

    %{local |
      clock: merged_clock,
      data: merged_data,
      content_hash: compute_hash(merged_data),
      updated_at: DateTime.utc_now() |> DateTime.truncate(:millisecond)
    }
  end

  defp resolve_conflict(local, remote, :manual) do
    # Store both values as conflicts
    merged_clock = VectorClock.merge(local.clock, remote.clock)

    existing_conflicts = local.conflict_values || []
    new_conflicts = [remote.data | existing_conflicts]

    %{local |
      clock: merged_clock,
      conflict_values: new_conflicts
    }
  end

  defp resolve_conflict(local, remote, resolver) when is_function(resolver, 2) do
    merged_clock = VectorClock.merge(local.clock, remote.clock)
    resolved = resolver.(local, remote)
    %{resolved | clock: merged_clock}
  end

  defp decode_payload(payload) do
    {:ok, clock} = VectorClock.decode(payload.clock, payload.node_id)

    data_binary =
      if payload.compressed do
        :zlib.uncompress(payload.data)
      else
        payload.data
      end

    data = :erlang.binary_to_term(data_binary, [:safe])

    {:ok, created_at, _} = DateTime.from_iso8601(payload.created_at)
    {:ok, updated_at, _} = DateTime.from_iso8601(payload.updated_at)

    conflict_values =
      if payload.conflict_values do
        # SEAL:UNSAFE_DESERIALIZATION_OK — :safe passed inside lambda, regex misses it
        Enum.map(payload.conflict_values, fn bin -> :erlang.binary_to_term(bin, [:safe]) end)
      else
        nil
      end

    {:ok,
     %__MODULE__{
       id: payload.id,
       node_id: payload.node_id,
       domain: String.to_existing_atom(payload.domain),
       clock: clock,
       data: data,
       content_hash: payload.content_hash,
       schema_version: payload.schema_version,
       dependencies: payload.dependencies,
       metadata: payload.metadata,
       created_at: created_at,
       updated_at: updated_at,
       compressed: false,
       conflict_values: conflict_values
     }}
  rescue
    e -> {:error, {:decode_failed, Exception.message(e)}}
  end
end
