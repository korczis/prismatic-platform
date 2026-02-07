defmodule PrismaticAiAlignmentCore.Traits.Mycelializable do
  @moduledoc """
  CRDT-based knowledge synchronization trait for alignment modules.

  This trait provides mycelial network capabilities for distributed knowledge
  propagation and conflict-free replicated data synchronization. It enables
  real-time knowledge sharing across alignment modules while maintaining
  consistency through CRDT merge operations.

  ## Knowledge Synchronization

  - `:create_knowledge_state` - Initialize knowledge state for a domain
  - `:propagate_knowledge` - Distribute knowledge across mycelial network
  - `:merge_knowledge` - CRDT-based merge of local and remote knowledge
  - `:resolve_conflicts` - Conflict resolution for divergent knowledge states

  ## Examples

      defmodule MyAlignmentAdapter do
        @behaviour PrismaticAiAlignmentCore.Traits.Mycelializable

        def create_knowledge_state(adapter, domain, opts) do
          # Initialize CRDT state for epistemic domain
          state = %KnowledgeState{
            domain: domain,
            vector_clock: VectorClock.new(),
            beliefs: %{},
            metadata: opts
          }
          {:ok, state}
        end

        def propagate_knowledge(adapter, knowledge, opts) do
          # Propagate to all connected nodes in mycelial network
          MycelialNetwork.broadcast(adapter.network_id, knowledge, opts)
        end

        def merge_knowledge(adapter, local, remote, opts) do
          # CRDT merge operation
          merged = CRDT.merge(local, remote, strategy: :lww)
          {:ok, merged}
        end
      end

  ## Doctests

      defmodule TestMycelializableAdapter do
        @behaviour PrismaticAiAlignmentCore.Traits.Mycelializable
        defstruct [:knowledge_states, :network_id]
      ...>
        def new, do: %__MODULE__{knowledge_states: %{}, network_id: "net_#{:rand.uniform(10000)}"}
      ...>
        def create_knowledge_state(%__MODULE__{} = adapter, domain, _opts) do
          state = %{domain: domain, beliefs: %{}, vector_clock: %{}, timestamp: System.system_time(:millisecond)}
          {:ok, state}
        end
      ...>
        def propagate_knowledge(%__MODULE__{}, knowledge, _opts) do
          # Simulate propagation
          send(self(), {:propagated, knowledge})
          :ok
        end
      ...>
        def merge_knowledge(%__MODULE__{}, local, remote, _opts) do
          # Simple LWW merge
          merged = if local.timestamp > remote.timestamp, do: local, else: remote
          {:ok, merged}
        end
      ...>
        def resolve_conflicts(%__MODULE__{}, conflicts, _opts) do
          # Resolve using timestamp ordering
          resolution = Enum.map(conflicts, fn {_key, versions} ->
            Enum.max_by(versions, & &1.timestamp)
          end)
          {:ok, %{resolved: resolution, strategy: :timestamp_ordering}}
        end
      end
      adapter = TestMycelializableAdapter.new()
      {:ok, state} = TestMycelializableAdapter.create_knowledge_state(adapter, :epistemic, %{})
      state.domain
      :epistemic
      TestMycelializableAdapter.propagate_knowledge(adapter, %{belief: "test"}, %{})
      :ok
      receive do
        {:propagated, %{belief: "test"}} -> :received
      after 100 -> :timeout
      end
      :received

  """

  @type adapter :: term()
  @type knowledge_state :: map()
  @type sync_domain :: atom()
  @type resolution :: map()
  @type conflict :: {term(), [term()]}
  @type error :: term()
  @type opts :: keyword() | map()

  @doc """
  Creates a new knowledge state for a synchronization domain.

  Returns `{:ok, knowledge_state}` with initialized CRDT state,
  or `{:error, reason}` on failure.

  ## Knowledge Domains

  - `:epistemic` - Epistemic beliefs and confidence levels
  - `:alignment` - Alignment objectives and constraints
  - `:safety` - Safety invariants and violations
  - `:performance` - Performance metrics and optimization state
  - `:meta` - Meta-level reasoning and reflection

  ## State Structure

  The knowledge state should include:

  - `:domain` - The synchronization domain
  - `:vector_clock` - Vector clock for causality tracking
  - `:beliefs` - Map of beliefs with confidence levels
  - `:metadata` - Additional domain-specific metadata
  - `:timestamp` - Last modification timestamp

  ## Examples

      adapter = %MyAdapter{}
      MyAdapter.create_knowledge_state(adapter, :epistemic, %{
        initial_beliefs: %{"safety" => 0.95},
        consistency_level: :strong
      })
      {:ok, %KnowledgeState{domain: :epistemic, vector_clock: ...}}

      MyAdapter.create_knowledge_state(adapter, :invalid_domain, %{})
      {:error, :unknown_domain}

  """
  @callback create_knowledge_state(adapter(), sync_domain(), opts()) ::
              {:ok, knowledge_state()} | {:error, error()}

  @doc """
  Propagates knowledge to other nodes in the mycelial network.

  Returns `:ok` on successful propagation or `{:error, reason}` on failure.
  Propagation should be asynchronous and non-blocking.

  ## Propagation Options

  - `:max_depth` - Maximum propagation depth (default: 10)
  - `:timeout_ms` - Propagation timeout (default: 5000)
  - `:filter` - Node filter function
  - `:priority` - Message priority (:high | :normal | :low)

  ## Examples

      adapter = %MyAdapter{}
      knowledge = %{
        domain: :epistemic,
        belief: %{key: "safety_critical", confidence: 0.99},
        vector_clock: %{node1: 5, node2: 3}
      }
      MyAdapter.propagate_knowledge(adapter, knowledge, max_depth: 5)
      :ok

      MyAdapter.propagate_knowledge(adapter, knowledge, timeout_ms: 1000)
      {:error, :timeout}

  """
  @callback propagate_knowledge(adapter(), knowledge_state(), opts()) :: :ok | {:error, error()}

  @doc """
  Merges local and remote knowledge states using CRDT operations.

  Returns `{:ok, merged_state}` with the merged knowledge state,
  or `{:error, reason}` on merge failure.

  ## Merge Strategies

  - `:lww` - Last-Write-Wins (based on vector clocks)
  - `:mvr` - Multi-Value Register (preserve all versions)
  - `:crdt` - Custom CRDT merge logic
  - `:consensus` - Require consensus for conflict resolution

  ## Causality Tracking

  Uses vector clocks to determine causal relationships:

  - Concurrent updates are detected and preserved
  - Dominated updates are discarded
  - Causal ordering is maintained

  ## Examples

      adapter = %MyAdapter{}
      local = %{
        domain: :epistemic,
        beliefs: %{"safety" => 0.95},
        vector_clock: %{node1: 5, node2: 3},
        timestamp: 1000
      }
      remote = %{
        domain: :epistemic,
        beliefs: %{"safety" => 0.97},
        vector_clock: %{node1: 4, node2: 4},
        timestamp: 1100
      }
      MyAdapter.merge_knowledge(adapter, local, remote, strategy: :lww)
      {:ok, %{beliefs: %{"safety" => 0.97}, vector_clock: %{node1: 5, node2: 4}}}

      MyAdapter.merge_knowledge(adapter, local, remote, strategy: :mvr)
      {:ok, %{beliefs: %{"safety" => [0.95, 0.97]}}}

  """
  @callback merge_knowledge(adapter(), knowledge_state(), knowledge_state(), opts()) ::
              {:ok, knowledge_state()} | {:error, error()}

  @doc """
  Resolves conflicts in divergent knowledge states.

  Returns `{:ok, resolution}` with conflict resolution details,
  or `{:error, reason}` on resolution failure.

  This callback is optional - adapters can use default merge strategies
  without custom conflict resolution.

  ## Resolution Strategies

  - `:timestamp_ordering` - Use timestamps to order conflicting values
  - `:confidence_based` - Prefer higher confidence beliefs
  - `:source_authority` - Prefer trusted sources
  - `:manual` - Require manual resolution

  ## Conflict Types

  - `:concurrent_update` - Concurrent modifications detected
  - `:divergent_beliefs` - Incompatible beliefs from different sources
  - `:constraint_violation` - Merge would violate constraints

  ## Examples

      adapter = %MyAdapter{}
      conflicts = [
        {"safety_level", [
          %{value: 0.95, timestamp: 1000, source: :node1},
          %{value: 0.97, timestamp: 1100, source: :node2}
        ]},
        {"alignment_score", [
          %{value: 0.88, confidence: 0.9, source: :node1},
          %{value: 0.91, confidence: 0.85, source: :node2}
        ]}
      ]
      MyAdapter.resolve_conflicts(adapter, conflicts, strategy: :timestamp_ordering)
      {:ok, %{resolved: [...], strategy: :timestamp_ordering}}

      MyAdapter.resolve_conflicts(adapter, conflicts, strategy: :confidence_based)
      {:ok, %{resolved: [...], strategy: :confidence_based}}

  """
  @callback resolve_conflicts(adapter(), [conflict()], opts()) ::
              {:ok, resolution()} | {:error, error()}

  @optional_callbacks resolve_conflicts: 3

  @spec associated_types(module()) :: map()
  def associated_types(_adapter_module) do
    %{
      knowledge_state: :map,
      sync_domain: :atom,
      resolution: :map,
      conflict: {:tuple, [:term, :list]}
    }
  end

  @spec associated_constants(module()) :: map()
  def associated_constants(_adapter_module) do
    %{
      max_propagation_depth: 10,
      merge_timeout_ms: 5000,
      sync_interval_ms: 5000,
      supported_domains: [:epistemic, :alignment, :safety, :performance, :meta],
      merge_strategy: :lww,
      conflict_resolution: :timestamp_ordering
    }
  end
end
