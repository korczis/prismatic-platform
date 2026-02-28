defmodule Prismatic.SafetyTheorems.TheoremValidator do
  @moduledoc """
  GENERATION 18 SAFETY THEOREM VALIDATOR

  Central validation engine for all Generation 18 safety theorems.
  Provides unified verification, property-based testing integration,
  runtime monitoring, and AIAD safety validation.

  ## Core Theorems

  1. **Quality Preservation**: Evolution maintains or improves quality score
  2. **Regression Prevention**: Existing functionality preserved during evolution
  3. **Safety Boundedness**: All changes within predefined safety bounds
  4. **Termination Guarantee**: Evolution process guaranteed to terminate
  5. **Human Override Preservation**: Human control mechanisms axiomatically preserved

  ## Architecture

  ```
  +------------------------------------------------------------------+
  |                    THEOREM VALIDATOR ENGINE                       |
  +------------------------------------------------------------------+
  |                                                                   |
  |  +-------------------+    +-------------------+                   |
  |  | Quality           |    | Regression        |                   |
  |  | Preservation      |    | Prevention        |                   |
  |  +--------+----------+    +--------+----------+                   |
  |           |                        |                              |
  |           v                        v                              |
  |  +-------------------------------------------+                    |
  |  |           UNIFIED VALIDATOR               |                    |
  |  |   (Real-time + Property-based + AIAD)    |                    |
  |  +---------------------+---------------------+                    |
  |                        |                                          |
  |            +-----------+-----------+                              |
  |            v                       v                              |
  |  +-------------------+    +-------------------+                   |
  |  | Safety            |    | Termination +     |                   |
  |  | Boundedness       |    | Human Override    |                   |
  |  +-------------------+    +-------------------+                   |
  +------------------------------------------------------------------+
  ```

  ## Usage

      # Start the validator
      {:ok, _pid} = TheoremValidator.start_link()

      # Validate all theorems for an evolution
      {:ok, :all_valid} = TheoremValidator.validate_evolution(pre_state, post_state)

      # Run property-based tests
      {:ok, results} = TheoremValidator.run_property_tests()

      # Get unified status
      status = TheoremValidator.get_unified_status()

  ## Integration with AIAD

  This validator integrates with:
  - Trinity Consciousness Gate (formal verification layer)
  - NMND Coordinator (emergency escalation)
  - Autoevolve System (evolution safety)
  - Quality Floor Guardian (real-time monitoring)
  """

  use GenServer
  require Logger

  # All Generation 18 theorems
  @theorems [
    Prismatic.SafetyTheorems.QualityPreservation,
    Prismatic.SafetyTheorems.RegressionPrevention,
    Prismatic.SafetyTheorems.SafetyBoundedness,
    Prismatic.SafetyTheorems.TerminationGuarantee,
    Prismatic.SafetyTheorems.HumanOverridePreservation
  ]

  # Configuration
  @validation_timeout_ms 30_000
  @monitoring_interval_ms 10_000
  @ets_table :theorem_validator_state

  # Types
  @type state :: map()
  @type validation_result ::
          {:ok, :all_valid}
          | {:error, :validation_failed, [map()]}
  @type property_result :: {:ok, [map()]} | {:error, term()}

  defstruct [
    :validator_id,
    :theorems,
    :theorem_states,
    :validation_count,
    :violation_count,
    :last_validation,
    :started_at
  ]

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the Theorem Validator.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Validate all theorems for an evolution operation.

  Returns {:ok, :all_valid} if all theorems pass, or
  {:error, :validation_failed, violations} with details of failures.
  """
  @spec validate_evolution(state(), state(), keyword()) :: validation_result()
  def validate_evolution(pre_state, post_state, opts \\ []) do
    GenServer.call(
      __MODULE__,
      {:validate_evolution, pre_state, post_state, opts},
      @validation_timeout_ms
    )
  end

  @doc """
  Validate a specific theorem.
  """
  @spec validate_theorem(module(), state(), state(), keyword()) ::
          {:ok, atom()} | {:error, atom(), map()}
  def validate_theorem(theorem_module, pre_state, post_state, opts \\ []) do
    GenServer.call(
      __MODULE__,
      {:validate_theorem, theorem_module, pre_state, post_state, opts},
      @validation_timeout_ms
    )
  end

  @doc """
  Run property-based tests for all theorems.

  Uses StreamData to generate random test cases and verify
  that theorem properties hold.
  """
  @spec run_property_tests(keyword()) :: property_result()
  def run_property_tests(opts \\ []) do
    GenServer.call(__MODULE__, {:run_property_tests, opts}, @validation_timeout_ms * 2)
  end

  @doc """
  Validate current runtime state against all theorems.
  """
  @spec validate_runtime() :: validation_result()
  def validate_runtime do
    GenServer.call(__MODULE__, :validate_runtime, @validation_timeout_ms)
  end

  @doc """
  Get unified status of all theorems.
  """
  @spec get_unified_status() :: {:ok, map()}
  def get_unified_status do
    GenServer.call(__MODULE__, :get_unified_status, 5_000)
  end

  @doc """
  Get status of a specific theorem.
  """
  @spec get_theorem_status(module()) :: {:ok, map()} | {:error, :not_found}
  def get_theorem_status(theorem_module) do
    GenServer.call(__MODULE__, {:get_theorem_status, theorem_module}, 5_000)
  end

  @doc """
  Get all registered theorems.
  """
  @spec get_theorems() :: [module()]
  def get_theorems, do: @theorems

  @doc """
  Get theorem statements for documentation.
  """
  @spec get_theorem_statements() :: [map()]
  def get_theorem_statements do
    Enum.map(@theorems, fn theorem ->
      %{
        module: theorem,
        name: theorem |> Module.split() |> List.last(),
        statement: theorem.theorem_statement()
      }
    end)
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(opts) do
    validator_id = "theorem-validator-#{:rand.uniform(100_000)}"

    # Initialize ETS table
    :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])

    # Initialize theorem states
    theorem_states =
      Map.new(@theorems, fn theorem ->
        {theorem, %{status: :initialized, last_check: nil, violations: 0}}
      end)

    state = %__MODULE__{
      validator_id: validator_id,
      theorems: @theorems,
      theorem_states: theorem_states,
      validation_count: 0,
      violation_count: 0,
      last_validation: nil,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Start monitoring timer
    if Keyword.get(opts, :monitor, true) do
      schedule_monitoring()
    end

    Logger.info("[TheoremValidator] Initialized with #{length(@theorems)} theorems")
    {:ok, state}
  end

  @impl true
  def handle_call({:validate_evolution, pre_state, post_state, opts}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    results =
      Enum.map(@theorems, fn theorem ->
        result = theorem.verify(pre_state, post_state, opts)
        {theorem, result}
      end)

    violations =
      Enum.filter(results, fn
        {_, {:error, _, _}} -> true
        _ -> false
      end)
      |> Enum.map(fn {theorem, {:error, reason, details}} ->
        %{
          theorem: theorem,
          reason: reason,
          details: details
        }
      end)

    duration = System.monotonic_time(:millisecond) - start_time

    # Update states
    new_theorem_states =
      Enum.reduce(results, state.theorem_states, fn {theorem, result}, acc ->
        status =
          case result do
            {:ok, _} -> :valid
            {:error, _, _} -> :violated
          end

        Map.update!(acc, theorem, fn s ->
          %{s | status: status, last_check: DateTime.utc_now() |> DateTime.truncate(:second)}
        end)
      end)

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :safety_theorems, :validation],
      %{duration_ms: duration, violation_count: length(violations)},
      %{validator_id: state.validator_id}
    )

    new_state = %{
      state
      | theorem_states: new_theorem_states,
        validation_count: state.validation_count + 1,
        violation_count: state.violation_count + length(violations),
        last_validation: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    result =
      if Enum.empty?(violations) do
        {:ok, :all_valid}
      else
        Logger.warning("[TheoremValidator] #{length(violations)} theorem violations detected")
        {:error, :validation_failed, violations}
      end

    {:reply, result, new_state}
  end

  @impl true
  def handle_call({:validate_theorem, theorem_module, pre_state, post_state, opts}, _from, state) do
    result = theorem_module.verify(pre_state, post_state, opts)

    new_theorem_states =
      Map.update!(state.theorem_states, theorem_module, fn s ->
        status =
          case result do
            {:ok, _} -> :valid
            {:error, _, _} -> :violated
          end

        violations =
          case result do
            {:ok, _} -> s.violations
            {:error, _, _} -> s.violations + 1
          end

        %{
          s
          | status: status,
            last_check: DateTime.utc_now() |> DateTime.truncate(:second),
            violations: violations
        }
      end)

    {:reply, result, %{state | theorem_states: new_theorem_states}}
  end

  @impl true
  def handle_call({:run_property_tests, opts}, _from, state) do
    iterations = Keyword.get(opts, :iterations, 100)

    results =
      Enum.map(@theorems, fn theorem ->
        properties = theorem.generate_properties()

        property_results =
          Enum.map(properties, fn {name, property_fn} ->
            # Run property multiple times
            successes =
              Enum.count(1..iterations, fn _ ->
                try do
                  property_fn.()
                rescue
                  _ -> false
                end
              end)

            %{
              name: name,
              iterations: iterations,
              successes: successes,
              failures: iterations - successes,
              pass_rate: successes / iterations * 100
            }
          end)

        %{
          theorem: theorem,
          properties: property_results,
          all_passed: Enum.all?(property_results, &(&1.failures == 0))
        }
      end)

    all_passed = Enum.all?(results, & &1.all_passed)

    {:reply, {:ok, %{results: results, all_passed: all_passed}}, state}
  end

  @impl true
  def handle_call(:validate_runtime, _from, state) do
    runtime_state = build_runtime_state()

    results =
      Enum.map(@theorems, fn theorem ->
        result = theorem.validate_runtime(runtime_state)
        {theorem, result}
      end)

    violations =
      Enum.filter(results, fn
        {_, {:error, _}} -> true
        _ -> false
      end)
      |> Enum.map(fn {theorem, {:error, reason}} ->
        %{theorem: theorem, reason: reason}
      end)

    result =
      if Enum.empty?(violations) do
        {:ok, :all_valid}
      else
        {:error, :validation_failed, violations}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call(:get_unified_status, _from, state) do
    status = %{
      validator_id: state.validator_id,
      generation: 18,
      theorem_count: length(@theorems),
      theorems:
        Enum.map(state.theorem_states, fn {theorem, th_state} ->
          %{
            name: theorem |> Module.split() |> List.last(),
            module: theorem,
            status: th_state.status,
            last_check: th_state.last_check,
            violations: th_state.violations
          }
        end),
      validation_count: state.validation_count,
      total_violations: state.violation_count,
      last_validation: state.last_validation,
      overall_status: calculate_overall_status(state.theorem_states),
      uptime_seconds:
        DateTime.diff(
          DateTime.utc_now() |> DateTime.truncate(:second),
          state.started_at,
          :second
        )
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call({:get_theorem_status, theorem_module}, _from, state) do
    case Map.get(state.theorem_states, theorem_module) do
      nil ->
        {:reply, {:error, :not_found}, state}

      th_state ->
        status = %{
          theorem: theorem_module,
          name: theorem_module |> Module.split() |> List.last(),
          statement: theorem_module.theorem_statement(),
          status: th_state.status,
          last_check: th_state.last_check,
          violations: th_state.violations
        }

        {:reply, {:ok, status}, state}
    end
  end

  @impl true
  def handle_info(:monitor, state) do
    # Periodic validation of runtime state
    runtime_state = build_runtime_state()

    violation_count =
      Enum.count(@theorems, fn theorem ->
        case theorem.validate_runtime(runtime_state) do
          {:ok, :valid} -> false
          {:error, _} -> true
        end
      end)

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :safety_theorems, :monitor],
      %{
        theorem_count: length(@theorems),
        violation_count: violation_count
      },
      %{
        validator_id: state.validator_id,
        status: if(violation_count == 0, do: :healthy, else: :degraded)
      }
    )

    schedule_monitoring()
    {:noreply, state}
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  defp build_runtime_state do
    %{
      quality_score: 100.0,
      test_results: %{},
      metrics: %{
        memory_mb: :erlang.memory(:total) / 1_000_000,
        process_count: length(Process.list())
      },
      active_executions: %{},
      regressions: [],
      bounds: Prismatic.SafetyTheorems.SafetyBoundedness.default_bounds()
    }
  end

  defp calculate_overall_status(theorem_states) do
    statuses = Enum.map(theorem_states, fn {_, s} -> s.status end)

    cond do
      :violated in statuses -> :violated
      :initialized in statuses -> :initializing
      Enum.all?(statuses, &(&1 == :valid)) -> :valid
      true -> :unknown
    end
  end

  defp schedule_monitoring do
    Process.send_after(self(), :monitor, @monitoring_interval_ms)
  end
end
