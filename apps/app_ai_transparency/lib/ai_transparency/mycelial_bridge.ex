defmodule AppAiTransparency.MycelialBridge do
  @moduledoc """
  Mycelial knowledge propagation bridge for transparency data.

  Bridges transparency events into the mycelial network for
  cross-module knowledge sharing. Uses the Mycelializable trait
  pattern for CRDT-based state synchronization with vector clocks.
  """

  @doc """
  Propagates a transparency event through the mycelial knowledge network.

  Emits telemetry events for monitoring and returns `:ok` on success.
  Rejects non-map inputs with `{:error, :invalid_event}`.
  """
  @spec propagate(map()) :: :ok | {:error, term()}
  def propagate(event) when is_map(event) do
    :telemetry.execute(
      [:ai_transparency, :mycelial, :propagate],
      %{count: 1},
      %{entity_id: Map.get(event, :entity_id), timestamp: DateTime.utc_now()}
    )

    :ok
  end

  def propagate(_), do: {:error, :invalid_event}

  @doc """
  Creates a knowledge state for mycelial synchronization.

  Builds a CRDT-compatible knowledge state with vector clock metadata.
  The domain must be an atom and data must be a map.
  """
  @spec create_knowledge(atom(), map()) :: {:ok, map()} | {:error, term()}
  def create_knowledge(domain, data) when is_atom(domain) and is_map(data) do
    knowledge_state = %{
      domain: domain,
      data: data,
      vector_clock: %{node: node(), counter: System.monotonic_time()},
      crdt_type: :lww_register,
      created_at: DateTime.utc_now()
    }

    {:ok, knowledge_state}
  end

  def create_knowledge(_, _), do: {:error, :invalid_args}

  @doc """
  Merges two knowledge states using Last-Writer-Wins strategy.

  Compares vector clocks and selects the state with the higher counter.
  Updates the vector clock to reflect the merge operation.
  """
  @spec merge_knowledge(map(), map()) :: {:ok, map()} | {:error, term()}
  def merge_knowledge(state_a, state_b) when is_map(state_a) and is_map(state_b) do
    clock_a = Map.get(state_a, :vector_clock, %{counter: 0})
    clock_b = Map.get(state_b, :vector_clock, %{counter: 0})

    winner = if clock_a.counter >= clock_b.counter, do: state_a, else: state_b
    {:ok, %{winner | vector_clock: %{node: node(), counter: System.monotonic_time()}}}
  end

  def merge_knowledge(_, _), do: {:error, :invalid_states}
end
