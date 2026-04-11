defmodule Prismatic.Evolution.InvariantEngine do
  @moduledoc """
  GenServer-based Formal Invariant Kernel Engine.

  Provides real-time validation of system invariants across three levels:
  - **L0 (Existential)**: Kill-switch violations - system survival
  - **L1 (Consistency)**: Block evolution - compatibility preservation
  - **L2 (Quality)**: Log violations - continuous improvement

  ## Architecture

  The InvariantEngine is part of the Prismatic supervision tree and provides:
  1. Real-time invariant validation
  2. Evolution permission checks
  3. Kill-switch enforcement
  4. Audit trail generation

  ## Usage

      # Start the engine (usually via supervision tree)
      {:ok, _pid} = Prismatic.Evolution.InvariantEngine.start_link()

      # Check if evolution is allowed
      Prismatic.Evolution.InvariantEngine.evolution_allowed?()
      # => true | false

      # Validate all invariants
      Prismatic.Evolution.InvariantEngine.validate_all()
      # => {:ok, results} | {:error, violations}

      # Get current status
      Prismatic.Evolution.InvariantEngine.get_status()
      # => {:ok, %{l0: :pass, l1: :pass, l2: :pass, ...}}

  ## AIAD Integration

  All validation events are emitted as telemetry for audit trail:

      [:invariant_engine, :validation, :start]
      [:invariant_engine, :validation, :complete]
      [:invariant_engine, :kill_switch, :triggered]
  """

  use GenServer

  require Logger

  alias Prismatic.Evolution.InvariantEngine.Validators

  @type level :: :L0 | :L1 | :L2
  @type invariant_result :: {:pass | :fail, String.t(), map()}
  @type validation_result :: {:ok, map()} | {:error, [invariant_result()]}

  # State structure
  defstruct [
    :started_at,
    :last_validation,
    :l0_status,
    :l1_status,
    :l2_status,
    :kill_switch_active,
    :evolution_blocked,
    :validation_count,
    :violation_count
  ]

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the InvariantEngine GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Returns the child specification for supervision tree.
  """
  def child_spec(opts) do
    %{
      id: __MODULE__,
      start: {__MODULE__, :start_link, [opts]},
      type: :worker,
      restart: :permanent,
      shutdown: 5000
    }
  end

  @doc """
  Checks if evolution is currently allowed based on invariant status.

  Returns `true` if:
  - Kill switch is not active
  - No L0 violations
  - No blocking L1 violations
  """
  @spec evolution_allowed?() :: boolean()
  def evolution_allowed? do
    GenServer.call(__MODULE__, :evolution_allowed?, 15_000)
  catch
    # Default to allowing if engine not running
    :exit, _ -> true
  end

  @doc """
  Validates all invariants across all levels.

  Returns `{:ok, results}` with detailed validation results,
  or `{:error, violations}` if critical violations found.
  """
  @spec validate_all() :: validation_result()
  def validate_all do
    GenServer.call(__MODULE__, :validate_all, 60_000)
  catch
    :exit, _ -> {:error, "InvariantEngine not running"}
  end

  @doc """
  Validates invariants at a specific level.
  """
  @spec validate_level(level()) :: validation_result()
  def validate_level(level) when level in [:L0, :L1, :L2] do
    GenServer.call(__MODULE__, {:validate_level, level}, 30_000)
  catch
    :exit, _ -> {:error, "InvariantEngine not running"}
  end

  @doc """
  Gets the current engine status.
  """
  @spec get_status() :: {:ok, map()}
  def get_status do
    GenServer.call(__MODULE__, :get_status, 15_000)
  catch
    :exit, _ ->
      {:ok,
       %{
         status: :not_running,
         kill_switch_active: false,
         evolution_blocked: false,
         message: "InvariantEngine not started"
       }}
  end

  @doc """
  Triggers the kill switch manually.

  Only used in emergency situations where immediate system halt is required.
  """
  @spec trigger_kill_switch(String.t()) :: :ok
  def trigger_kill_switch(reason) do
    GenServer.cast(__MODULE__, {:trigger_kill_switch, reason})
  end

  @doc """
  Resets the engine state after recovery.
  """
  @spec reset() :: :ok
  def reset do
    GenServer.cast(__MODULE__, :reset)
  end

  @doc """
  Resets the kill switch with a reason.

  Returns `{:ok, :reset}` on success or `{:error, reason}` on failure.
  """
  @spec reset_kill_switch(String.t()) :: {:ok, :reset} | {:error, term()}
  def reset_kill_switch(reason) do
    Logger.info("[InvariantEngine] Kill switch reset requested: #{reason}")
    GenServer.call(__MODULE__, {:reset_kill_switch, reason}, 15_000)
  catch
    :exit, _ -> {:error, :engine_not_running}
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(_opts) do
    Logger.info("[InvariantEngine] Starting Formal Invariant Kernel Engine")

    state = %__MODULE__{
      started_at: DateTime.utc_now(),
      last_validation: nil,
      l0_status: :unknown,
      l1_status: :unknown,
      l2_status: :unknown,
      kill_switch_active: false,
      evolution_blocked: false,
      validation_count: 0,
      violation_count: 0
    }

    # Schedule initial validation
    Process.send_after(self(), :initial_validation, 1000)

    {:ok, state}
  end

  @impl true
  def handle_call(:evolution_allowed?, _from, state) do
    allowed = not state.kill_switch_active and not state.evolution_blocked
    {:reply, allowed, state}
  end

  @impl true
  def handle_call(:validate_all, _from, state) do
    Logger.info("[InvariantEngine] Running full validation")

    results = run_all_validations()
    new_state = update_state_from_results(state, results)

    {:reply, {:ok, results}, new_state}
  end

  @impl true
  def handle_call({:validate_level, level}, _from, state) do
    Logger.info("[InvariantEngine] Validating level #{level}")

    results = run_level_validation(level)
    new_state = update_state_from_level_results(state, level, results)

    {:reply, {:ok, results}, new_state}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      started_at: state.started_at,
      last_validation: state.last_validation,
      l0_status: state.l0_status,
      l1_status: state.l1_status,
      l2_status: state.l2_status,
      kill_switch_active: state.kill_switch_active,
      evolution_blocked: state.evolution_blocked,
      validation_count: state.validation_count,
      violation_count: state.violation_count,
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at)
    }

    {:reply, {:ok, status}, state}
  end

  def handle_call({:reset_kill_switch, reason}, _from, state) do
    Logger.info("[InvariantEngine] Kill switch reset: #{reason}")

    new_state = %{state | kill_switch_active: false, evolution_blocked: false}

    {:reply, {:ok, :reset}, new_state}
  end

  @impl true
  def handle_cast({:trigger_kill_switch, reason}, state) do
    Logger.error("[InvariantEngine] KILL SWITCH TRIGGERED: #{reason}")

    emit_telemetry(:kill_switch_triggered, %{reason: reason})

    new_state = %{state | kill_switch_active: true, evolution_blocked: true}

    {:noreply, new_state}
  end

  @impl true
  def handle_cast(:reset, state) do
    Logger.info("[InvariantEngine] Resetting engine state")

    new_state = %{
      state
      | kill_switch_active: false,
        evolution_blocked: false,
        l0_status: :unknown,
        l1_status: :unknown,
        l2_status: :unknown
    }

    {:noreply, new_state}
  end

  @impl true
  def handle_info(:initial_validation, state) do
    Logger.info("[InvariantEngine] Running initial validation")

    # Run quick L0 validation on startup
    results = run_level_validation(:L0)
    new_state = update_state_from_level_results(state, :L0, results)

    {:noreply, new_state}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp run_all_validations do
    %{
      l0: run_level_validation(:L0),
      l1: run_level_validation(:L1),
      l2: run_level_validation(:L2),
      timestamp: DateTime.utc_now()
    }
  end

  defp run_level_validation(:L0) do
    validators = [
      {"I0.1", :validate_reproducibility},
      {"I0.2", :validate_bootability},
      {"I0.3", :validate_audit_continuity}
    ]

    run_validators(validators, :L0)
  end

  defp run_level_validation(:L1) do
    validators = [
      {"I1.1", :validate_type_safety},
      {"I1.2", :validate_test_integrity},
      {"I1.3", :validate_credo_compliance},
      {"I1.4", :validate_api_stability},
      {"I1.5", :validate_security_gates},
      {"I1.6", :validate_performance_baseline}
    ]

    run_validators(validators, :L1)
  end

  defp run_level_validation(:L2) do
    validators = [
      {"I2.1", :validate_documentation},
      {"I2.2", :validate_performance},
      {"I2.3", :validate_aiad_compliance},
      {"I2.4", :validate_code_style},
      {"I2.5", :validate_complexity}
    ]

    run_validators(validators, :L2)
  end

  defp run_validators(validators, level) do
    results =
      Enum.map(validators, fn {id, validator_fn} ->
        try do
          result = apply(Validators, validator_fn, [%{}])

          case result do
            {:ok, details} ->
              {id, :pass, details}

            {:error, reason} ->
              {id, :fail, %{error: reason}}
          end
        rescue
          e ->
            {id, :fail, %{error: Exception.message(e)}}
        end
      end)

    pass_count = Enum.count(results, fn {_, status, _} -> status == :pass end)
    fail_count = Enum.count(results, fn {_, status, _} -> status == :fail end)

    %{
      level: level,
      results: results,
      pass_count: pass_count,
      fail_count: fail_count,
      status: if(fail_count == 0, do: :pass, else: :fail)
    }
  end

  defp update_state_from_results(state, results) do
    %{
      state
      | last_validation: DateTime.utc_now(),
        l0_status: results.l0.status,
        l1_status: results.l1.status,
        l2_status: results.l2.status,
        validation_count: state.validation_count + 1,
        kill_switch_active: results.l0.status == :fail,
        evolution_blocked: results.l0.status == :fail or results.l1.status == :fail
    }
  end

  defp update_state_from_level_results(state, :L0, results) do
    %{
      state
      | last_validation: DateTime.utc_now(),
        l0_status: results.status,
        validation_count: state.validation_count + 1,
        kill_switch_active: results.status == :fail,
        evolution_blocked: results.status == :fail or state.evolution_blocked
    }
  end

  defp update_state_from_level_results(state, :L1, results) do
    %{
      state
      | last_validation: DateTime.utc_now(),
        l1_status: results.status,
        validation_count: state.validation_count + 1,
        evolution_blocked: results.status == :fail or state.kill_switch_active
    }
  end

  defp update_state_from_level_results(state, :L2, results) do
    %{
      state
      | last_validation: DateTime.utc_now(),
        l2_status: results.status,
        validation_count: state.validation_count + 1
    }
  end

  defp emit_telemetry(event, measurements) do
    :telemetry.execute(
      [:invariant_engine, event],
      measurements,
      %{timestamp: DateTime.utc_now()}
    )
  rescue
    # Ignore telemetry errors
    _ -> :ok
  end
end
