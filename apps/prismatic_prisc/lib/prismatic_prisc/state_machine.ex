defmodule PrismaticPrisc.StateMachine do
  @moduledoc """
  Core Finite State Machine for PriSC.

  Manages the life status state transitions:
  - ALIVE: Normal operation, Author active
  - PENDING: Heartbeat timeout, 21-day monitoring
  - FINALIZING: Preparation for execution, 30 days
  - EXECUTED: Grand Finale complete, terminal state

  ## State Transition Diagram

      ALIVE ─── no heartbeat 21d ───► PENDING
        ▲                                │
        │ heartbeat                      │ 21 days elapsed
        │                                ▼
        └──────────────────────────── FINALIZING
                                         │
                                         │ 30 days OR 2-of-3 vote
                                         ▼
                                      EXECUTED (terminal)

  ## Guardian Controls

  - 1-of-3: PAUSE any transition (up to 30 days, renewable)
  - 2-of-3: Expedite FINALIZING → EXECUTED
  - 2-of-3: Override PAUSE

  See `docs/prisc/CONSTITUTION.md` for the authoritative specification.
  """

  use GenServer
  require Logger

  alias PrismaticPrisc.Audit.EventStore

  @type state :: :alive | :pending | :finalizing | :executed
  @type guardian_id :: :linh | :klob | :zadr

  @heartbeat_timeout_days 21
  @pending_duration_days 21
  @finalizing_duration_days 30
  @pause_max_days 30

  @day_in_seconds 86_400
  @check_interval_ms 60_000

  defmodule State do
    @moduledoc false

    defstruct [
      :current_state,
      :entered_at,
      :last_heartbeat,
      :pause,
      :decision_inputs,
      :guardian_votes,
      :death_probability,
      :timer_ref
    ]

    @type t :: %__MODULE__{
            current_state: PrismaticPrisc.StateMachine.state(),
            entered_at: DateTime.t(),
            last_heartbeat: DateTime.t() | nil,
            pause: pause_info() | nil,
            decision_inputs: list(map()),
            guardian_votes: map(),
            death_probability: float(),
            timer_ref: reference() | nil
          }

    @type pause_info :: %{
            guardian: PrismaticPrisc.StateMachine.guardian_id(),
            reason: String.t(),
            started_at: DateTime.t(),
            expires_at: DateTime.t()
          }
  end

  # Client API

  @doc """
  Starts the state machine.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Returns the current state.
  """
  @spec get_state() :: state()
  def get_state do
    GenServer.call(__MODULE__, :get_state, 15_000)
  end

  @doc """
  Returns detailed status.
  """
  @spec get_status() :: map()
  def get_status do
    GenServer.call(__MODULE__, :get_status, 15_000)
  end

  @doc """
  Submits a heartbeat to prove Author is alive.
  """
  @spec submit_heartbeat(map()) :: {:ok, state()} | {:error, term()}
  def submit_heartbeat(heartbeat) do
    GenServer.call(__MODULE__, {:submit_heartbeat, heartbeat}, 15_000)
  end

  @doc """
  Guardian requests a pause.
  """
  @spec guardian_pause(guardian_id(), String.t()) :: {:ok, :paused} | {:error, term()}
  def guardian_pause(guardian_id, reason) do
    GenServer.call(__MODULE__, {:guardian_pause, guardian_id, reason}, 15_000)
  end

  @doc """
  Guardian votes for an action.
  """
  @spec guardian_vote(guardian_id(), atom()) :: {:ok, atom()} | {:error, term()}
  def guardian_vote(guardian_id, action) do
    GenServer.call(__MODULE__, {:guardian_vote, guardian_id, action}, 15_000)
  end

  @doc """
  Expedites execution (called by Guardian Council with 2-of-3 vote).
  Only valid when in FINALIZING state.
  """
  @spec expedite_execution() :: {:ok, :executed} | {:error, term()}
  def expedite_execution do
    GenServer.call(__MODULE__, :expedite_execution, 15_000)
  end

  @doc """
  Emergency execution (called by Guardian Council with 2-of-3 vote).
  Can be called from any state except EXECUTED.
  """
  @spec emergency_execute() :: {:ok, :executed} | {:error, term()}
  def emergency_execute do
    GenServer.call(__MODULE__, :emergency_execute, 15_000)
  end

  @doc """
  Submits a decision input.
  """
  @spec submit_decision_input(map()) :: {:ok, float()} | {:error, term()}
  def submit_decision_input(input) do
    GenServer.call(__MODULE__, {:submit_decision_input, input}, 15_000)
  end

  @doc """
  Returns current death probability.
  """
  @spec get_death_probability() :: float()
  def get_death_probability do
    GenServer.call(__MODULE__, :get_death_probability, 15_000)
  end

  @doc """
  Checks if system is paused.
  """
  @spec paused?() :: boolean()
  def paused? do
    GenServer.call(__MODULE__, :paused?, 15_000)
  end

  @doc """
  Returns time until next transition.
  """
  @spec time_until_transition() :: {atom(), non_neg_integer()} | nil
  def time_until_transition do
    GenServer.call(__MODULE__, :time_until_transition, 15_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    now = DateTime.utc_now()

    state = %State{
      current_state: :alive,
      entered_at: now,
      last_heartbeat: now,
      pause: nil,
      decision_inputs: [],
      guardian_votes: %{},
      death_probability: 0.0,
      timer_ref: nil
    }

    log_event(:initialized, %{state: :alive, at: now})

    timer_ref = schedule_check()

    {:ok, %{state | timer_ref: timer_ref}}
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    {:reply, state.current_state, state}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      state: state.current_state,
      entered_at: state.entered_at,
      last_heartbeat: state.last_heartbeat,
      paused: state.pause != nil,
      pause_info: state.pause,
      death_probability: state.death_probability,
      decision_inputs_count: length(state.decision_inputs),
      guardian_votes: state.guardian_votes
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call({:submit_heartbeat, heartbeat}, _from, state) do
    case validate_heartbeat(heartbeat) do
      {:ok, weight} ->
        now = DateTime.utc_now()

        log_event(:heartbeat_received, %{
          type: Map.get(heartbeat, :type),
          weight: weight,
          at: now
        })

        new_state =
          case state.current_state do
            :alive ->
              %{state | last_heartbeat: now}

            :pending ->
              log_event(:state_transition, %{from: :pending, to: :alive, reason: :heartbeat})
              %{state | current_state: :alive, entered_at: now, last_heartbeat: now}

            :finalizing ->
              log_event(:state_transition, %{from: :finalizing, to: :alive, reason: :heartbeat})
              %{state | current_state: :alive, entered_at: now, last_heartbeat: now}

            :executed ->
              state
          end

        {:reply, {:ok, new_state.current_state}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:guardian_pause, guardian_id, reason}, _from, state) do
    if state.current_state == :executed do
      {:reply, {:error, :terminal_state}, state}
    else
      now = DateTime.utc_now()
      expires_at = DateTime.add(now, @pause_max_days * @day_in_seconds, :second)

      pause_info = %{
        guardian: guardian_id,
        reason: reason,
        started_at: now,
        expires_at: expires_at
      }

      log_event(:guardian_pause, %{
        guardian: guardian_id,
        reason: reason,
        expires_at: expires_at
      })

      {:reply, {:ok, :paused}, %{state | pause: pause_info}}
    end
  end

  @impl true
  def handle_call({:guardian_vote, guardian_id, action}, _from, state) do
    vote_key = {action, DateTime.utc_now() |> DateTime.to_date()}
    existing_votes = Map.get(state.guardian_votes, vote_key, [])

    if guardian_id in existing_votes do
      {:reply, {:error, :already_voted}, state}
    else
      updated_votes = [guardian_id | existing_votes]
      new_guardian_votes = Map.put(state.guardian_votes, vote_key, updated_votes)

      log_event(:guardian_vote, %{
        guardian: guardian_id,
        action: action,
        vote_count: length(updated_votes)
      })

      new_state = %{state | guardian_votes: new_guardian_votes}

      if length(updated_votes) >= 2 do
        result = execute_guardian_action(action, new_state)
        {:reply, {:ok, :action_executed}, result}
      else
        {:reply, {:ok, :vote_recorded}, new_state}
      end
    end
  end

  @impl true
  def handle_call({:submit_decision_input, input}, _from, state) do
    weight = get_input_weight(Map.get(input, :type))

    weighted_input =
      Map.merge(input, %{
        weight: weight,
        received_at: DateTime.utc_now()
      })

    new_inputs = [weighted_input | state.decision_inputs]
    new_probability = calculate_death_probability(new_inputs)

    log_event(:decision_input, %{
      type: Map.get(input, :type),
      weight: weight,
      new_probability: new_probability
    })

    new_state = %{state | decision_inputs: new_inputs, death_probability: new_probability}

    {:reply, {:ok, new_probability}, new_state}
  end

  @impl true
  def handle_call(:get_death_probability, _from, state) do
    {:reply, state.death_probability, state}
  end

  @impl true
  def handle_call(:paused?, _from, state) do
    paused = state.pause != nil and not pause_expired?(state.pause)
    {:reply, paused, state}
  end

  @impl true
  def handle_call(:time_until_transition, _from, state) do
    result =
      if state.pause != nil and not pause_expired?(state.pause) do
        nil
      else
        case state.current_state do
          :alive ->
            seconds_since_heartbeat =
              DateTime.diff(DateTime.utc_now(), state.last_heartbeat, :second)

            remaining = @heartbeat_timeout_days * @day_in_seconds - seconds_since_heartbeat
            if remaining > 0, do: {:alive_to_pending, remaining}, else: {:alive_to_pending, 0}

          :pending ->
            seconds_in_pending =
              DateTime.diff(DateTime.utc_now(), state.entered_at, :second)

            remaining = @pending_duration_days * @day_in_seconds - seconds_in_pending

            if remaining > 0,
              do: {:pending_to_finalizing, remaining},
              else: {:pending_to_finalizing, 0}

          :finalizing ->
            seconds_in_finalizing =
              DateTime.diff(DateTime.utc_now(), state.entered_at, :second)

            remaining = @finalizing_duration_days * @day_in_seconds - seconds_in_finalizing

            if remaining > 0,
              do: {:finalizing_to_executed, remaining},
              else: {:finalizing_to_executed, 0}

          :executed ->
            nil
        end
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call(:expedite_execution, _from, state) do
    case state.current_state do
      :finalizing ->
        now = DateTime.utc_now()

        log_event(:guardian_action, %{
          action: :expedite,
          from: :finalizing,
          to: :executed
        })

        trigger_grand_finale()

        {:reply, {:ok, :executed}, %{state | current_state: :executed, entered_at: now}}

      :executed ->
        {:reply, {:error, :already_executed}, state}

      other ->
        {:reply, {:error, {:invalid_state, other}}, state}
    end
  end

  @impl true
  def handle_call(:emergency_execute, _from, state) do
    case state.current_state do
      :executed ->
        {:reply, {:error, :already_executed}, state}

      _ ->
        now = DateTime.utc_now()

        log_event(:guardian_action, %{
          action: :emergency_execute,
          from: state.current_state,
          to: :executed
        })

        trigger_grand_finale()

        {:reply, {:ok, :executed}, %{state | current_state: :executed, entered_at: now}}
    end
  end

  @impl true
  def handle_info(:check_transitions, state) do
    new_state = check_and_transition(state)
    timer_ref = schedule_check()
    {:noreply, %{new_state | timer_ref: timer_ref}}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # Private Functions

  defp schedule_check do
    Process.send_after(self(), :check_transitions, @check_interval_ms)
  end

  defp check_and_transition(state) do
    if state.pause != nil and not pause_expired?(state.pause) do
      state
    else
      state = maybe_clear_expired_pause(state)

      case state.current_state do
        :alive ->
          check_alive_transition(state)

        :pending ->
          check_pending_transition(state)

        :finalizing ->
          check_finalizing_transition(state)

        :executed ->
          state
      end
    end
  end

  defp check_alive_transition(state) do
    now = DateTime.utc_now()
    seconds_since_heartbeat = DateTime.diff(now, state.last_heartbeat, :second)
    timeout_seconds = @heartbeat_timeout_days * @day_in_seconds

    if seconds_since_heartbeat >= timeout_seconds do
      Logger.warning("[PriSC] ALIVE → PENDING: No heartbeat for #{@heartbeat_timeout_days} days")

      log_event(:state_transition, %{
        from: :alive,
        to: :pending,
        reason: :heartbeat_timeout,
        last_heartbeat: state.last_heartbeat
      })

      %{state | current_state: :pending, entered_at: now}
    else
      state
    end
  end

  defp check_pending_transition(state) do
    now = DateTime.utc_now()
    seconds_in_pending = DateTime.diff(now, state.entered_at, :second)
    duration_seconds = @pending_duration_days * @day_in_seconds

    if seconds_in_pending >= duration_seconds and state.death_probability >= 0.7 do
      Logger.warning("[PriSC] PENDING → FINALIZING: #{@pending_duration_days} days elapsed")

      log_event(:state_transition, %{
        from: :pending,
        to: :finalizing,
        reason: :duration_elapsed,
        death_probability: state.death_probability
      })

      %{state | current_state: :finalizing, entered_at: now}
    else
      state
    end
  end

  defp check_finalizing_transition(state) do
    now = DateTime.utc_now()
    seconds_in_finalizing = DateTime.diff(now, state.entered_at, :second)
    duration_seconds = @finalizing_duration_days * @day_in_seconds

    if seconds_in_finalizing >= duration_seconds do
      Logger.error("[PriSC] FINALIZING → EXECUTED: Grand Finale initiated")

      log_event(:state_transition, %{
        from: :finalizing,
        to: :executed,
        reason: :duration_elapsed
      })

      trigger_grand_finale()

      %{state | current_state: :executed, entered_at: now}
    else
      state
    end
  end

  defp maybe_clear_expired_pause(state) do
    if state.pause != nil and pause_expired?(state.pause) do
      log_event(:pause_expired, %{
        guardian: state.pause.guardian,
        expired_at: state.pause.expires_at
      })

      %{state | pause: nil}
    else
      state
    end
  end

  defp pause_expired?(pause) do
    DateTime.compare(DateTime.utc_now(), pause.expires_at) == :gt
  end

  defp validate_heartbeat(heartbeat) do
    type = Map.get(heartbeat, :type)
    signature = Map.get(heartbeat, :signature)
    timestamp = Map.get(heartbeat, :timestamp, DateTime.utc_now())

    cond do
      is_nil(type) ->
        {:error, :missing_type}

      is_nil(signature) ->
        {:error, :missing_signature}

      not valid_timestamp?(timestamp) ->
        {:error, :invalid_timestamp}

      true ->
        weight = get_heartbeat_weight(type)
        {:ok, weight}
    end
  end

  defp valid_timestamp?(timestamp) do
    now = DateTime.utc_now()
    diff = DateTime.diff(now, timestamp, :second)
    diff >= 0 and diff <= 3600
  end

  defp get_heartbeat_weight(type) do
    case type do
      :git_commit -> 1.0
      :physical_presence -> 1.0
      :video_proof -> 0.95
      :pgp_email -> 0.9
      :mobile_ping -> 0.7
      _ -> 0.5
    end
  end

  defp get_input_weight(type) do
    case type do
      :official_record -> 1.0
      :obituary_detection -> 0.9
      :family_contact -> 0.85
      :guardian_report -> 0.8
      :employer_notification -> 0.7
      :social_silence -> 0.3
      :email_bounce -> 0.2
      _ -> 0.5
    end
  end

  defp calculate_death_probability(inputs) do
    if Enum.empty?(inputs) do
      0.0
    else
      weighted_sum =
        Enum.reduce(inputs, 0.0, fn input, acc ->
          weight = Map.get(input, :weight, 0.5)
          death_prob = Map.get(input, :death_probability, 0.5)
          acc + weight * death_prob
        end)

      total_weight =
        Enum.reduce(inputs, 0.0, fn input, acc ->
          acc + Map.get(input, :weight, 0.5)
        end)

      if total_weight > 0, do: weighted_sum / total_weight, else: 0.0
    end
  end

  defp execute_guardian_action(action, state) do
    case action do
      :expedite when state.current_state == :finalizing ->
        now = DateTime.utc_now()

        log_event(:guardian_action, %{
          action: :expedite,
          from: :finalizing,
          to: :executed
        })

        trigger_grand_finale()

        %{state | current_state: :executed, entered_at: now}

      :override_pause when state.pause != nil ->
        log_event(:guardian_action, %{
          action: :override_pause,
          overridden_guardian: state.pause.guardian
        })

        %{state | pause: nil}

      :emergency_execute ->
        now = DateTime.utc_now()

        log_event(:guardian_action, %{
          action: :emergency_execute,
          from: state.current_state,
          to: :executed
        })

        trigger_grand_finale()

        %{state | current_state: :executed, entered_at: now}

      _ ->
        state
    end
  end

  defp trigger_grand_finale do
    Logger.error("[PriSC] GRAND FINALE TRIGGERED")

    log_event(:grand_finale_triggered, %{
      at: DateTime.utc_now()
    })

    spawn(fn ->
      PrismaticPrisc.GrandFinale.Executor.execute()
    end)
  end

  defp log_event(event_type, data) do
    event = %{
      type: event_type,
      data: data,
      timestamp: DateTime.utc_now()
    }

    EventStore.append(event)
  end
end
