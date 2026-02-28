defprotocol PrismaticAiAlignmentCore.Protocols.SyncProtocol do
  @moduledoc """
  CRDT-based synchronization protocol for mycelial knowledge propagation.

  Provides a convergent synchronization mechanism for distributing alignment
  knowledge across nodes using Conflict-free Replicated Data Types (CRDTs).
  Ensures eventual consistency of alignment state without coordination.

  Each sync state carries a vector clock for causal ordering of updates,
  enabling correct merge semantics even under concurrent modifications.

  ## Examples

      defimpl PrismaticAiAlignmentCore.Protocols.SyncProtocol, for: MyAdapter do
        def init_sync(adapter, domain) do
          {:ok, %{domain: domain, clock: %{}, data: %{}}}
        end

        def merge(adapter, state_a, state_b) do
          merged_clock = VectorClock.merge(state_a.clock, state_b.clock)
          {:ok, %{state_a | clock: merged_clock}}
        end

        def vector_clock(adapter) do
          adapter.sync_state.clock
        end
      end

  """

  @doc """
  Creates an initial sync state with a vector clock for the given domain.

  Returns `{:ok, sync_state}` where `sync_state` contains at minimum
  `:domain`, `:clock`, and `:data` keys. Returns `{:error, reason}` on failure.

  ## Parameters

  - `adapter` - The adapter struct implementing this protocol
  - `domain` - The knowledge domain to initialize synchronization for

  """
  @spec init_sync(t(), atom()) :: {:ok, map()} | {:error, term()}
  def init_sync(adapter, domain)

  @doc """
  Merges two sync states using CRDT semantics.

  Performs a deterministic merge of two concurrent sync states, resolving
  conflicts using the CRDT merge function. The result is guaranteed to
  converge regardless of merge order.

  Returns `{:ok, merged_state}` with the merged state and updated vector clock.
  Returns `{:error, reason}` if states are incompatible or merge fails.

  ## Parameters

  - `adapter` - The adapter struct implementing this protocol
  - `state_a` - First sync state to merge
  - `state_b` - Second sync state to merge

  """
  @spec merge(t(), map(), map()) :: {:ok, map()} | {:error, term()}
  def merge(adapter, state_a, state_b)

  @doc """
  Returns the current vector clock for the adapter's sync state.

  The vector clock is a map of `{node_id => logical_timestamp}` pairs
  representing causal history.

  ## Parameters

  - `adapter` - The adapter struct implementing this protocol

  """
  @spec vector_clock(t()) :: map()
  def vector_clock(adapter)
end
