defmodule Prismatic.Quantum.SuperpositionTesting do
  @moduledoc """
  GENERATION 19 SUPERPOSITION TESTING FRAMEWORK

  Validates multiple state configurations simultaneously before collapsing
  to the optimal state. Integrates with ExUnit for comprehensive evolution testing.

  ## Architecture

  ```
  +------------------------------------------------------------------+
  |                 SUPERPOSITION TESTING FRAMEWORK                   |
  +------------------------------------------------------------------+
  |                                                                   |
  |  +-------------------+    +-------------------+                   |
  |  | State             |    | Parallel          |                   |
  |  | Superposition     |    | Validation        |                   |
  |  +--------+----------+    +--------+----------+                   |
  |           |                        |                              |
  |           v                        v                              |
  |  +-------------------------------------------+                    |
  |  |          Quantum State Space              |                    |
  |  |   (Multiple concurrent configurations)    |                    |
  |  +---------------------+---------------------+                    |
  |                        |                                          |
  |            +-----------+-----------+                              |
  |            v                       v                              |
  |  +-------------------+    +-------------------+                   |
  |  | Optimal State     |    | ExUnit            |                   |
  |  | Collapse          |    | Integration       |                   |
  |  +-------------------+    +-------------------+                   |
  +------------------------------------------------------------------+
  ```

  ## Features

  - **Parallel Validation**: Test multiple states simultaneously
  - **Optimal Collapse**: Select best state based on fitness function
  - **ExUnit Integration**: Seamless test framework integration
  - **Property Testing**: StreamData-compatible generators
  - **Zero-Downtime Validation**: Validate evolution before deployment

  ## Usage

  ```elixir
  # Create superposition of possible states
  {:ok, superposition_id} = SuperpositionTesting.create_superposition([
    %{config: :a, value: 1},
    %{config: :b, value: 2},
    %{config: :c, value: 3}
  ])

  # Validate all states simultaneously
  {:ok, results} = SuperpositionTesting.validate_all(superposition_id, &my_validator/1)

  # Collapse to optimal state
  {:ok, optimal_state} = SuperpositionTesting.collapse_to_optimal(superposition_id, &fitness_fn/1)
  ```

  ## ExUnit Integration

  ```elixir
  use SuperpositionTesting.Case

  test "evolution maintains quality" do
    superposition = superpose([old_state, new_state])

    assert_all_valid(superposition, fn state ->
      state.quality >= 95
    end)

    optimal = collapse_optimal(superposition, &quality_score/1)
    assert optimal.quality == 100
  end
  ```
  """

  use GenServer
  require Logger

  # Configuration
  @ets_table :superposition_states
  @max_superpositions 50
  @default_timeout_ms 30_000

  # Types
  @type superposition_id :: String.t()
  @type state_variant :: term()
  @type validation_fn :: (state_variant() -> boolean() | {:ok, term()} | {:error, term()})
  @type fitness_fn :: (state_variant() -> float())
  @type collapse_result :: {:ok, state_variant()} | {:error, term()}

  @type validation_result :: %{
          state_index: non_neg_integer(),
          state: state_variant(),
          valid: boolean(),
          result: term(),
          duration_ms: non_neg_integer()
        }

  @type superposition :: %{
          id: superposition_id(),
          states: [state_variant()],
          created_at: DateTime.t(),
          metadata: map(),
          validation_results: [validation_result()] | nil,
          collapsed: boolean(),
          optimal_state: state_variant() | nil
        }

  defstruct [
    :testing_id,
    :started_at,
    :superposition_count,
    :validations_run,
    :collapses_performed,
    :optimal_selections,
    :config
  ]

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the Superposition Testing framework.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Create a superposition of multiple state variants.

  ## Parameters

  - `states` - List of state variants to test
  - `metadata` - Optional metadata for the superposition

  ## Returns

  - `{:ok, superposition_id}` - Created superposition
  - `{:error, reason}` - Failed to create
  """
  @spec create_superposition([state_variant()], map()) ::
          {:ok, superposition_id()} | {:error, term()}
  def create_superposition(states, metadata \\ %{}) when is_list(states) do
    GenServer.call(__MODULE__, {:create_superposition, states, metadata}, 10_000)
  end

  @doc """
  Validate all states in a superposition simultaneously.

  ## Parameters

  - `superposition_id` - The superposition to validate
  - `validator` - Function to validate each state

  ## Returns

  - `{:ok, [validation_result]}` - Validation results for all states
  - `{:error, reason}` - Validation failed
  """
  @spec validate_all(superposition_id(), validation_fn()) ::
          {:ok, [validation_result()]} | {:error, term()}
  def validate_all(superposition_id, validator) when is_function(validator, 1) do
    GenServer.call(__MODULE__, {:validate_all, superposition_id, validator}, @default_timeout_ms)
  end

  @doc """
  Validate that all states meet a condition.

  ## Parameters

  - `superposition_id` - The superposition to validate
  - `condition` - Function that returns true if state is valid

  ## Returns

  - `{:ok, :all_valid}` - All states are valid
  - `{:ok, :some_invalid, invalid_indices}` - Some states are invalid
  - `{:error, reason}` - Validation failed
  """
  @spec assert_all_valid(superposition_id(), validation_fn()) ::
          {:ok, atom()} | {:ok, atom(), [non_neg_integer()]} | {:error, term()}
  def assert_all_valid(superposition_id, condition) when is_function(condition, 1) do
    GenServer.call(
      __MODULE__,
      {:assert_all_valid, superposition_id, condition},
      @default_timeout_ms
    )
  end

  @doc """
  Collapse superposition to the optimal state based on fitness function.

  ## Parameters

  - `superposition_id` - The superposition to collapse
  - `fitness_fn` - Function that returns fitness score (higher is better)

  ## Returns

  - `{:ok, optimal_state}` - The optimal state
  - `{:error, reason}` - Collapse failed
  """
  @spec collapse_to_optimal(superposition_id(), fitness_fn()) :: collapse_result()
  def collapse_to_optimal(superposition_id, fitness_fn) when is_function(fitness_fn, 1) do
    GenServer.call(
      __MODULE__,
      {:collapse_to_optimal, superposition_id, fitness_fn},
      @default_timeout_ms
    )
  end

  @doc """
  Collapse superposition to the first valid state.

  ## Parameters

  - `superposition_id` - The superposition to collapse
  - `validator` - Function to validate each state

  ## Returns

  - `{:ok, first_valid_state}` - The first valid state
  - `{:error, :no_valid_states}` - No valid states found
  """
  @spec collapse_to_first_valid(superposition_id(), validation_fn()) :: collapse_result()
  def collapse_to_first_valid(superposition_id, validator) when is_function(validator, 1) do
    GenServer.call(
      __MODULE__,
      {:collapse_to_first_valid, superposition_id, validator},
      @default_timeout_ms
    )
  end

  @doc """
  Get information about a superposition.
  """
  @spec get_superposition(superposition_id()) :: {:ok, superposition()} | {:error, :not_found}
  def get_superposition(superposition_id) do
    GenServer.call(__MODULE__, {:get_superposition, superposition_id}, 5_000)
  end

  @doc """
  Delete a superposition.
  """
  @spec delete_superposition(superposition_id()) :: :ok | {:error, term()}
  def delete_superposition(superposition_id) do
    GenServer.call(__MODULE__, {:delete_superposition, superposition_id}, 5_000)
  end

  @doc """
  Get testing framework statistics.
  """
  @spec get_stats() :: {:ok, map()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  @doc """
  Run property-based superposition test.

  Generates multiple state variants and validates them all.
  """
  @spec property_test([state_variant()], validation_fn(), fitness_fn()) ::
          {:ok, map()} | {:error, term()}
  def property_test(states, validator, fitness_fn) do
    with {:ok, superposition_id} <- create_superposition(states),
         {:ok, validation_results} <- validate_all(superposition_id, validator),
         {:ok, optimal} <- collapse_to_optimal(superposition_id, fitness_fn) do
      {:ok,
       %{
         superposition_id: superposition_id,
         validation_results: validation_results,
         optimal_state: optimal,
         all_valid: Enum.all?(validation_results, & &1.valid)
       }}
    end
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(opts) do
    testing_id = "superposition-test-#{:rand.uniform(100_000)}"

    # Initialize ETS table
    :ets.new(@ets_table, [
      :set,
      :named_table,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    state = %__MODULE__{
      testing_id: testing_id,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      superposition_count: 0,
      validations_run: 0,
      collapses_performed: 0,
      optimal_selections: 0,
      config: %{
        max_superpositions: Keyword.get(opts, :max_superpositions, @max_superpositions),
        default_timeout_ms: Keyword.get(opts, :timeout_ms, @default_timeout_ms)
      }
    }

    Logger.info("[SuperpositionTesting] Initialized: #{testing_id}")

    {:ok, state}
  end

  @impl true
  def handle_call({:create_superposition, states, metadata}, _from, state) do
    if Enum.empty?(states) do
      {:reply, {:error, :empty_states}, state}
    else
      superposition_id = generate_superposition_id()
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      superposition = %{
        id: superposition_id,
        states: states,
        created_at: now,
        metadata: metadata,
        validation_results: nil,
        collapsed: false,
        optimal_state: nil
      }

      :ets.insert(@ets_table, {superposition_id, superposition})

      # Emit telemetry
      emit_superposition_telemetry(:created, superposition_id, length(states))

      Logger.debug(
        "[SuperpositionTesting] Created superposition #{superposition_id} with #{length(states)} states"
      )

      new_state =
        maybe_cleanup_old_superpositions(%{
          state
          | superposition_count: state.superposition_count + 1
        })

      {:reply, {:ok, superposition_id}, new_state}
    end
  end

  @impl true
  def handle_call({:validate_all, superposition_id, validator}, _from, state) do
    case :ets.lookup(@ets_table, superposition_id) do
      [{^superposition_id, superposition}] ->
        # Validate all states in parallel
        results =
          superposition.states
          |> Enum.with_index()
          |> Task.async_stream(
            fn {variant, index} ->
              validate_single_state(variant, index, validator)
            end,
            max_concurrency: System.schedulers_online() * 2,
            timeout: 30_000
          )
          |> Enum.map(fn
            {:ok, result} ->
              result

            {:exit, reason} ->
              %{
                state_index: -1,
                state: nil,
                valid: false,
                result: {:error, reason},
                duration_ms: 0
              }
          end)
          |> Enum.sort_by(& &1.state_index)

        # Update superposition with results
        updated = %{superposition | validation_results: results}
        :ets.insert(@ets_table, {superposition_id, updated})

        # Emit telemetry
        valid_count = Enum.count(results, & &1.valid)
        emit_validation_telemetry(superposition_id, length(results), valid_count)

        {:reply, {:ok, results},
         %{state | validations_run: state.validations_run + length(results)}}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:assert_all_valid, superposition_id, condition}, _from, state) do
    case :ets.lookup(@ets_table, superposition_id) do
      [{^superposition_id, superposition}] ->
        # Check all states
        invalid_indices =
          superposition.states
          |> Enum.with_index()
          |> Enum.filter(fn {variant, _index} ->
            not evaluate_condition(condition, variant)
          end)
          |> Enum.map(fn {_variant, index} -> index end)

        result =
          if invalid_indices == [] do
            {:ok, :all_valid}
          else
            {:ok, :some_invalid, invalid_indices}
          end

        {:reply, result,
         %{state | validations_run: state.validations_run + length(superposition.states)}}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:collapse_to_optimal, superposition_id, fitness_fn}, _from, state) do
    case :ets.lookup(@ets_table, superposition_id) do
      [{^superposition_id, superposition}] ->
        if superposition.collapsed do
          {:reply, {:ok, superposition.optimal_state}, state}
        else
          # Calculate fitness for all states
          fitness_results =
            superposition.states
            |> Enum.map(fn variant ->
              {variant, safe_fitness(fitness_fn, variant)}
            end)

          # Find optimal (highest fitness)
          {optimal_state, optimal_fitness} =
            Enum.max_by(fitness_results, fn {_, fitness} -> fitness end)

          # Update superposition
          updated = %{superposition | collapsed: true, optimal_state: optimal_state}
          :ets.insert(@ets_table, {superposition_id, updated})

          # Emit telemetry
          emit_collapse_telemetry(superposition_id, optimal_fitness)

          Logger.debug(
            "[SuperpositionTesting] Collapsed #{superposition_id} to optimal state with fitness #{optimal_fitness}"
          )

          {:reply, {:ok, optimal_state},
           %{
             state
             | collapses_performed: state.collapses_performed + 1,
               optimal_selections: state.optimal_selections + 1
           }}
        end

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:collapse_to_first_valid, superposition_id, validator}, _from, state) do
    case :ets.lookup(@ets_table, superposition_id) do
      [{^superposition_id, superposition}] ->
        # Find first valid state
        result =
          Enum.find(superposition.states, fn variant ->
            evaluate_condition(validator, variant)
          end)

        case result do
          nil ->
            {:reply, {:error, :no_valid_states}, state}

          valid_state ->
            # Update superposition
            updated = %{superposition | collapsed: true, optimal_state: valid_state}
            :ets.insert(@ets_table, {superposition_id, updated})

            {:reply, {:ok, valid_state},
             %{state | collapses_performed: state.collapses_performed + 1}}
        end

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:get_superposition, superposition_id}, _from, state) do
    result =
      case :ets.lookup(@ets_table, superposition_id) do
        [{^superposition_id, superposition}] -> {:ok, superposition}
        [] -> {:error, :not_found}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call({:delete_superposition, superposition_id}, _from, state) do
    result =
      case :ets.lookup(@ets_table, superposition_id) do
        [{^superposition_id, _}] ->
          :ets.delete(@ets_table, superposition_id)
          :ok

        [] ->
          {:error, :not_found}
      end

    new_count =
      if result == :ok, do: max(0, state.superposition_count - 1), else: state.superposition_count

    {:reply, result, %{state | superposition_count: new_count}}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      testing_id: state.testing_id,
      started_at: state.started_at,
      uptime_seconds:
        DateTime.diff(
          DateTime.utc_now() |> DateTime.truncate(:second),
          state.started_at,
          :second
        ),
      active_superpositions: state.superposition_count,
      total_validations: state.validations_run,
      total_collapses: state.collapses_performed,
      optimal_selections: state.optimal_selections,
      config: state.config
    }

    {:reply, {:ok, stats}, state}
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  @spec validate_single_state(state_variant(), non_neg_integer(), validation_fn()) ::
          validation_result()
  defp validate_single_state(variant, index, validator) do
    start_time = System.monotonic_time(:millisecond)

    {valid, result} =
      try do
        case validator.(variant) do
          true -> {true, :valid}
          false -> {false, :invalid}
          {:ok, res} -> {true, res}
          {:error, reason} -> {false, {:error, reason}}
          other -> {!!other, other}
        end
      rescue
        e -> {false, {:error, Exception.message(e)}}
      end

    end_time = System.monotonic_time(:millisecond)

    %{
      state_index: index,
      state: variant,
      valid: valid,
      result: result,
      duration_ms: end_time - start_time
    }
  end

  @spec evaluate_condition(validation_fn(), state_variant()) :: boolean()
  defp evaluate_condition(condition, variant) do
    try do
      case condition.(variant) do
        true -> true
        {:ok, _} -> true
        _ -> false
      end
    rescue
      _ -> false
    end
  end

  @spec safe_fitness(fitness_fn(), state_variant()) :: float()
  defp safe_fitness(fitness_fn, variant) do
    try do
      result = fitness_fn.(variant)
      if is_number(result), do: result * 1.0, else: 0.0
    rescue
      _ -> 0.0
    end
  end

  @spec maybe_cleanup_old_superpositions(map()) :: map()
  defp maybe_cleanup_old_superpositions(state) do
    if state.superposition_count > state.config.max_superpositions do
      # Remove oldest superpositions
      superpositions =
        :ets.tab2list(@ets_table)
        |> Enum.sort_by(fn {_id, sp} -> DateTime.to_unix(sp.created_at, :millisecond) end)

      to_remove = length(superpositions) - state.config.max_superpositions

      superpositions
      |> Enum.take(to_remove)
      |> Enum.each(fn {id, _} -> :ets.delete(@ets_table, id) end)

      %{state | superposition_count: state.config.max_superpositions}
    else
      state
    end
  end

  @spec generate_superposition_id() :: superposition_id()
  defp generate_superposition_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "superpos-#{timestamp}-#{random}"
  end

  @spec emit_superposition_telemetry(atom(), superposition_id(), non_neg_integer()) :: :ok
  defp emit_superposition_telemetry(action, superposition_id, state_count) do
    :telemetry.execute(
      [:prismatic, :quantum, :superposition, :testing],
      %{state_count: state_count},
      %{action: action, superposition_id: superposition_id}
    )

    :ok
  end

  @spec emit_validation_telemetry(superposition_id(), non_neg_integer(), non_neg_integer()) :: :ok
  defp emit_validation_telemetry(superposition_id, total, valid) do
    :telemetry.execute(
      [:prismatic, :quantum, :superposition, :validation],
      %{total_states: total, valid_states: valid, invalid_states: total - valid},
      %{superposition_id: superposition_id}
    )

    :ok
  end

  @spec emit_collapse_telemetry(superposition_id(), float()) :: :ok
  defp emit_collapse_telemetry(superposition_id, fitness) do
    :telemetry.execute(
      [:prismatic, :quantum, :superposition, :collapse],
      %{optimal_fitness: fitness},
      %{superposition_id: superposition_id}
    )

    :ok
  end
end
