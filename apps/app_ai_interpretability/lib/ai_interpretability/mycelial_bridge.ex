defmodule AppAiInterpretability.MycelialBridge do
  @moduledoc """
  Mycelial knowledge propagation bridge for interpretability data.

  Bridges explanation results into the mycelial network for
  cross-module knowledge sharing. Uses the Mycelializable trait
  pattern for CRDT-based state synchronization.
  """

  @doc """
  Propagates an explanation result through the mycelial network.

  Emits a telemetry event for the propagation and returns `:ok`
  for valid map inputs.
  """
  @spec propagate(map()) :: :ok | {:error, term()}
  def propagate(explanation) when is_map(explanation) do
    :telemetry.execute(
      [:ai_interpretability, :mycelial, :propagate],
      %{count: 1},
      %{method: Map.get(explanation, :method), timestamp: DateTime.utc_now()}
    )

    :ok
  end

  def propagate(_), do: {:error, :invalid_explanation}

  @doc """
  Creates a knowledge state for mycelial synchronization.

  Wraps domain data in a CRDT-compatible knowledge state with
  vector clock and timestamp metadata.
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
  Merges two knowledge states using Last-Writer-Wins semantics.

  Compares vector clocks and returns the state with the higher
  counter value, updating the vector clock on the merged result.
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
