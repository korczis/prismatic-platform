defmodule PrismaticNabla.Core.RecursionManager do
  @moduledoc """
  Manages recursive introspection processes and prevents infinite loops.

  The RecursionManager tracks recursion depth, detects cycles, and implements
  safeguards against runaway recursive processes in the NABLA-Infinity framework.

  ## Safety Features

  - **Depth Limiting**: Maximum recursion depth enforcement
  - **Cycle Detection**: Identifies and breaks recursive loops
  - **State Tracking**: Maintains recursion stack for analysis
  - **Termination Conditions**: Configurable termination criteria
  """

  alias PrismaticNabla.Types.EpistemicState

  @type recursion_context :: %{
          level: non_neg_integer() | :infinity,
          state_hash: String.t(),
          timestamp: DateTime.t()
        }

  @type termination_reason ::
          :max_depth
          | :cycle_detected
          | :convergence
          | :timeout
          | :stability_achieved

  defstruct [
    :max_depth,
    :current_depth,
    :recursion_stack,
    :visited_states,
    :start_time,
    :timeout_ms,
    :config
  ]

  @type t :: %__MODULE__{
          max_depth: non_neg_integer(),
          current_depth: non_neg_integer(),
          recursion_stack: [recursion_context()],
          visited_states: MapSet.t(),
          start_time: integer() | nil,
          timeout_ms: non_neg_integer(),
          config: map()
        }

  @default_max_depth 50
  @default_timeout_ms 300_000

  @doc """
  Creates a new RecursionManager.
  """
  @spec new(non_neg_integer(), keyword()) :: t()
  def new(max_depth \\ @default_max_depth, opts \\ []) do
    %__MODULE__{
      max_depth: max_depth,
      current_depth: 0,
      recursion_stack: [],
      visited_states: MapSet.new(),
      start_time: nil,
      timeout_ms: Keyword.get(opts, :timeout_ms, @default_timeout_ms),
      config: %{
        cycle_detection_enabled: Keyword.get(opts, :cycle_detection, true),
        state_hash_algorithm: Keyword.get(opts, :hash_algorithm, :md5)
      }
    }
  end

  @doc """
  Attempts to enter a new recursion level.

  Returns:
  - `{:ok, updated_manager}` if recursion can proceed
  - `{:terminate, reason}` if recursion should terminate
  - `{:error, reason}` if an error occurred
  """
  @spec enter_recursion(t(), non_neg_integer() | :infinity, term()) ::
          {:ok, t()} | {:terminate, termination_reason()} | {:error, term()}
  def enter_recursion(manager, level, context) do
    manager = maybe_init_start_time(manager)

    cond do
      manager.current_depth >= manager.max_depth ->
        {:terminate, :max_depth}

      timeout_exceeded?(manager) ->
        {:terminate, :timeout}

      cycle_detected?(manager, level, context) ->
        {:terminate, :cycle_detected}

      true ->
        state_hash = compute_state_hash(level, context, manager.config)

        recursion_context = %{
          level: level,
          state_hash: state_hash,
          timestamp: DateTime.utc_now()
        }

        updated_manager = %{
          manager
          | current_depth: manager.current_depth + 1,
            recursion_stack: [recursion_context | manager.recursion_stack],
            visited_states: MapSet.put(manager.visited_states, state_hash)
        }

        {:ok, updated_manager}
    end
  end

  @doc """
  Exits the current recursion level.
  """
  @spec exit_recursion(t()) :: {:ok, t()} | {:error, :empty_stack}
  def exit_recursion(manager) do
    case manager.recursion_stack do
      [] ->
        {:error, :empty_stack}

      [_head | tail] ->
        updated_manager = %{
          manager
          | current_depth: max(0, manager.current_depth - 1),
            recursion_stack: tail
        }

        {:ok, updated_manager}
    end
  end

  @doc """
  Checks if recursion should continue based on stability.
  """
  @spec should_continue?(t(), EpistemicState.t()) :: boolean()
  def should_continue?(manager, epistemic_state) do
    not (
      manager.current_depth >= manager.max_depth or
        timeout_exceeded?(manager) or
        epistemic_state.stability_score >= 0.95
    )
  end

  @doc """
  Returns the current recursion depth.
  """
  @spec current_depth(t()) :: non_neg_integer()
  def current_depth(manager), do: manager.current_depth

  @doc """
  Returns the recursion stack for analysis.
  """
  @spec get_stack(t()) :: [recursion_context()]
  def get_stack(manager), do: manager.recursion_stack

  @doc """
  Checks if a state has been visited before.
  """
  @spec visited?(t(), String.t()) :: boolean()
  def visited?(manager, state_hash) do
    MapSet.member?(manager.visited_states, state_hash)
  end

  @doc """
  Computes a hash for the current state.
  """
  @spec compute_state_hash(non_neg_integer() | :infinity, term(), map()) :: String.t()
  def compute_state_hash(level, context, config) do
    algorithm = Map.get(config, :state_hash_algorithm, :md5)

    data =
      :erlang.term_to_binary({level, normalize_context_for_hash(context)})

    :crypto.hash(algorithm, data)
    |> Base.encode16(case: :lower)
  end

  @doc """
  Resets the manager for a new recursion session.
  """
  @spec reset(t()) :: t()
  def reset(manager) do
    %{
      manager
      | current_depth: 0,
        recursion_stack: [],
        visited_states: MapSet.new(),
        start_time: nil
    }
  end

  @doc """
  Returns statistics about the current recursion session.
  """
  @spec stats(t()) :: map()
  def stats(manager) do
    elapsed_ms =
      if manager.start_time do
        System.monotonic_time(:millisecond) - manager.start_time
      else
        0
      end

    %{
      current_depth: manager.current_depth,
      max_depth: manager.max_depth,
      stack_size: length(manager.recursion_stack),
      visited_states_count: MapSet.size(manager.visited_states),
      elapsed_ms: elapsed_ms,
      timeout_ms: manager.timeout_ms,
      time_remaining_ms: max(0, manager.timeout_ms - elapsed_ms)
    }
  end

  # Private functions

  defp maybe_init_start_time(%{start_time: nil} = manager) do
    %{manager | start_time: System.monotonic_time(:millisecond)}
  end

  defp maybe_init_start_time(manager), do: manager

  defp timeout_exceeded?(manager) do
    case manager.start_time do
      nil ->
        false

      start_time ->
        elapsed = System.monotonic_time(:millisecond) - start_time
        elapsed >= manager.timeout_ms
    end
  end

  defp cycle_detected?(manager, level, context) do
    if manager.config.cycle_detection_enabled do
      state_hash = compute_state_hash(level, context, manager.config)
      MapSet.member?(manager.visited_states, state_hash)
    else
      false
    end
  end

  defp normalize_context_for_hash(context) when is_map(context) do
    # Remove timestamps and non-deterministic fields for consistent hashing
    context
    |> Map.drop([:timestamp, :updated_at, :created_at, :id])
    |> Map.to_list()
    |> Enum.sort()
  end

  defp normalize_context_for_hash(context), do: context
end
