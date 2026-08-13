defmodule Prismatic.Simulation.CounterScenario do
  @moduledoc """
  Minimal internal scenario used to exercise the kernel. It has **no** domain
  concepts — just a counter and a record of random draws — and demonstrates
  deterministic command handling, multi-event emission, RNG progression, replay,
  snapshots, branching and lifecycle transitions.

  Commands: `:increment`, `:decrement`, `:draw_random_integer`, `:advance_time`.
  Events: `:counter_incremented`, `:counter_decremented`, `:random_integer_drawn`,
  `:logical_time_advanced`.
  """

  @behaviour Prismatic.Simulation.Scenario

  alias Prismatic.Simulation.RNG
  alias Prismatic.Simulation.State

  @known_types [:increment, :decrement, :draw_random_integer, :advance_time]

  @impl true
  def initial_state(config, %RNG.State{} = rng) do
    start = Map.get(config, :start, 0)
    {:ok, State.new("counter-pending", rng, %{counter: start, draws: []})}
  end

  @impl true
  def validate_command(_state, %{type: type}) when type in @known_types, do: :ok

  def validate_command(_state, %{type: type}),
    do: {:error, {:unknown_command_type, type}}

  @impl true
  def decide(_state, %{type: :increment} = command, rng) do
    by = Map.get(command.payload, :by, 1)
    {:ok, [%{type: :counter_incremented, payload: %{by: by}}], rng}
  end

  def decide(_state, %{type: :decrement} = command, rng) do
    by = Map.get(command.payload, :by, 1)
    {:ok, [%{type: :counter_decremented, payload: %{by: by}}], rng}
  end

  def decide(_state, %{type: :draw_random_integer} = command, rng) do
    min = Map.get(command.payload, :min, 1)
    max = Map.get(command.payload, :max, 6)

    case RNG.integer(rng, min, max) do
      {:ok, {value, rng2}} ->
        {:ok, [%{type: :random_integer_drawn, payload: %{value: value}}], rng2}

      {:error, reason} ->
        {:error, reason}
    end
  end

  def decide(state, %{type: :advance_time} = command, rng) do
    by = Map.get(command.payload, :by, 1)
    new_time = state.logical_time + by

    {:ok, [%{type: :logical_time_advanced, logical_time: new_time, payload: %{to: new_time}}],
     rng}
  end

  @impl true
  def apply_event(state, %{type: :counter_incremented, payload: %{by: by}}) do
    {:ok, %{state | data: Map.update!(state.data, :counter, &(&1 + by))}}
  end

  def apply_event(state, %{type: :counter_decremented, payload: %{by: by}}) do
    {:ok, %{state | data: Map.update!(state.data, :counter, &(&1 - by))}}
  end

  def apply_event(state, %{type: :random_integer_drawn, payload: %{value: value}}) do
    {:ok, %{state | data: Map.update!(state.data, :draws, &(&1 ++ [value]))}}
  end

  def apply_event(state, %{type: :logical_time_advanced}) do
    {:ok, state}
  end

  @impl true
  def validate_state(%State{data: %{counter: counter}}) when is_integer(counter), do: :ok
  def validate_state(_state), do: {:error, :invalid_counter}
end
