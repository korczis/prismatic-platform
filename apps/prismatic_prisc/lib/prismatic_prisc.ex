defmodule PrismaticPrisc do
  @moduledoc """
  PriSC - Prismatic Succession Control

  A cryptographically verifiable dead-man switch system with:
  - Guardian Council governance (1-of-3 pause, 2-of-3 actions)
  - State machine: ALIVE → PENDING (21d) → FINALIZING (30d) → EXECUTED
  - Controlled secret release (NO public vault dump)
  - NI-12 life status verdict integration
  - Full event-driven replay capability

  ## Architecture

  The system consists of several key components:

  - `PrismaticPrisc.StateMachine` - Core FSM managing life status
  - `PrismaticPrisc.Heartbeat` - Cryptographic proof-of-life validation
  - `PrismaticPrisc.Guardian` - Council governance and voting
  - `PrismaticPrisc.Vault` - Encrypted secret storage
  - `PrismaticPrisc.DecisionInput` - Life/death determination signals
  - `PrismaticPrisc.GrandFinale` - Execution orchestration
  - `PrismaticPrisc.Audit` - Immutable event logging

  ## Quick Start

      # Check current state
      PrismaticPrisc.get_state()
      #=> :alive

      # Submit heartbeat
      PrismaticPrisc.submit_heartbeat(heartbeat)
      #=> {:ok, :alive}

      # Guardian pause
      PrismaticPrisc.guardian_pause(:linh, "Author traveling")
      #=> {:ok, :paused}

  ## Configuration

      config :prismatic_prisc,
        heartbeat_timeout_days: 21,
        pending_duration_days: 21,
        finalizing_duration_days: 30,
        grace_period_days: 10

  See `docs/prisc/CONSTITUTION.md` for the authoritative specification.
  """

  alias PrismaticPrisc.StateMachine

  @type state :: :alive | :pending | :finalizing | :executed
  @type guardian_id :: :linh | :klob | :zadr

  @doc """
  Returns the current PriSC state.

  ## Examples

      iex> PrismaticPrisc.get_state()
      :alive

  """
  @spec get_state() :: state()
  def get_state do
    StateMachine.get_state()
  end

  @doc """
  Returns detailed status including metadata.

  ## Examples

      iex> PrismaticPrisc.get_status()
      %{
        state: :alive,
        entered_at: ~U[2025-12-29 10:00:00Z],
        last_heartbeat: ~U[2025-12-29 10:00:00Z],
        paused: false
      }

  """
  @spec get_status() :: map()
  def get_status do
    StateMachine.get_status()
  end

  @doc """
  Submits a heartbeat to prove Author is alive.

  Valid heartbeat types:
  - `:git_commit` - Signed git commit (weight: 1.0)
  - `:pgp_email` - PGP-signed email (weight: 0.9)
  - `:mobile_ping` - Mobile attestation (weight: 0.7)
  - `:physical_presence` - Guardian witnessed (weight: 1.0)
  - `:video_proof` - Video with temporal markers (weight: 0.95)

  ## Examples

      iex> heartbeat = %PrismaticPrisc.Heartbeat{type: :git_commit, signature: "..."}
      iex> PrismaticPrisc.submit_heartbeat(heartbeat)
      {:ok, :alive}

  """
  @spec submit_heartbeat(PrismaticPrisc.Heartbeat.t()) :: {:ok, state()} | {:error, term()}
  def submit_heartbeat(heartbeat) do
    StateMachine.submit_heartbeat(heartbeat)
  end

  @doc """
  Guardian requests pause on state transitions.

  Any single Guardian (1-of-3) can pause state transitions for up to 30 days.
  PAUSE can be renewed.

  ## Examples

      iex> PrismaticPrisc.guardian_pause(:linh, "Author traveling without connectivity")
      {:ok, :paused}

  """
  @spec guardian_pause(guardian_id(), String.t()) :: {:ok, :paused} | {:error, term()}
  def guardian_pause(guardian_id, reason) do
    StateMachine.guardian_pause(guardian_id, reason)
  end

  @doc """
  Guardian votes for action (requires 2-of-3).

  Actions available:
  - `:expedite` - Speed up FINALIZING → EXECUTED transition
  - `:override_pause` - Override existing PAUSE
  - `:emergency_execute` - Emergency Grand Finale

  ## Examples

      iex> PrismaticPrisc.guardian_vote(:klob, :expedite)
      {:ok, :vote_recorded}

      iex> PrismaticPrisc.guardian_vote(:zadr, :expedite)
      {:ok, :action_executed}

  """
  @spec guardian_vote(guardian_id(), atom()) :: {:ok, atom()} | {:error, term()}
  def guardian_vote(guardian_id, action) do
    StateMachine.guardian_vote(guardian_id, action)
  end

  @doc """
  Submits a decision input for life/death determination.

  Input types and weights:
  - `:obituary_detection` - Automated scan (0.9)
  - `:social_silence` - No activity (0.3)
  - `:email_bounce` - Address bouncing (0.2)
  - `:guardian_report` - Guardian info (0.8)
  - `:official_record` - Death certificate (1.0)
  - `:employer_notification` - Workplace (0.7)
  - `:family_contact` - Family report (0.85)

  ## Examples

      iex> input = %PrismaticPrisc.DecisionInput{type: :guardian_report, ...}
      iex> PrismaticPrisc.submit_decision_input(input)
      {:ok, 0.75}  # Current death probability

  """
  @spec submit_decision_input(PrismaticPrisc.DecisionInput.t()) ::
          {:ok, float()} | {:error, term()}
  def submit_decision_input(input) do
    StateMachine.submit_decision_input(input)
  end

  @doc """
  Returns the complete audit trail for the system.

  ## Examples

      iex> PrismaticPrisc.get_audit_trail()
      [
        %{event: :state_transition, from: :alive, to: :pending, at: ~U[...]},
        ...
      ]

  """
  @spec get_audit_trail() :: list(map())
  def get_audit_trail do
    PrismaticPrisc.Audit.EventStore.get_all()
  end

  @doc """
  Replays events from a specific timestamp to reconstruct state.

  Used for auditing and verification.

  ## Examples

      iex> PrismaticPrisc.replay_from(~U[2025-01-01 00:00:00Z])
      {:ok, %{state: :pending, ...}}

  """
  @spec replay_from(DateTime.t()) :: {:ok, map()} | {:error, term()}
  def replay_from(timestamp) do
    PrismaticPrisc.Audit.EventStore.replay_from(timestamp)
  end

  @doc """
  Returns the current death probability score based on decision inputs.

  Score thresholds:
  - 0.0 - 0.3: Likely alive
  - 0.3 - 0.5: Uncertain
  - 0.5 - 0.7: Probably deceased
  - 0.7 - 1.0: Confirmed deceased

  ## Examples

      iex> PrismaticPrisc.get_death_probability()
      0.15

  """
  @spec get_death_probability() :: float()
  def get_death_probability do
    StateMachine.get_death_probability()
  end

  @doc """
  Checks if the system is currently paused by a Guardian.

  ## Examples

      iex> PrismaticPrisc.paused?()
      false

  """
  @spec paused?() :: boolean()
  def paused? do
    StateMachine.paused?()
  end

  @doc """
  Returns time remaining until next state transition.

  Returns `nil` if in terminal state or paused.

  ## Examples

      iex> PrismaticPrisc.time_until_transition()
      {:pending_to_finalizing, 1_814_400}  # 21 days in seconds

  """
  @spec time_until_transition() :: {atom(), non_neg_integer()} | nil
  def time_until_transition do
    StateMachine.time_until_transition()
  end
end
