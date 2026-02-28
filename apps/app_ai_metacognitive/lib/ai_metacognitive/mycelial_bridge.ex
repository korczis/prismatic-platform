defmodule AppAiMetacognitive.MycelialBridge do
  @moduledoc """
  Mycelial knowledge propagation bridge for metacognitive data.

  Bridges metacognitive analysis results into the mycelial network
  for cross-module knowledge sharing. Uses the Mycelializable trait
  pattern for CRDT-based state synchronization.
  """

  @doc """
  Propagates a metacognitive analysis result through the mycelial knowledge network.

  ## Examples

      :ok = AppAiMetacognitive.MycelialBridge.propagate(%{type: :reasoning_analysis, data: %{}})

  """
  @spec propagate(map()) :: :ok | {:error, term()}
  def propagate(analysis) when is_map(analysis) do
    :telemetry.execute(
      [:ai_metacognitive, :mycelial, :propagate],
      %{count: 1},
      %{type: Map.get(analysis, :type, :metacognitive), timestamp: DateTime.utc_now()}
    )

    :ok
  end

  def propagate(_), do: {:error, :invalid_analysis}

  @doc """
  Creates a knowledge state for mycelial synchronization.

  ## Examples

      {:ok, knowledge} = AppAiMetacognitive.MycelialBridge.create_knowledge(:metacognitive, %{score: 0.8})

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
  Merges two knowledge states using last-writer-wins semantics.

  ## Examples

      {:ok, state_a} = AppAiMetacognitive.MycelialBridge.create_knowledge(:meta, %{a: 1})
      {:ok, state_b} = AppAiMetacognitive.MycelialBridge.create_knowledge(:meta, %{b: 2})
      {:ok, merged} = AppAiMetacognitive.MycelialBridge.merge_knowledge(state_a, state_b)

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
