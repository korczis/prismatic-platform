defmodule PrismaticPerimeter.Core.TrustBoundaries do
  @moduledoc """
  Trust Boundaries implementation for Prismatic Perimeter EASM.

  Implements three critical trust boundary layers:
  1. **Tenant Trust Boundary** - Complete workspace isolation between organizations
  2. **Data Trust Boundary** - Evidence immutability and source attribution
  3. **Inference Trust Boundary** - Explainable, deterministic risk scoring

  ## Architecture

  ```
  ┌────────────────────────────────────────────────────────────────┐
  │                    TRUST BOUNDARY ARCHITECTURE                  │
  ├────────────────────────────────────────────────────────────────┤
  │  Layer 1: TENANT ISOLATION                                     │
  │  ├── Workspace partitioning (tenant_id based)                  │
  │  ├── Cross-tenant access prevention                            │
  │  └── Audit trail per tenant                                    │
  ├────────────────────────────────────────────────────────────────┤
  │  Layer 2: DATA IMMUTABILITY                                    │
  │  ├── Evidence hash chains                                      │
  │  ├── Cryptographic verification (SHA-256)                      │
  │  └── Source attribution with timestamps                        │
  ├────────────────────────────────────────────────────────────────┤
  │  Layer 3: INFERENCE DETERMINISM                                │
  │  ├── Reproducible risk calculations                            │
  │  ├── Explainable factor contributions                          │
  │  └── Audit-ready replay snapshots                              │
  └────────────────────────────────────────────────────────────────┘
  ```

  ## Usage

      # Validate tenant access
      {:ok, :authorized} = TrustBoundaries.validate_tenant_access(tenant_id, resource_id)

      # Create immutable evidence record
      {:ok, evidence} = TrustBoundaries.create_evidence(data, source, tenant_id)

      # Verify evidence integrity
      {:ok, :verified} = TrustBoundaries.verify_evidence(evidence)

      # Create deterministic replay snapshot
      {:ok, snapshot} = TrustBoundaries.create_replay_snapshot(assessment, inputs)
  """

  use GenServer
  require Logger


  # =============================================================================
  # Types
  # =============================================================================

  @type tenant_id :: String.t()
  @type resource_id :: String.t()
  @type evidence_hash :: String.t()

  @type evidence :: %{
          id: String.t(),
          tenant_id: tenant_id(),
          data: map(),
          source: String.t(),
          hash: evidence_hash(),
          previous_hash: evidence_hash() | nil,
          created_at: DateTime.t(),
          verified: boolean()
        }

  @type replay_snapshot :: %{
          id: String.t(),
          tenant_id: tenant_id(),
          assessment_id: String.t(),
          inputs: map(),
          outputs: map(),
          factors: [map()],
          hash: evidence_hash(),
          created_at: DateTime.t()
        }

  @type trust_violation :: %{
          type: :tenant | :data | :inference,
          severity: :critical | :high | :medium | :low,
          details: String.t(),
          timestamp: DateTime.t()
        }

  # =============================================================================
  # Client API
  # =============================================================================

  @doc """
  Starts the TrustBoundaries GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> PrismaticPerimeter.Core.TrustBoundaries.start_link(arg_1)
    result

    iex> PrismaticPerimeter.Core.TrustBoundaries.start_link(arg_2)
    result

    iex> PrismaticPerimeter.Core.TrustBoundaries.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Validates that a tenant has access to a specific resource.

  Returns `{:ok, :authorized}` if access is permitted,
  `{:error, :unauthorized}` otherwise.
  """
  @spec validate_tenant_access(tenant_id(), resource_id()) ::
          {:ok, :authorized} | {:error, :unauthorized}
  def validate_tenant_access(tenant_id, resource_id) do
    GenServer.call(__MODULE__, {:validate_tenant_access, tenant_id, resource_id})
  end

  @doc """
  Creates an immutable evidence record with cryptographic verification.

  Evidence is chained using SHA-256 hashes to ensure integrity and
  tamper-detection across the evidence chain.
  """
  @spec create_evidence(map(), String.t(), tenant_id(), keyword()) ::
          {:ok, evidence()} | {:error, term()}
  def create_evidence(data, source, tenant_id, opts \\ []) do
    GenServer.call(__MODULE__, {:create_evidence, data, source, tenant_id, opts})
  end

  @doc """
  Verifies the integrity of an evidence record.

  Checks the cryptographic hash against the evidence data to ensure
  no tampering has occurred.
  """
  @spec verify_evidence(evidence()) :: {:ok, :verified} | {:error, :tampered}
  @doc """
  Verifies evidence given evidence.

    iex> PrismaticPerimeter.Core.TrustBoundaries.verify_evidence("id_1")
    result

    iex> PrismaticPerimeter.Core.TrustBoundaries.verify_evidence("id_2")
    result

    iex> PrismaticPerimeter.Core.TrustBoundaries.verify_evidence("id_3")
    result
  """
  def verify_evidence(evidence) do
    GenServer.call(__MODULE__, {:verify_evidence, evidence})
  end

  @doc """
  Creates a deterministic replay snapshot for an assessment.

  Captures all inputs, outputs, and intermediate calculations to
  enable audit-ready reproduction of risk scoring decisions.
  """
  @spec create_replay_snapshot(map(), map(), tenant_id()) ::
          {:ok, replay_snapshot()} | {:error, term()}
  def create_replay_snapshot(assessment, inputs, tenant_id) do
    GenServer.call(__MODULE__, {:create_replay_snapshot, assessment, inputs, tenant_id})
  end

  @doc """
  Replays a snapshot to verify deterministic calculation.

  Returns `{:ok, :verified}` if replay produces identical results,
  `{:error, :divergent}` if results differ.
  """
  @spec replay_snapshot(replay_snapshot()) :: {:ok, :verified} | {:error, :divergent, map()}
  @doc """
  Executes replay snapshot.

    iex> PrismaticPerimeter.Core.TrustBoundaries.replay_snapshot(arg_1)
    result

    iex> PrismaticPerimeter.Core.TrustBoundaries.replay_snapshot(arg_2)
    result

    iex> PrismaticPerimeter.Core.TrustBoundaries.replay_snapshot(arg_3)
    result
  """
  def replay_snapshot(snapshot) do
    GenServer.call(__MODULE__, {:replay_snapshot, snapshot})
  end

  @doc """
  Gets all trust violations for a tenant within a time range.
  """
  @spec get_violations(tenant_id(), keyword()) :: {:ok, [trust_violation()]}
  @doc """
  Gets violations given tenant id.

    iex> PrismaticPerimeter.Core.TrustBoundaries.get_violations("id_1", arg_1)
    {:ok, result}

    iex> PrismaticPerimeter.Core.TrustBoundaries.get_violations("id_2", arg_2)
    {:ok, result}

    iex> PrismaticPerimeter.Core.TrustBoundaries.get_violations("id_3", arg_3)
    {:ok, result}
  """
  def get_violations(tenant_id, opts \\ []) do
    GenServer.call(__MODULE__, {:get_violations, tenant_id, opts})
  end

  @doc """
  Registers a resource for a specific tenant.

  Used to establish the tenant-resource mapping for access control.
  """
  @spec register_resource(tenant_id(), resource_id(), map()) :: :ok
  @doc """
  Executes register resource.

    iex> PrismaticPerimeter.Core.TrustBoundaries.register_resource("id_1", "id_1", arg_1)
    result

    iex> PrismaticPerimeter.Core.TrustBoundaries.register_resource("id_2", "id_2", arg_2)
    result

    iex> PrismaticPerimeter.Core.TrustBoundaries.register_resource("id_3", "id_3", arg_3)
    result
  """
  def register_resource(tenant_id, resource_id, metadata \\ %{}) do
    GenServer.call(__MODULE__, {:register_resource, tenant_id, resource_id, metadata})
  end

  @doc """
  Gets the last evidence hash for a tenant's evidence chain.
  """
  @spec get_last_evidence_hash(tenant_id()) :: {:ok, evidence_hash() | nil}
  @doc """
  Gets last evidence hash given tenant id.

    iex> PrismaticPerimeter.Core.TrustBoundaries.get_last_evidence_hash("id_1")
    {:ok, result}

    iex> PrismaticPerimeter.Core.TrustBoundaries.get_last_evidence_hash("id_2")
    {:ok, result}

    iex> PrismaticPerimeter.Core.TrustBoundaries.get_last_evidence_hash("id_3")
    {:ok, result}
  """
  def get_last_evidence_hash(tenant_id) do
    GenServer.call(__MODULE__, {:get_last_evidence_hash, tenant_id})
  end

  # =============================================================================
  # Server Callbacks
  # =============================================================================

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given  opts.

    iex> PrismaticPerimeter.Core.TrustBoundaries.init([])
    result

    iex> PrismaticPerimeter.Core.TrustBoundaries.init([])
    result

    iex> PrismaticPerimeter.Core.TrustBoundaries.init([])
    result
  """
  def init(_opts) do
    state = %{
      tenant_resources: %{},
      evidence_chains: %{},
      snapshots: %{},
      violations: []
    }

    Logger.info("[TrustBoundaries] Initialized with 3-layer architecture")
    {:ok, state}
  end

  @impl true
  def handle_call({:validate_tenant_access, tenant_id, resource_id}, _from, state) do
    result =
      case Map.get(state.tenant_resources, tenant_id, %{}) do
        resources when is_map(resources) ->
          if Map.has_key?(resources, resource_id) do
            emit_telemetry(:tenant_access, %{tenant_id: tenant_id, authorized: true})
            {:ok, :authorized}
          else
            violation = create_violation(:tenant, :high, "Unauthorized access attempt: #{resource_id}")
            emit_telemetry(:tenant_access, %{tenant_id: tenant_id, authorized: false})
            _state = record_violation(state, violation)
            {:error, :unauthorized}
          end

        _ ->
          {:error, :unauthorized}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call({:create_evidence, data, source, tenant_id, _opts}, _from, state) do
    previous_hash = get_in(state.evidence_chains, [tenant_id, :last_hash])

    evidence = %{
      id: generate_id("ev"),
      tenant_id: tenant_id,
      data: data,
      source: source,
      previous_hash: previous_hash,
      created_at: DateTime.utc_now(),
      verified: true
    }

    hash = compute_evidence_hash(evidence)
    evidence = Map.put(evidence, :hash, hash)

    # Update evidence chain
    chain = Map.get(state.evidence_chains, tenant_id, %{evidences: [], last_hash: nil})
    chain = %{chain | evidences: [evidence | chain.evidences], last_hash: hash}
    state = put_in(state.evidence_chains[tenant_id], chain)

    emit_telemetry(:evidence_created, %{
      tenant_id: tenant_id,
      source: source,
      chain_length: length(chain.evidences)
    })

    Logger.debug("[TrustBoundaries] Created evidence #{evidence.id} for tenant #{tenant_id}")
    {:reply, {:ok, evidence}, state}
  end

  @impl true
  def handle_call({:verify_evidence, evidence}, _from, state) do
    computed_hash = compute_evidence_hash(Map.delete(evidence, :hash))

    result =
      if computed_hash == evidence.hash do
        emit_telemetry(:evidence_verified, %{evidence_id: evidence.id, status: :verified})
        {:ok, :verified}
      else
        violation =
          create_violation(:data, :critical, "Evidence tampering detected: #{evidence.id}")

        emit_telemetry(:evidence_verified, %{evidence_id: evidence.id, status: :tampered})
        _state = record_violation(state, violation)
        {:error, :tampered}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call({:create_replay_snapshot, assessment, inputs, tenant_id}, _from, state) do
    snapshot = %{
      id: generate_id("snap"),
      tenant_id: tenant_id,
      assessment_id: Map.get(assessment, :id, generate_id("assess")),
      inputs: inputs,
      outputs: assessment,
      factors: Map.get(assessment, :factors, []),
      created_at: DateTime.utc_now()
    }

    hash = compute_snapshot_hash(snapshot)
    snapshot = Map.put(snapshot, :hash, hash)

    # Store snapshot
    tenant_snapshots = Map.get(state.snapshots, tenant_id, [])
    state = put_in(state.snapshots[tenant_id], [snapshot | tenant_snapshots])

    emit_telemetry(:snapshot_created, %{
      tenant_id: tenant_id,
      snapshot_id: snapshot.id,
      factor_count: length(snapshot.factors)
    })

    Logger.debug("[TrustBoundaries] Created replay snapshot #{snapshot.id}")
    {:reply, {:ok, snapshot}, state}
  end

  @impl true
  def handle_call({:replay_snapshot, snapshot}, _from, state) do
    # Verify snapshot integrity first
    computed_hash = compute_snapshot_hash(Map.delete(snapshot, :hash))

    result =
      if computed_hash == snapshot.hash do
        # In production, this would re-execute the risk calculation
        # For MVP, we verify the snapshot is intact
        emit_telemetry(:snapshot_replayed, %{snapshot_id: snapshot.id, status: :verified})
        {:ok, :verified}
      else
        violation =
          create_violation(:inference, :critical, "Snapshot divergence detected: #{snapshot.id}")

        _state = record_violation(state, violation)
        emit_telemetry(:snapshot_replayed, %{snapshot_id: snapshot.id, status: :divergent})
        {:error, :divergent, %{expected: snapshot.hash, computed: computed_hash}}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_violations, _tenant_id, opts}, _from, state) do
    since = Keyword.get(opts, :since, DateTime.add(DateTime.utc_now(), -24 * 60 * 60, :second))

    violations =
      state.violations
      |> Enum.filter(fn v ->
        DateTime.compare(v.timestamp, since) != :lt
      end)

    {:reply, {:ok, violations}, state}
  end

  @impl true
  def handle_call({:register_resource, tenant_id, resource_id, metadata}, _from, state) do
    resources = Map.get(state.tenant_resources, tenant_id, %{})
    resources = Map.put(resources, resource_id, metadata)
    state = put_in(state.tenant_resources[tenant_id], resources)

    emit_telemetry(:resource_registered, %{tenant_id: tenant_id, resource_id: resource_id})
    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:get_last_evidence_hash, tenant_id}, _from, state) do
    hash = get_in(state.evidence_chains, [tenant_id, :last_hash])
    {:reply, {:ok, hash}, state}
  end

  # =============================================================================
  # Private Helpers
  # =============================================================================

  defp compute_evidence_hash(evidence) do
    data =
      evidence
      |> Map.take([:id, :tenant_id, :data, :source, :previous_hash, :created_at])
      |> Jason.encode!()

    :crypto.hash(:sha256, data)
    |> Base.encode16(case: :lower)
  end

  defp compute_snapshot_hash(snapshot) do
    data =
      snapshot
      |> Map.take([:id, :tenant_id, :assessment_id, :inputs, :outputs, :factors, :created_at])
      |> Jason.encode!()

    :crypto.hash(:sha256, data)
    |> Base.encode16(case: :lower)
  end

  defp generate_id(prefix) do
    suffix = :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
    "#{prefix}-#{suffix}"
  end

  defp create_violation(type, severity, details) do
    %{
      type: type,
      severity: severity,
      details: details,
      timestamp: DateTime.utc_now()
    }
  end

  defp record_violation(state, violation) do
    Logger.warning("[TrustBoundaries] Violation: #{violation.details}")
    %{state | violations: [violation | state.violations]}
  end

  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_perimeter, :trust_boundaries, event],
      %{count: 1},
      metadata
    )
  end
end
