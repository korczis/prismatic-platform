defmodule PrismaticPrisc.Guardian.Council do
  @moduledoc """
  Guardian Council governance implementation.

  Manages the three-guardian council with voting rules:
  - 1-of-3 for PAUSE (any single guardian)
  - 2-of-3 for ACTION (expedite, override, emergency)

  ## Guardians

  | Role | ID | Authority |
  |------|-----|-----------|
  | Guardian Alpha | `:linh` | Full voting rights |
  | Guardian Beta | `:klob` | Full voting rights |
  | Guardian Gamma | `:zadr` | Full voting rights |

  ## Usage

      # Check if guardian is valid
      Council.valid_guardian?(:linh)
      #=> true

      # Request pause (1-of-3)
      {:ok, :paused} = Council.request_pause(:linh, "Author traveling")

      # Vote for action (2-of-3)
      {:ok, :vote_recorded} = Council.vote(:klob, :expedite)
      {:ok, :action_executed} = Council.vote(:zadr, :expedite)

  """

  use GenServer
  require Logger

  alias PrismaticPrisc.Audit.EventStore

  @type guardian_id :: :linh | :klob | :zadr
  @type vote_type :: :pause | :expedite | :override_pause | :emergency_execute

  @guardians [:linh, :klob, :zadr]
  @pause_actions [:pause]
  @action_votes [:expedite, :override_pause, :emergency_execute]

  defmodule State do
    @moduledoc false

    defstruct [
      :active_pause,
      :pending_votes,
      :vote_history,
      :last_activity
    ]

    @type t :: %__MODULE__{
            active_pause: pause_info() | nil,
            pending_votes: map(),
            vote_history: list(map()),
            last_activity: map()
          }

    @type pause_info :: %{
            guardian: atom(),
            reason: String.t(),
            started_at: DateTime.t(),
            expires_at: DateTime.t()
          }
  end

  # Client API

  @doc """
  Starts the Guardian Council.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Checks if a guardian ID is valid.
  """
  @spec valid_guardian?(atom()) :: boolean()
  def valid_guardian?(guardian_id) when guardian_id in @guardians, do: true
  def valid_guardian?(_), do: false

  @doc """
  Returns all guardian IDs.
  """
  @spec all_guardians() :: list(guardian_id())
  def all_guardians, do: @guardians

  @doc """
  Requests a pause from a guardian (1-of-3).

  Any single guardian can pause state transitions for up to 30 days.
  """
  @spec request_pause(guardian_id(), String.t()) :: {:ok, :paused} | {:error, term()}
  def request_pause(guardian_id, reason) do
    if valid_guardian?(guardian_id) do
      GenServer.call(__MODULE__, {:request_pause, guardian_id, reason}, 15_000)
    else
      {:error, :invalid_guardian}
    end
  end

  @doc """
  Clears an active pause.

  Can be cleared by:
  - The guardian who requested it
  - 2-of-3 override vote
  - Expiration
  """
  @spec clear_pause(guardian_id()) :: {:ok, :cleared} | {:error, term()}
  def clear_pause(guardian_id) do
    if valid_guardian?(guardian_id) do
      GenServer.call(__MODULE__, {:clear_pause, guardian_id}, 15_000)
    else
      {:error, :invalid_guardian}
    end
  end

  @doc """
  Submits a vote for an action.

  Vote types:
  - `:expedite` - Speed up FINALIZING → EXECUTED
  - `:override_pause` - Override existing pause
  - `:emergency_execute` - Emergency Grand Finale

  Returns `{:ok, :vote_recorded}` if more votes needed,
  or `{:ok, :action_executed}` if quorum met.
  """
  @spec vote(guardian_id(), vote_type(), String.t() | nil) ::
          {:ok, :vote_recorded | :action_executed} | {:error, term()}
  def vote(guardian_id, vote_type, reason \\ nil) do
    cond do
      not valid_guardian?(guardian_id) ->
        {:error, :invalid_guardian}

      vote_type not in @action_votes ->
        {:error, :invalid_vote_type}

      true ->
        GenServer.call(__MODULE__, {:vote, guardian_id, vote_type, reason}, 15_000)
    end
  end

  @doc """
  Returns current pause status.
  """
  @spec get_pause_status() :: {:paused, map()} | :not_paused
  def get_pause_status do
    GenServer.call(__MODULE__, :get_pause_status, 15_000)
  end

  @doc """
  Returns pending votes for a vote type.
  """
  @spec get_pending_votes(vote_type()) :: list(guardian_id())
  def get_pending_votes(vote_type) do
    GenServer.call(__MODULE__, {:get_pending_votes, vote_type}, 15_000)
  end

  @doc """
  Returns the vote history.
  """
  @spec get_vote_history() :: list(map())
  def get_vote_history do
    GenServer.call(__MODULE__, :get_vote_history, 15_000)
  end

  @doc """
  Returns last activity timestamp for each guardian.
  """
  @spec get_last_activity() :: map()
  def get_last_activity do
    GenServer.call(__MODULE__, :get_last_activity, 15_000)
  end

  @doc """
  Checks if quorum is met for a vote type.
  """
  @spec quorum_met?(vote_type()) :: boolean()
  def quorum_met?(vote_type) do
    GenServer.call(__MODULE__, {:quorum_met?, vote_type}, 15_000)
  end

  @doc """
  Returns required votes for quorum.
  """
  @spec required_quorum(vote_type()) :: non_neg_integer()
  def required_quorum(vote_type) when vote_type in @pause_actions, do: 1
  def required_quorum(vote_type) when vote_type in @action_votes, do: 2
  def required_quorum(_), do: 2

  # Server Callbacks

  @impl true
  def init(_opts) do
    state = %State{
      active_pause: nil,
      pending_votes: %{},
      vote_history: [],
      last_activity: %{}
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:request_pause, guardian_id, reason}, _from, state) do
    now = DateTime.utc_now()
    expires_at = DateTime.add(now, 30 * 24 * 3600, :second)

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

    Logger.info("[PriSC.Council] PAUSE requested by #{guardian_id}: #{reason}")

    # Also pause the StateMachine
    PrismaticPrisc.StateMachine.guardian_pause(guardian_id, reason)

    new_state = %{
      state
      | active_pause: pause_info,
        last_activity: Map.put(state.last_activity, guardian_id, now)
    }

    notify_guardians(:pause_requested, pause_info)

    {:reply, {:ok, :paused}, new_state}
  end

  @impl true
  def handle_call({:clear_pause, guardian_id}, _from, state) do
    case state.active_pause do
      nil ->
        {:reply, {:error, :no_active_pause}, state}

      %{guardian: ^guardian_id} ->
        log_event(:pause_cleared, %{
          guardian: guardian_id,
          cleared_by: :owner
        })

        Logger.info("[PriSC.Council] PAUSE cleared by #{guardian_id}")

        {:reply, {:ok, :cleared}, %{state | active_pause: nil}}

      _other ->
        {:reply, {:error, :not_pause_owner}, state}
    end
  end

  @impl true
  def handle_call({:vote, guardian_id, vote_type, reason}, _from, state) do
    now = DateTime.utc_now()
    vote_key = vote_type

    current_votes = Map.get(state.pending_votes, vote_key, [])

    if guardian_id in current_votes do
      {:reply, {:error, :already_voted}, state}
    else
      new_votes = [guardian_id | current_votes]
      new_pending = Map.put(state.pending_votes, vote_key, new_votes)

      vote_record = %{
        guardian: guardian_id,
        vote_type: vote_type,
        reason: reason,
        voted_at: now
      }

      new_history = [vote_record | state.vote_history]

      log_event(:guardian_vote, %{
        guardian: guardian_id,
        vote_type: vote_type,
        vote_count: length(new_votes)
      })

      Logger.info(
        "[PriSC.Council] Vote from #{guardian_id} for #{vote_type} (#{length(new_votes)}/#{required_quorum(vote_type)})"
      )

      new_state = %{
        state
        | pending_votes: new_pending,
          vote_history: new_history,
          last_activity: Map.put(state.last_activity, guardian_id, now)
      }

      if length(new_votes) >= required_quorum(vote_type) do
        result = execute_action(vote_type, new_state)
        cleared_pending = Map.delete(new_pending, vote_key)

        {:reply, {:ok, :action_executed}, %{result | pending_votes: cleared_pending}}
      else
        notify_guardians(:vote_recorded, vote_record)
        {:reply, {:ok, :vote_recorded}, new_state}
      end
    end
  end

  @impl true
  def handle_call(:get_pause_status, _from, state) do
    result =
      case state.active_pause do
        nil -> :not_paused
        pause -> {:paused, pause}
      end

    # Check for expiration
    result =
      case result do
        {:paused, pause} ->
          if DateTime.compare(DateTime.utc_now(), pause.expires_at) == :gt do
            :not_paused
          else
            result
          end

        other ->
          other
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_pending_votes, vote_type}, _from, state) do
    votes = Map.get(state.pending_votes, vote_type, [])
    {:reply, votes, state}
  end

  @impl true
  def handle_call(:get_vote_history, _from, state) do
    {:reply, state.vote_history, state}
  end

  @impl true
  def handle_call(:get_last_activity, _from, state) do
    {:reply, state.last_activity, state}
  end

  @impl true
  def handle_call({:quorum_met?, vote_type}, _from, state) do
    votes = Map.get(state.pending_votes, vote_type, [])
    met = length(votes) >= required_quorum(vote_type)
    {:reply, met, state}
  end

  # Private Functions

  defp execute_action(vote_type, state) do
    Logger.warning("[PriSC.Council] Executing action: #{vote_type}")

    log_event(:guardian_action, %{
      action: vote_type,
      executed_at: DateTime.utc_now()
    })

    case vote_type do
      :expedite ->
        PrismaticPrisc.StateMachine.expedite_execution()
        state

      :override_pause ->
        %{state | active_pause: nil}

      :emergency_execute ->
        PrismaticPrisc.StateMachine.emergency_execute()
        state

      _ ->
        state
    end
  end

  defp notify_guardians(event_type, data) do
    Logger.debug("[PriSC.Council] Notifying guardians: #{event_type}")

    Enum.each(@guardians, fn guardian ->
      send_notification(guardian, event_type, data)
    end)
  end

  defp send_notification(guardian, event_type, data) do
    Logger.debug("[PriSC.Council] Notification to #{guardian}: #{event_type}")

    log_event(:notification_sent, %{
      guardian: guardian,
      event_type: event_type,
      data: data
    })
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
