defmodule IRPVM.ArchitectureHardening do
  @moduledoc """
  M5 IR/PVM Architecture Hardening Module

  Provides critical infrastructure improvements for IR/PVM reliability:

  1. **Timestamp Injection** - Explicit timestamp tracking with provenance
  2. **Metadata Enrichment** - Explicit and auditable metadata management
  3. **Session Context Storage** - Robust persistent storage for session state
  4. **Blackboard Key Generation** - Deterministic, collision-resistant key generation
  5. **Compressor Schema Validation** - Schema validation for compression
  6. **MCP Call Provenance** - Track origin and chain of MCP calls
  7. **Replay Checksum** - Cryptographic verification for replay integrity
  8. **Context Manifest** - META context management and introspection

  ## Architecture Overview

  ```
  ┌─────────────────────────────────────────────────────────────────┐
  │                   IRPVM.ArchitectureHardening                   │
  ├─────────────────────────────────────────────────────────────────┤
  │  TimestampInjector     │  Explicit timestamp provenance        │
  │  MetadataEnricher      │  Auditable metadata enrichment        │
  │  SessionStorage        │  Robust ETS-backed storage            │
  │  BlackboardKeyGen      │  Deterministic key generation         │
  │  SchemaValidator       │  Runtime schema validation            │
  │  ProvenanceTracker     │  MCP call chain tracking              │
  │  ReplayVerifier        │  Checksum-based replay verification   │
  │  ContextManifest       │  META context introspection           │
  └─────────────────────────────────────────────────────────────────┘
  ```

  ## Usage

      # Initialize hardening infrastructure
      {:ok, _pid} = IRPVM.ArchitectureHardening.start_link()

      # Create hardened execution context
      {:ok, ctx} = IRPVM.ArchitectureHardening.create_hardened_context(opts)

      # Track MCP call with provenance
      {:ok, result} = IRPVM.ArchitectureHardening.track_mcp_call(ctx, tool, args)

      # Verify replay integrity
      :ok = IRPVM.ArchitectureHardening.verify_replay_checksum(execution_id, checksum)

  ## Configuration

      config :prismatic_ir_pvm, IRPVM.ArchitectureHardening,
        storage_backend: :ets,
        checksum_algorithm: :sha256,
        timestamp_precision: :millisecond,
        manifest_retention_days: 30

  """

  use GenServer
  require Logger

  @vsn "1.0.0"

  # ETS table names
  @session_storage_table :irpvm_session_storage
  @provenance_table :irpvm_provenance_tracking
  @manifest_table :irpvm_context_manifests
  @checksum_table :irpvm_replay_checksums

  # Configuration defaults
  @default_checksum_algorithm :sha256
  @default_timestamp_precision :millisecond
  # Used for manifest cleanup policies
  @default_manifest_retention_days 30
  _ = @default_manifest_retention_days

  # Type definitions

  @type execution_id :: String.t()
  @type timestamp_with_provenance :: %{
          timestamp: DateTime.t(),
          source: atom(),
          injected_at: DateTime.t(),
          nonce: String.t()
        }

  @type enriched_metadata :: %{
          original: map(),
          enrichments: [map()],
          enriched_at: DateTime.t(),
          enrichment_chain: [String.t()]
        }

  @type provenance_record :: %{
          call_id: String.t(),
          tool: String.t(),
          args: map(),
          caller: String.t(),
          parent_call_id: String.t() | nil,
          timestamp: DateTime.t(),
          result_hash: String.t() | nil
        }

  @type context_manifest :: %{
          manifest_id: String.t(),
          execution_id: String.t(),
          created_at: DateTime.t(),
          components: map(),
          checksums: map(),
          metadata: map()
        }

  # ============================================================================
  # GenServer API
  # ============================================================================

  @doc """
  Starts the Architecture Hardening GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> IRPVM.ArchitectureHardening.start_link(arg_1)
    result

    iex> IRPVM.ArchitectureHardening.start_link(arg_2)
    result

    iex> IRPVM.ArchitectureHardening.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl GenServer
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given  opts.

    iex> IRPVM.ArchitectureHardening.init([])
    result

    iex> IRPVM.ArchitectureHardening.init([])
    result

    iex> IRPVM.ArchitectureHardening.init([])
    result
  """
  def init(_opts) do
    # Initialize ETS tables
    init_ets_tables()

    state = %{
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      checksum_algorithm: Application.get_env(:prismatic_ir_pvm, :checksum_algorithm, @default_checksum_algorithm),
      timestamp_precision: Application.get_env(:prismatic_ir_pvm, :timestamp_precision, @default_timestamp_precision),
      stats: %{
        contexts_created: 0,
        provenance_records: 0,
        checksums_verified: 0,
        manifests_created: 0
      }
    }

    Logger.info("[ArchitectureHardening] Initialized IR/PVM hardening infrastructure")
    {:ok, state}
  end

  # ============================================================================
  # Public API - Timestamp Injection
  # ============================================================================

  @doc """
  Injects a timestamp with full provenance tracking.

  Unlike implicit timestamp injection, this creates an auditable record
  of when and where the timestamp was created.

  ## Parameters

  - `source` - The component injecting the timestamp (:ir, :pvm, :mcp, :session)
  - `context` - Optional context map for additional metadata

  ## Returns

  - `{:ok, timestamp_with_provenance}` - Timestamp with full provenance

  ## Examples

      {:ok, ts} = IRPVM.ArchitectureHardening.inject_timestamp(:ir, %{execution_id: "exec-123"})
      ts.timestamp  # ~U[2025-12-27 10:30:00Z]
      ts.source     # :ir
      ts.nonce      # "abc123..."
  """
  @spec inject_timestamp(atom(), map()) :: {:ok, timestamp_with_provenance()}
  @doc """
  Executes inject timestamp.

    iex> IRPVM.ArchitectureHardening.inject_timestamp(arg_1, arg_1)
    result

    iex> IRPVM.ArchitectureHardening.inject_timestamp(arg_2, arg_2)
    result

    iex> IRPVM.ArchitectureHardening.inject_timestamp(arg_3, arg_3)
    result
  """
  def inject_timestamp(source, context \\ %{}) when is_atom(source) do
    ensure_initialized()
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    nonce = generate_nonce()

    timestamp_record = %{
      timestamp: now,
      source: source,
      injected_at: now,
      nonce: nonce,
      context: Map.take(context, [:execution_id, :session_id, :instruction_id])
    }

    # Store in ETS for audit trail
    execution_id = Map.get(context, :execution_id, "global")
    store_timestamp_record(execution_id, timestamp_record)

    {:ok, timestamp_record}
  end

  @doc """
  Validates a timestamp has proper provenance.

  Returns `:ok` if the timestamp has valid provenance, `{:error, reason}` otherwise.
  """
  @spec validate_timestamp_provenance(timestamp_with_provenance()) :: :ok | {:error, term()}
  def validate_timestamp_provenance(%{timestamp: ts, source: source, nonce: nonce} = record)
      when is_struct(ts, DateTime) and is_atom(source) and is_binary(nonce) do
    cond do
      byte_size(nonce) < 16 ->
        {:error, :invalid_nonce_length}

      not valid_timestamp_source?(source) ->
        {:error, :invalid_source}

      DateTime.compare(ts, DateTime.utc_now()) == :gt ->
        {:error, :future_timestamp}

      true ->
        # Verify the timestamp record exists in our audit trail
        case lookup_timestamp_record(record) do
          {:ok, _} -> :ok
          {:error, :not_found} -> {:error, :untracked_timestamp}
        end
    end
  end

  def validate_timestamp_provenance(_), do: {:error, :malformed_timestamp}

  # ============================================================================
  # Public API - Metadata Enrichment
  # ============================================================================

  @doc """
  Enriches metadata with explicit tracking of all enrichment operations.

  Unlike implicit enrichment, this creates an auditable chain of all
  modifications made to the metadata.

  ## Parameters

  - `original_metadata` - The original metadata map
  - `enrichment` - The enrichment to apply (map)
  - `enrichment_source` - Source of the enrichment (string)

  ## Returns

  - `{:ok, enriched_metadata}` - Metadata with enrichment chain

  ## Examples

      {:ok, enriched} = IRPVM.ArchitectureHardening.enrich_metadata(
        %{user: "test"},
        %{session_id: "sess-123"},
        "session_context"
      )
  """
  @spec enrich_metadata(map(), map(), String.t()) :: {:ok, enriched_metadata()}
  @doc """
  Executes enrich metadata.

    iex> IRPVM.ArchitectureHardening.enrich_metadata(arg_1, arg_1, arg_1)
    result

    iex> IRPVM.ArchitectureHardening.enrich_metadata(arg_2, arg_2, arg_2)
    result

    iex> IRPVM.ArchitectureHardening.enrich_metadata(arg_3, arg_3, arg_3)
    result
  """
  def enrich_metadata(original_metadata, enrichment, enrichment_source)
      when is_map(original_metadata) and is_map(enrichment) and is_binary(enrichment_source) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    enrichment_record = %{
      enrichment: enrichment,
      source: enrichment_source,
      applied_at: now,
      hash: hash_map(enrichment)
    }

    # Check if this is already an enriched metadata structure
    case original_metadata do
      %{original: orig, enrichments: existing_enrichments, enrichment_chain: chain} ->
        # Append to existing enrichment chain
        updated = %{
          original: orig,
          enrichments: existing_enrichments ++ [enrichment_record],
          enriched_at: now,
          enrichment_chain: chain ++ [enrichment_source],
          current: Map.merge(get_current_metadata(original_metadata), enrichment)
        }
        {:ok, updated}

      _ ->
        # First enrichment - create structure
        enriched = %{
          original: original_metadata,
          enrichments: [enrichment_record],
          enriched_at: now,
          enrichment_chain: [enrichment_source],
          current: Map.merge(original_metadata, enrichment)
        }
        {:ok, enriched}
    end
  end

  @doc """
  Gets the current state of enriched metadata (with all enrichments applied).
  """
  @spec get_current_metadata(enriched_metadata() | map()) :: map()
  @doc """
  Gets current metadata from the map.

    iex> IRPVM.ArchitectureHardening.get_current_metadata(%{key: "value"})
    {:ok, result}

    iex> IRPVM.ArchitectureHardening.get_current_metadata(%{key: "value"})
    {:ok, result}

    iex> IRPVM.ArchitectureHardening.get_current_metadata(%{key: "value"})
    {:ok, result}
  """
  def get_current_metadata(%{current: current}), do: current
  def get_current_metadata(%{original: orig}), do: orig
  def get_current_metadata(metadata) when is_map(metadata), do: metadata

  # ============================================================================
  # Public API - Session Context Storage
  # ============================================================================

  @doc """
  Stores session context with full integrity tracking.

  Replaces stub storage implementations with robust ETS-backed storage
  that includes checksums and audit trails.

  ## Parameters

  - `session_id` - Unique session identifier
  - `context` - Session context map
  - `opts` - Storage options

  ## Options

  - `:ttl` - Time to live in seconds (default: 3600)
  - `:overwrite` - Whether to overwrite existing (default: true)

  ## Returns

  - `{:ok, storage_receipt}` - Success with storage receipt
  - `{:error, reason}` - Storage failure
  """
  @spec store_session_context(String.t(), map(), keyword()) ::
          {:ok, map()} | {:error, term()}
  def store_session_context(session_id, context, opts \\ [])
      when is_binary(session_id) and is_map(context) do
    ensure_initialized()
    ttl = Keyword.get(opts, :ttl, 3600)
    overwrite = Keyword.get(opts, :overwrite, true)

    # Check for existing if not overwriting
    if not overwrite and :ets.lookup(@session_storage_table, session_id) != [] do
      {:error, :session_exists}
    else
      now = DateTime.utc_now() |> DateTime.truncate(:second)
      context_checksum = hash_map(context)

      storage_record = %{
        session_id: session_id,
        context: context,
        checksum: context_checksum,
        stored_at: now,
        expires_at: DateTime.add(now, ttl, :second),
        ttl: ttl,
        version: 1
      }

      :ets.insert(@session_storage_table, {session_id, storage_record})

      receipt = %{
        session_id: session_id,
        checksum: context_checksum,
        stored_at: now,
        expires_at: storage_record.expires_at
      }

      Logger.debug("[ArchitectureHardening] Stored session context: #{session_id}")
      {:ok, receipt}
    end
  end

  @doc """
  Retrieves session context with integrity verification.
  """
  @spec get_session_context(String.t()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets session context given session id.

    iex> IRPVM.ArchitectureHardening.get_session_context("id_1")
    {:ok, result}

    iex> IRPVM.ArchitectureHardening.get_session_context("id_2")
    {:ok, result}

    iex> IRPVM.ArchitectureHardening.get_session_context("id_3")
    {:ok, result}
  """
  def get_session_context(session_id) when is_binary(session_id) do
    ensure_initialized()
    case :ets.lookup(@session_storage_table, session_id) do
      [{^session_id, record}] ->
        now = DateTime.utc_now() |> DateTime.truncate(:second)

        cond do
          DateTime.compare(record.expires_at, now) == :lt ->
            :ets.delete(@session_storage_table, session_id)
            {:error, :expired}

          hash_map(record.context) != record.checksum ->
            {:error, :integrity_violation}

          true ->
            {:ok, record.context}
        end

      [] ->
        {:error, :not_found}
    end
  end

  @doc """
  Updates session context with version tracking.
  """
  @spec update_session_context(String.t(), map()) :: {:ok, map()} | {:error, term()}
  @doc """
  Updates session context given session id and given updates.

    iex> IRPVM.ArchitectureHardening.update_session_context("id_1", ~D[2024-01-01])
    {:ok, updated}

    iex> IRPVM.ArchitectureHardening.update_session_context("id_2", ~D[2024-01-02])
    {:ok, updated}

    iex> IRPVM.ArchitectureHardening.update_session_context("id_3", ~D[2024-01-03])
    {:ok, updated}
  """
  def update_session_context(session_id, updates) when is_binary(session_id) and is_map(updates) do
    ensure_initialized()
    case :ets.lookup(@session_storage_table, session_id) do
      [{^session_id, record}] ->
        now = DateTime.utc_now() |> DateTime.truncate(:second)
        updated_context = Map.merge(record.context, updates)
        new_checksum = hash_map(updated_context)

        updated_record = %{
          record
          | context: updated_context,
            checksum: new_checksum,
            stored_at: now,
            version: record.version + 1
        }

        :ets.insert(@session_storage_table, {session_id, updated_record})

        {:ok, %{
          session_id: session_id,
          checksum: new_checksum,
          version: updated_record.version
        }}

      [] ->
        {:error, :not_found}
    end
  end

  # ============================================================================
  # Public API - Blackboard Key Generation
  # ============================================================================

  @doc """
  Generates a deterministic, collision-resistant blackboard key.

  Uses a structured approach to key generation that ensures:
  - Determinism (same inputs = same key)
  - Collision resistance (unique inputs = unique keys)
  - Namespace isolation (different namespaces can't collide)

  ## Parameters

  - `namespace` - Key namespace (e.g., "pvm:execution", "ir:graphs")
  - `components` - Key components (list of strings or map)
  - `opts` - Generation options

  ## Options

  - `:separator` - Component separator (default: ":")
  - `:hash_suffix` - Add hash suffix for collision resistance (default: true)
  - `:max_length` - Maximum key length (default: 256)

  ## Returns

  - `{:ok, key}` - Generated key
  - `{:error, reason}` - Generation failure

  ## Examples

      {:ok, key} = IRPVM.ArchitectureHardening.generate_blackboard_key(
        "pvm:execution",
        ["exec-123", "instructions", "inst-456"]
      )
      # => {:ok, "pvm:execution:exec-123:instructions:inst-456:h8f2a9b1"}
  """
  @spec generate_blackboard_key(String.t(), list() | map(), keyword()) ::
          {:ok, String.t()} | {:error, term()}
  def generate_blackboard_key(namespace, components, opts \\ [])
      when is_binary(namespace) do
    separator = Keyword.get(opts, :separator, ":")
    hash_suffix = Keyword.get(opts, :hash_suffix, true)
    max_length = Keyword.get(opts, :max_length, 256)

    # Normalize components to list
    component_list = normalize_key_components(components)

    # Validate components
    with :ok <- validate_key_components(namespace, component_list) do
      # Build base key
      base_key = Enum.join([namespace | component_list], separator)

      # Add hash suffix for collision resistance
      key =
        if hash_suffix do
          hash = generate_key_hash(namespace, component_list)
          "#{base_key}#{separator}#{hash}"
        else
          base_key
        end

      # Truncate if necessary
      final_key =
        if String.length(key) > max_length do
          truncate_key(key, max_length)
        else
          key
        end

      {:ok, final_key}
    end
  end

  @doc """
  Parses a blackboard key back into its components.
  """
  @spec parse_blackboard_key(String.t()) :: {:ok, map()} | {:error, term()}
  @doc """
  Parses blackboard key given key.

    iex> IRPVM.ArchitectureHardening.parse_blackboard_key(arg_1)
    {:ok, parsed}

    iex> IRPVM.ArchitectureHardening.parse_blackboard_key(arg_2)
    {:ok, parsed}

    iex> IRPVM.ArchitectureHardening.parse_blackboard_key(arg_3)
    {:ok, parsed}
  """
  def parse_blackboard_key(key) when is_binary(key) do
    parts = String.split(key, ":")

    case parts do
      [namespace | rest] when length(rest) >= 1 ->
        # Check if last part is a hash suffix (8 lowercase hex chars)
        {components, hash} =
          case List.last(rest) do
            potential_hash when byte_size(potential_hash) == 8 ->
              # Verify it looks like a hex hash (all lowercase hex chars)
              if Regex.match?(~r/^[a-f0-9]{8}$/, potential_hash) do
                {Enum.drop(rest, -1), potential_hash}
              else
                {rest, nil}
              end
            _ ->
              {rest, nil}
          end

        {:ok, %{
          namespace: namespace,
          components: components,
          hash_suffix: hash,
          original_key: key
        }}

      _ ->
        {:error, :invalid_key_format}
    end
  end

  # ============================================================================
  # Public API - MCP Call Provenance
  # ============================================================================

  @doc """
  Tracks an MCP call with full provenance information.

  Creates an auditable record of MCP tool invocations including:
  - Caller identification
  - Call chain (parent calls)
  - Arguments and results
  - Timing information

  ## Parameters

  - `execution_id` - Current execution ID
  - `tool` - MCP tool name
  - `args` - Tool arguments
  - `opts` - Tracking options

  ## Options

  - `:parent_call_id` - ID of parent call (for call chains)
  - `:caller` - Caller identifier
  - `:skip_result_hash` - Don't hash the result (default: false)

  ## Returns

  - `{:ok, call_id}` - Success with call ID for tracking
  """
  @spec track_mcp_call(String.t(), String.t(), map(), keyword()) :: {:ok, String.t()}
  @doc """
  Executes track mcp call.

    iex> IRPVM.ArchitectureHardening.track_mcp_call("id_1", arg_1, arg_1, arg_1)
    result

    iex> IRPVM.ArchitectureHardening.track_mcp_call("id_2", arg_2, arg_2, arg_2)
    result

    iex> IRPVM.ArchitectureHardening.track_mcp_call("id_3", arg_3, arg_3, arg_3)
    result
  """
  def track_mcp_call(execution_id, tool, args, opts \\ [])
      when is_binary(execution_id) and is_binary(tool) and is_map(args) do
    ensure_initialized()
    call_id = generate_call_id()
    parent_call_id = Keyword.get(opts, :parent_call_id)
    caller = Keyword.get(opts, :caller, "unknown")
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    provenance_record = %{
      call_id: call_id,
      execution_id: execution_id,
      tool: tool,
      args: sanitize_args(args),
      args_hash: hash_map(args),
      caller: caller,
      parent_call_id: parent_call_id,
      timestamp: now,
      result_hash: nil,
      status: :pending
    }

    :ets.insert(@provenance_table, {{execution_id, call_id}, provenance_record})

    Logger.debug("[ArchitectureHardening] Tracked MCP call: #{tool} (#{call_id})")
    {:ok, call_id}
  end

  @doc """
  Records the result of an MCP call.
  """
  @spec record_mcp_result(String.t(), String.t(), term(), atom()) :: :ok | {:error, term()}
  @doc """
  Executes record mcp result.

    iex> IRPVM.ArchitectureHardening.record_mcp_result("id_1", "id_1", arg_1, arg_1)
    result

    iex> IRPVM.ArchitectureHardening.record_mcp_result("id_2", "id_2", arg_2, arg_2)
    result

    iex> IRPVM.ArchitectureHardening.record_mcp_result("id_3", "id_3", arg_3, arg_3)
    result
  """
  def record_mcp_result(execution_id, call_id, result, status \\ :completed)
      when is_binary(execution_id) and is_binary(call_id) do
    ensure_initialized()
    key = {execution_id, call_id}

    case :ets.lookup(@provenance_table, key) do
      [{^key, record}] ->
        result_hash = hash_term(result)
        completed_at = DateTime.utc_now() |> DateTime.truncate(:second)

        updated_record =
          record
          |> Map.put(:result_hash, result_hash)
          |> Map.put(:status, status)
          |> Map.put(:completed_at, completed_at)
          |> Map.put(:duration_ms, DateTime.diff(completed_at, record.timestamp, :millisecond))

        :ets.insert(@provenance_table, {key, updated_record})
        :ok

      [] ->
        {:error, :call_not_found}
    end
  end

  @doc """
  Gets the provenance chain for an MCP call.
  """
  @spec get_provenance_chain(String.t(), String.t()) :: {:ok, [provenance_record()]} | {:error, term()}
  @doc """
  Gets provenance chain given execution id and given call id.

    iex> IRPVM.ArchitectureHardening.get_provenance_chain("id_1", "id_1")
    {:ok, result}

    iex> IRPVM.ArchitectureHardening.get_provenance_chain("id_2", "id_2")
    {:ok, result}

    iex> IRPVM.ArchitectureHardening.get_provenance_chain("id_3", "id_3")
    {:ok, result}
  """
  def get_provenance_chain(execution_id, call_id) when is_binary(execution_id) and is_binary(call_id) do
    ensure_initialized()
    chain = build_provenance_chain(execution_id, call_id, [])
    # Chain is built from child to parent, so return as-is (oldest first)
    {:ok, chain}
  end

  # ============================================================================
  # Public API - Replay Checksum Verification
  # ============================================================================

  @doc """
  Creates a checksum for replay verification.

  Generates a cryptographic checksum of execution state that can be
  used to verify replay integrity.

  ## Parameters

  - `execution_id` - Execution identifier
  - `state` - Current execution state to checksum
  - `opts` - Checksum options

  ## Returns

  - `{:ok, checksum_record}` - Checksum record with verification data
  """
  @spec create_replay_checksum(String.t(), map(), keyword()) :: {:ok, map()}
  @doc """
  Creates replay checksum given execution id and given state.

    iex> IRPVM.ArchitectureHardening.create_replay_checksum("id_1", %{}, arg_1)
    {:ok, struct}

    iex> IRPVM.ArchitectureHardening.create_replay_checksum("id_2", %{}, arg_2)
    {:ok, struct}

    iex> IRPVM.ArchitectureHardening.create_replay_checksum("id_3", %{}, arg_3)
    {:ok, struct}
  """
  def create_replay_checksum(execution_id, state, opts \\ [])
      when is_binary(execution_id) and is_map(state) do
    ensure_initialized()
    algorithm = Keyword.get(opts, :algorithm, @default_checksum_algorithm)
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    # Extract key state components for checksumming
    checksum_input = %{
      execution_id: execution_id,
      instruction_pointer: Map.get(state, :instruction_pointer, 0),
      registers: Map.get(state, :registers, %{}),
      stack: Map.get(state, :stack, []),
      variables: Map.get(state, :variables, %{})
    }

    checksum = compute_checksum(checksum_input, algorithm)
    sequence = get_next_checksum_sequence(execution_id)

    checksum_record = %{
      checksum_id: "chk_#{execution_id}_#{sequence}",
      execution_id: execution_id,
      checksum: checksum,
      algorithm: algorithm,
      sequence: sequence,
      created_at: now,
      state_hash: hash_map(state)
    }

    :ets.insert(@checksum_table, {{execution_id, sequence}, checksum_record})

    Logger.debug("[ArchitectureHardening] Created replay checksum: #{checksum_record.checksum_id}")
    {:ok, checksum_record}
  end

  @doc """
  Verifies a replay checksum against current state.
  """
  @spec verify_replay_checksum(String.t(), String.t(), map()) :: :ok | {:error, term()}
  @doc """
  Verifies replay checksum given execution id and given expected checksum and given current state.

    iex> IRPVM.ArchitectureHardening.verify_replay_checksum("id_1", arg_1, %{})
    result

    iex> IRPVM.ArchitectureHardening.verify_replay_checksum("id_2", arg_2, %{})
    result

    iex> IRPVM.ArchitectureHardening.verify_replay_checksum("id_3", arg_3, %{})
    result
  """
  def verify_replay_checksum(execution_id, expected_checksum, current_state)
      when is_binary(execution_id) and is_binary(expected_checksum) and is_map(current_state) do
    ensure_initialized()
    checksum_input = %{
      execution_id: execution_id,
      instruction_pointer: Map.get(current_state, :instruction_pointer, 0),
      registers: Map.get(current_state, :registers, %{}),
      stack: Map.get(current_state, :stack, []),
      variables: Map.get(current_state, :variables, %{})
    }

    computed = compute_checksum(checksum_input, @default_checksum_algorithm)

    if computed == expected_checksum do
      :ok
    else
      {:error, {:checksum_mismatch, %{expected: expected_checksum, computed: computed}}}
    end
  end

  @doc """
  Gets all checksums for an execution (for replay verification).
  """
  @spec get_execution_checksums(String.t()) :: {:ok, [map()]}
  @doc """
  Gets execution checksums given execution id.

    iex> IRPVM.ArchitectureHardening.get_execution_checksums("id_1")
    {:ok, result}

    iex> IRPVM.ArchitectureHardening.get_execution_checksums("id_2")
    {:ok, result}

    iex> IRPVM.ArchitectureHardening.get_execution_checksums("id_3")
    {:ok, result}
  """
  def get_execution_checksums(execution_id) when is_binary(execution_id) do
    ensure_initialized()
    checksums =
      :ets.match_object(@checksum_table, {{execution_id, :_}, :_})
      |> Enum.map(fn {_key, record} -> record end)
      |> Enum.sort_by(& &1.sequence)

    {:ok, checksums}
  end

  # ============================================================================
  # Public API - Context Manifest
  # ============================================================================

  @doc """
  Creates a context manifest for META introspection.

  A manifest provides a complete view of an execution context including:
  - Component inventories
  - Cross-references
  - Integrity checksums
  - Version information

  ## Parameters

  - `execution_id` - Execution identifier
  - `components` - Map of component types to component data
  - `opts` - Manifest options

  ## Returns

  - `{:ok, manifest}` - Created manifest
  """
  @spec create_context_manifest(String.t(), map(), keyword()) :: {:ok, context_manifest()}
  @doc """
  Creates context manifest given execution id and given components.

    iex> IRPVM.ArchitectureHardening.create_context_manifest("id_1", arg_1, arg_1)
    {:ok, struct}

    iex> IRPVM.ArchitectureHardening.create_context_manifest("id_2", arg_2, arg_2)
    {:ok, struct}

    iex> IRPVM.ArchitectureHardening.create_context_manifest("id_3", arg_3, arg_3)
    {:ok, struct}
  """
  def create_context_manifest(execution_id, components, opts \\ [])
      when is_binary(execution_id) and is_map(components) do
    ensure_initialized()
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    # Use microseconds + unique integer for truly unique IDs
    manifest_id = "manifest_#{execution_id}_#{:erlang.system_time(:microsecond)}_#{:erlang.unique_integer([:positive])}"

    # Compute checksums for each component
    component_checksums =
      components
      |> Enum.map(fn {key, value} -> {key, hash_map(value)} end)
      |> Enum.into(%{})

    # Build cross-references
    cross_refs = build_cross_references(components)

    manifest = %{
      manifest_id: manifest_id,
      execution_id: execution_id,
      created_at: now,
      version: @vsn,
      components: %{
        ir: Map.get(components, :ir),
        pvm: Map.get(components, :pvm),
        session: Map.get(components, :session),
        blackboard: Map.get(components, :blackboard),
        provenance: Map.get(components, :provenance)
      },
      checksums: %{
        components: component_checksums,
        manifest: nil  # Will be computed below
      },
      cross_references: cross_refs,
      metadata: %{
        component_count: map_size(components),
        creation_opts: Keyword.take(opts, [:include_timestamps, :include_provenance]),
        node: node()
      }
    }

    # Compute manifest checksum (excluding the manifest checksum itself)
    manifest_checksum = hash_map(Map.delete(manifest.checksums, :manifest))
    final_manifest = put_in(manifest.checksums.manifest, manifest_checksum)

    :ets.insert(@manifest_table, {manifest_id, final_manifest})

    Logger.debug("[ArchitectureHardening] Created context manifest: #{manifest_id}")
    {:ok, final_manifest}
  end

  @doc """
  Retrieves a context manifest by ID.
  """
  @spec get_context_manifest(String.t()) :: {:ok, context_manifest()} | {:error, :not_found}
  @doc """
  Gets context manifest given manifest id.

    iex> IRPVM.ArchitectureHardening.get_context_manifest("id_1")
    {:ok, result}

    iex> IRPVM.ArchitectureHardening.get_context_manifest("id_2")
    {:ok, result}

    iex> IRPVM.ArchitectureHardening.get_context_manifest("id_3")
    {:ok, result}
  """
  def get_context_manifest(manifest_id) when is_binary(manifest_id) do
    ensure_initialized()
    case :ets.lookup(@manifest_table, manifest_id) do
      [{^manifest_id, manifest}] -> {:ok, manifest}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Validates manifest integrity.
  """
  @spec validate_manifest_integrity(context_manifest()) :: :ok | {:error, term()}
  @doc """
  Validates manifest integrity.

    iex> IRPVM.ArchitectureHardening.validate_manifest_integrity(match_1)
    {:ok, validated}

    iex> IRPVM.ArchitectureHardening.validate_manifest_integrity(match_2)
    {:ok, validated}

    iex> IRPVM.ArchitectureHardening.validate_manifest_integrity(match_3)
    {:ok, validated}
  """
  def validate_manifest_integrity(%{checksums: checksums} = _manifest) do
    # Recompute manifest checksum
    computed = hash_map(Map.delete(checksums, :manifest))

    if computed == checksums.manifest do
      :ok
    else
      {:error, :manifest_integrity_violation}
    end
  end

  @doc """
  Lists all manifests for an execution.
  """
  @spec list_execution_manifests(String.t()) :: {:ok, [context_manifest()]}
  @doc """
  Lists execution manifests given execution id.

    iex> IRPVM.ArchitectureHardening.list_execution_manifests("id_1")
    [...]

    iex> IRPVM.ArchitectureHardening.list_execution_manifests("id_2")
    [...]

    iex> IRPVM.ArchitectureHardening.list_execution_manifests("id_3")
    [...]
  """
  def list_execution_manifests(execution_id) when is_binary(execution_id) do
    ensure_initialized()
    manifests =
      :ets.tab2list(@manifest_table)
      |> Enum.filter(fn {_id, manifest} -> manifest.execution_id == execution_id end)
      |> Enum.map(fn {_id, manifest} -> manifest end)
      |> Enum.sort_by(& &1.created_at, {:desc, DateTime})

    {:ok, manifests}
  end

  # ============================================================================
  # Public API - Hardened Context Creation
  # ============================================================================

  @doc """
  Creates a fully hardened execution context.

  This is the main entry point for creating a new execution with all
  hardening features enabled.

  ## Parameters

  - `opts` - Context options

  ## Options

  - `:execution_id` - Custom execution ID (default: auto-generated)
  - `:session_id` - Associated session ID
  - `:enable_provenance` - Enable MCP call tracking (default: true)
  - `:enable_checksums` - Enable replay checksums (default: true)
  - `:enable_manifests` - Enable context manifests (default: true)

  ## Returns

  - `{:ok, hardened_context}` - Fully initialized hardened context
  """
  @spec create_hardened_context(keyword()) :: {:ok, map()}
  @doc """
  Creates hardened context.

    iex> IRPVM.ArchitectureHardening.create_hardened_context(arg_1)
    {:ok, struct}

    iex> IRPVM.ArchitectureHardening.create_hardened_context(arg_2)
    {:ok, struct}

    iex> IRPVM.ArchitectureHardening.create_hardened_context(arg_3)
    {:ok, struct}
  """
  def create_hardened_context(opts \\ []) do
    execution_id = Keyword.get(opts, :execution_id, generate_execution_id())
    session_id = Keyword.get(opts, :session_id, generate_session_id())

    {:ok, timestamp} = inject_timestamp(:hardening, %{execution_id: execution_id})

    context = %{
      execution_id: execution_id,
      session_id: session_id,
      created_at: timestamp.timestamp,
      timestamp_provenance: timestamp,
      hardening_version: @vsn,
      features: %{
        provenance_tracking: Keyword.get(opts, :enable_provenance, true),
        checksum_verification: Keyword.get(opts, :enable_checksums, true),
        manifest_generation: Keyword.get(opts, :enable_manifests, true)
      },
      state: %{
        instruction_pointer: 0,
        registers: %{},
        stack: [],
        variables: %{}
      }
    }

    # Store initial session context
    {:ok, _receipt} = store_session_context(session_id, context)

    # Create initial manifest if enabled
    if context.features.manifest_generation do
      {:ok, _manifest} = create_context_manifest(execution_id, %{
        initial_state: context.state,
        session: %{session_id: session_id}
      })
    end

    # Create initial checksum if enabled
    if context.features.checksum_verification do
      {:ok, _checksum} = create_replay_checksum(execution_id, context.state)
    end

    Logger.info("[ArchitectureHardening] Created hardened context: #{execution_id}")
    {:ok, context}
  end

  # ============================================================================
  # Private Helpers - ETS Operations
  # ============================================================================

  defp init_ets_tables do
    # Session storage table
    ensure_ets_table(@session_storage_table, [:set, :public, :named_table, read_concurrency: true])

    # Provenance tracking table
    ensure_ets_table(@provenance_table, [:set, :public, :named_table, read_concurrency: true])

    # Context manifests table
    ensure_ets_table(@manifest_table, [:set, :public, :named_table, read_concurrency: true])

    # Replay checksums table
    ensure_ets_table(@checksum_table, [:ordered_set, :public, :named_table, read_concurrency: true])

    :ok
  end

  defp ensure_ets_table(name, opts) do
    case :ets.whereis(name) do
      :undefined ->
        :ets.new(name, opts)
      _ ->
        :ok
    end
  rescue
    ArgumentError ->
      # Table might have been created by another process
      :ok
  end

  @doc """
  Ensures ETS tables exist. Called automatically when needed.
  Safe to call multiple times.
  """
  @spec ensure_initialized() :: :ok
  def ensure_initialized do
    init_ets_tables()
  end

  # ============================================================================
  # Private Helpers - Hashing and Checksums
  # ============================================================================

  defp hash_map(map) when is_map(map) do
    map
    |> Jason.encode!()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
    |> String.slice(0, 16)
  end

  defp hash_map(value) do
    value
    |> Jason.encode!()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
    |> String.slice(0, 16)
  end

  defp hash_term(term) do
    term
    |> :erlang.term_to_binary()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
    |> String.slice(0, 16)
  end

  defp compute_checksum(data, :sha256) do
    data
    |> Jason.encode!()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
  end

  defp compute_checksum(data, :sha512) do
    data
    |> Jason.encode!()
    |> then(&:crypto.hash(:sha512, &1))
    |> Base.encode16(case: :lower)
  end

  # ============================================================================
  # Private Helpers - Key Generation
  # ============================================================================

  defp generate_nonce do
    :crypto.strong_rand_bytes(16)
    |> Base.encode16(case: :lower)
  end

  defp generate_execution_id do
    timestamp = :erlang.system_time(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "exec_#{timestamp}_#{random}"
  end

  defp generate_session_id do
    timestamp = :erlang.system_time(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "sess_#{timestamp}_#{random}"
  end

  defp generate_call_id do
    timestamp = :erlang.system_time(:microsecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "call_#{timestamp}_#{random}"
  end

  defp generate_key_hash(namespace, components) do
    input = "#{namespace}:#{Enum.join(components, ":")}"
    :crypto.hash(:sha256, input)
    |> Base.encode16(case: :lower)
    |> String.slice(0, 8)
  end

  defp truncate_key(key, max_length) do
    hash = :crypto.hash(:sha256, key) |> Base.encode16(case: :lower) |> String.slice(0, 8)
    truncated = String.slice(key, 0, max_length - 9)
    "#{truncated}:#{hash}"
  end

  # ============================================================================
  # Private Helpers - Validation
  # ============================================================================

  defp valid_timestamp_source?(source) do
    source in [:ir, :pvm, :mcp, :session, :hardening, :blackboard, :checkpoint]
  end

  defp normalize_key_components(components) when is_list(components) do
    Enum.map(components, &to_string/1)
  end

  defp normalize_key_components(components) when is_map(components) do
    components
    |> Enum.sort_by(fn {k, _v} -> k end)
    |> Enum.flat_map(fn {k, v} -> [to_string(k), to_string(v)] end)
  end

  defp validate_key_components(namespace, components) do
    cond do
      byte_size(namespace) == 0 ->
        {:error, :empty_namespace}

      Enum.any?(components, &(byte_size(&1) == 0)) ->
        {:error, :empty_component}

      String.contains?(namespace, "\n") or Enum.any?(components, &String.contains?(&1, "\n")) ->
        {:error, :invalid_characters}

      true ->
        :ok
    end
  end

  defp sanitize_args(args) when is_map(args) do
    # Remove sensitive keys from args before storage
    sensitive_keys = ["password", "secret", "token", "api_key", "credentials"]

    args
    |> Enum.map(fn {k, v} ->
      if Enum.any?(sensitive_keys, &String.contains?(String.downcase(to_string(k)), &1)) do
        {k, "[REDACTED]"}
      else
        {k, v}
      end
    end)
    |> Enum.into(%{})
  end

  # ============================================================================
  # Private Helpers - Storage Operations
  # ============================================================================

  defp store_timestamp_record(execution_id, record) do
    key = {execution_id, record.nonce}
    # Use provenance table for timestamp records
    :ets.insert(@provenance_table, {key, %{type: :timestamp, data: record}})
  end

  defp lookup_timestamp_record(%{nonce: nonce} = _record) do
    # Search across all executions for this nonce
    case :ets.match_object(@provenance_table, {{:_, nonce}, %{type: :timestamp, data: :_}}) do
      [match | _] -> {:ok, match}
      [] -> {:error, :not_found}
    end
  end

  defp get_next_checksum_sequence(execution_id) do
    case :ets.match(@checksum_table, {{execution_id, :"$1"}, :_}) do
      [] -> 1
      sequences -> Enum.max(List.flatten(sequences)) + 1
    end
  end

  # ============================================================================
  # Private Helpers - Provenance Chain
  # ============================================================================

  defp build_provenance_chain(_execution_id, nil, acc), do: acc

  defp build_provenance_chain(execution_id, call_id, acc) do
    key = {execution_id, call_id}

    case :ets.lookup(@provenance_table, key) do
      [{^key, record}] ->
        build_provenance_chain(execution_id, record.parent_call_id, [record | acc])

      [] ->
        acc
    end
  end

  # ============================================================================
  # Private Helpers - Cross References
  # ============================================================================

  defp build_cross_references(components) do
    # Build cross-references between components
    refs = %{}

    # IR to PVM references
    refs =
      case {Map.get(components, :ir), Map.get(components, :pvm)} do
        {%{case_id: case_id}, %{source_ir_id: source_id}} when case_id == source_id ->
          Map.put(refs, :ir_pvm_link, %{ir_id: case_id, pvm_source: source_id, valid: true})
        _ ->
          refs
      end

    # Session to execution references
    refs =
      case Map.get(components, :session) do
        %{session_id: sid, execution_id: eid} ->
          Map.put(refs, :session_execution_link, %{session_id: sid, execution_id: eid})
        _ ->
          refs
      end

    refs
  end
end
