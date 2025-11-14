defmodule Prismatic.Investigations.RunCoordinator do
  @moduledoc """
  GenServer coordinator for epistemic run orchestration.

  Coordinates the lifecycle of an epistemic investigation run, managing:
  - Phase transitions and state machine progression
  - Agent society activation and coordination
  - Progress tracking and real-time updates
  - Error recovery and graceful degradation

  ## Usage

      # Start coordinator for a run
      {:ok, pid} = RunCoordinator.start_link(run_id: "uuid")

      # Execute run phases
      RunCoordinator.execute_phase(pid, :collecting)
      RunCoordinator.update_progress(pid, 50, %{agents_active: ["osint-1"]})

      # Complete run
      RunCoordinator.complete(pid)
  """

  use GenServer
  require Logger

  alias Prismatic.Investigations.{Storage, StateMachine}

  @type run_id :: Ecto.UUID.t()
  @type phase ::
          :init
          | :osint_collection
          | :ir_analysis
          | :quality_validation
          | :report_synthesis
          | :complete
  @type state :: %{
          run_id: run_id(),
          current_phase: phase(),
          completion_pct: integer(),
          agents_active: [String.t()],
          started_at: DateTime.t(),
          errors: [map()]
        }

  ## Client API

  @doc """
  Start coordinator for epistemic run.

  ## Examples

      iex> RunCoordinator.start_link(run_id: "uuid")
      {:ok, #PID<0.123.0>}
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    run_id = Keyword.fetch!(opts, :run_id)
    GenServer.start_link(__MODULE__, run_id, name: via_tuple(run_id))
  end

  @doc """
  Execute specific phase of the run.

  ## Examples

      iex> RunCoordinator.execute_phase(pid, :collecting)
      :ok
  """
  @spec execute_phase(pid(), phase()) :: :ok | {:error, term()}
  def execute_phase(pid, phase) do
    GenServer.call(pid, {:execute_phase, phase})
  end

  @doc """
  Update run progress with real-time broadcasting.

  ## Examples

      iex> RunCoordinator.update_progress(pid, 50, %{agents_active: ["osint-1"]})
      :ok
  """
  @spec update_progress(pid(), integer(), map()) :: :ok
  def update_progress(pid, completion_pct, extra_data \\ %{}) do
    GenServer.cast(pid, {:update_progress, completion_pct, extra_data})
  end

  @doc """
  Complete the run successfully.

  ## Examples

      iex> RunCoordinator.complete(pid)
      :ok
  """
  @spec complete(pid()) :: :ok | {:error, term()}
  def complete(pid) do
    GenServer.call(pid, :complete)
  end

  @doc """
  Fail the run with error message.

  ## Examples

      iex> RunCoordinator.fail(pid, "Agent timeout")
      :ok
  """
  @spec fail(pid(), String.t()) :: :ok
  def fail(pid, error_message) do
    GenServer.cast(pid, {:fail, error_message})
  end

  ## Server Callbacks

  @impl true
  def init(run_id) do
    Logger.info("Starting RunCoordinator for run: #{run_id}")

    started_at = DateTime.utc_now() |> DateTime.truncate(:second)

    # Mark run as started in storage with initialized status
    {:ok, _run} =
      Storage.update_run_progress(
        run_id,
        :init,
        0,
        %{started_at: started_at}
      )

    state = %{
      run_id: run_id,
      current_phase: :init,
      completion_pct: 0,
      agents_active: [],
      started_at: started_at,
      errors: []
    }

    # Schedule initial phase execution
    send(self(), :initialize_run)

    {:ok, state}
  end

  @impl true
  def handle_call({:execute_phase, phase}, _from, state) do
    Logger.info("Executing phase #{phase} for run: #{state.run_id}")

    # Convert phases to statuses for state machine validation
    current_status = StateMachine.phase_to_status(state.current_phase)
    target_status = StateMachine.phase_to_status(phase)

    case StateMachine.validate_transition(current_status, target_status) do
      :ok ->
        # Update storage with new phase (Storage expects phase, not status)
        {:ok, _run} =
          Storage.update_run_progress(
            state.run_id,
            phase,
            state.completion_pct,
            %{agents_active: state.agents_active}
          )

        new_state = %{state | current_phase: phase}
        {:reply, :ok, new_state}

      {:error, reason} ->
        Logger.error(
          "Invalid phase transition #{current_status} -> #{target_status}: #{inspect(reason)}"
        )

        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:complete, _from, state) do
    Logger.info("Completing run: #{state.run_id}")

    case Storage.complete_run(state.run_id) do
      {:ok, _run} ->
        {:stop, :normal, :ok, state}

      {:error, reason} = error ->
        Logger.error("Failed to complete run: #{inspect(reason)}")
        {:reply, error, state}
    end
  end

  @impl true
  def handle_cast({:update_progress, completion_pct, extra_data}, state) do
    agents_active = Map.get(extra_data, :agents_active, state.agents_active)

    # Update storage with real-time broadcasting
    {:ok, _run} =
      Storage.update_run_progress(
        state.run_id,
        state.current_phase,
        completion_pct,
        %{agents_active: agents_active}
      )

    new_state = %{state | completion_pct: completion_pct, agents_active: agents_active}

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:fail, error_message}, state) do
    Logger.error("Run failed: #{error_message}")

    # Mark run as failed in storage
    # TODO(PLAT-001): Implement Storage.fail_run/2 [priority:high]
    # For now, just log and stop

    new_state = %{
      state
      | errors: [%{message: error_message, timestamp: DateTime.utc_now()} | state.errors]
    }

    {:stop, :shutdown, new_state}
  end

  @impl true
  def handle_info(:initialize_run, state) do
    Logger.info("Initializing run: #{state.run_id}")

    # Transition to OSINT collection phase
    send(self(), {:execute_phase, :osint_collection})

    {:noreply, state}
  end

  @impl true
  def handle_info({:execute_phase, phase}, state) do
    Logger.info("Executing phase #{phase} for run: #{state.run_id}")

    # Convert phases to statuses for state machine validation
    current_status = StateMachine.phase_to_status(state.current_phase)
    target_status = StateMachine.phase_to_status(phase)

    case StateMachine.validate_transition(current_status, target_status) do
      :ok ->
        # Update storage with new phase (Storage expects phase, not status)
        {:ok, _run} =
          Storage.update_run_progress(
            state.run_id,
            phase,
            state.completion_pct,
            %{agents_active: state.agents_active}
          )

        new_state = %{state | current_phase: phase}
        {:noreply, new_state}

      {:error, reason} ->
        Logger.error(
          "Invalid phase transition #{current_status} -> #{target_status}: #{inspect(reason)}"
        )

        {:noreply, %{state | errors: [%{phase: phase, reason: reason} | state.errors]}}
    end
  end

  @impl true
  def terminate(reason, state) do
    Logger.info("RunCoordinator terminating for run #{state.run_id}: #{inspect(reason)}")
    :ok
  end

  ## Private Functions

  defp via_tuple(run_id) do
    {:via, Registry, {Prismatic.Investigations.Registry, run_id}}
  end
end
