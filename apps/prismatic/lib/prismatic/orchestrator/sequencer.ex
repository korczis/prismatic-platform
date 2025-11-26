defmodule Prismatic.Orchestrator.Sequencer do
  @moduledoc """
  ETS-based deterministic sequence number generator for Orchestrator.

  Provides thread-safe monotonic sequence numbers scoped to sessions and jobs.
  Used for deterministic ordering of jobs and artifacts within orchestration execution.

  ## Sequence Scopes

  - **Global sessions**: Monotonic session sequence across entire orchestrator
  - **Session jobs**: Monotonic job sequence within specific session
  - **Job artifacts**: Monotonic artifact sequence within specific job

  ## Features

  - **Thread-safe**: Atomic ETS updates using `:ets.update_counter/3`
  - **Deterministic**: Monotonic sequences ensure reproducible execution order
  - **Fast**: Sub-microsecond sequence generation via ETS
  - **Scoped**: Separate sequences for different orchestration contexts

  ## Usage

      # Initialize ETS tables (called during application startup)
      Sequencer.init()

      # Get next session sequence
      session_seq = Sequencer.next_session()  # => 1, 2, 3, ...

      # Get next job sequence within session
      job_seq = Sequencer.next_job("session-123")  # => 1, 2, 3, ...

      # Get next artifact sequence within job
      artifact_seq = Sequencer.next_artifact("job-456")  # => 1, 2, 3, ...

  ## Implementation Details

  Uses two ETS tables:
  - `:orchestrator_sequences` - Global session sequence counter
  - `:orchestrator_session_sequences` - Per-session job and artifact counters

  Counter keys:
  - `:global_session` - Global session counter
  - `{:job, session_id}` - Job counter for session
  - `{:artifact, job_id}` - Artifact counter for job
  """

  require Logger

  @ets_global :orchestrator_sequences
  @ets_scoped :orchestrator_session_sequences

  @doc """
  Initialize ETS tables for sequence management.

  Creates two ETS tables:
  - Global sequence table for session IDs
  - Scoped sequence table for job and artifact IDs within sessions

  ## Returns

    `:ok` on success

  ## Examples

      iex> Sequencer.init()
      :ok
  """
  @spec init() :: :ok
  def init do
    # Global sequences (session counter)
    :ets.new(@ets_global, [
      :set,
      :named_table,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    # Scoped sequences (job and artifact counters per session/job)
    :ets.new(@ets_scoped, [
      :set,
      :named_table,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    # Initialize global session counter to 0
    :ets.insert(@ets_global, {:global_session, 0})

    Logger.info("Initialized orchestrator sequence tables")
    :ok
  rescue
    ArgumentError ->
      # Tables already exist
      Logger.debug("Orchestrator sequence tables already initialized")
      :ok
  end

  @doc """
  Get next global session sequence number.

  Thread-safe monotonic counter for session IDs across entire orchestrator.

  ## Returns

    Positive integer session sequence number (1, 2, 3, ...)

  ## Examples

      iex> Sequencer.next_session()
      1

      iex> Sequencer.next_session()
      2
  """
  @spec next_session() :: pos_integer()
  def next_session do
    :ets.update_counter(@ets_global, :global_session, {2, 1})
  end

  @doc """
  Get next job sequence number for the given session.

  Thread-safe monotonic counter scoped to specific session ID.

  ## Parameters

    * `session_id` - Session UUID

  ## Returns

    Positive integer job sequence number (1, 2, 3, ...) within session

  ## Examples

      iex> Sequencer.next_job("session-123")
      1

      iex> Sequencer.next_job("session-123")
      2

      iex> Sequencer.next_job("session-456")
      1  # Different session, fresh counter
  """
  @spec next_job(String.t()) :: pos_integer()
  def next_job(session_id) when is_binary(session_id) do
    key = {:job, session_id}

    # Initialize counter if doesn't exist
    :ets.insert_new(@ets_scoped, {key, 0})

    # Atomically increment and return new value
    :ets.update_counter(@ets_scoped, key, {2, 1})
  end

  @doc """
  Get next artifact sequence number for the given job.

  Thread-safe monotonic counter scoped to specific job ID.

  ## Parameters

    * `job_id` - Job UUID

  ## Returns

    Positive integer artifact sequence number (1, 2, 3, ...) within job

  ## Examples

      iex> Sequencer.next_artifact("job-456")
      1

      iex> Sequencer.next_artifact("job-456")
      2

      iex> Sequencer.next_artifact("job-789")
      1  # Different job, fresh counter
  """
  @spec next_artifact(String.t()) :: pos_integer()
  def next_artifact(job_id) when is_binary(job_id) do
    key = {:artifact, job_id}

    # Initialize counter if doesn't exist
    :ets.insert_new(@ets_scoped, {key, 0})

    # Atomically increment and return new value
    :ets.update_counter(@ets_scoped, key, {2, 1})
  end

  @doc """
  Reset all sequence counters (for testing only).

  WARNING: This should NEVER be called in production as it breaks determinism.

  ## Returns

    `:ok`

  ## Examples

      iex> Sequencer.reset()
      :ok
  """
  @spec reset() :: :ok
  def reset do
    :ets.delete_all_objects(@ets_global)
    :ets.delete_all_objects(@ets_scoped)
    :ets.insert(@ets_global, {:global_session, 0})
    Logger.warning("RESET all orchestrator sequences - TESTING ONLY")
    :ok
  end

  @doc """
  Get current value of session sequence (without incrementing).

  ## Returns

    Current session sequence value

  ## Examples

      iex> Sequencer.current_session()
      42
  """
  @spec current_session() :: non_neg_integer()
  def current_session do
    case :ets.lookup(@ets_global, :global_session) do
      [{:global_session, value}] -> value
      [] -> 0
    end
  end

  @doc """
  Get current value of job sequence for session (without incrementing).

  ## Parameters

    * `session_id` - Session UUID

  ## Returns

    Current job sequence value for session

  ## Examples

      iex> Sequencer.current_job("session-123")
      5
  """
  @spec current_job(String.t()) :: non_neg_integer()
  def current_job(session_id) when is_binary(session_id) do
    key = {:job, session_id}

    case :ets.lookup(@ets_scoped, key) do
      [{^key, value}] -> value
      [] -> 0
    end
  end

  @doc """
  Get current value of artifact sequence for job (without incrementing).

  ## Parameters

    * `job_id` - Job UUID

  ## Returns

    Current artifact sequence value for job

  ## Examples

      iex> Sequencer.current_artifact("job-456")
      12
  """
  @spec current_artifact(String.t()) :: non_neg_integer()
  def current_artifact(job_id) when is_binary(job_id) do
    key = {:artifact, job_id}

    case :ets.lookup(@ets_scoped, key) do
      [{^key, value}] -> value
      [] -> 0
    end
  end

  @doc """
  Get current session sequence for a specific session (without incrementing).

  Used by EventWriter for event sequencing within sessions.

  ## Parameters

    * `session_id` - Session UUID

  ## Returns

    Current session-specific sequence value

  ## Examples

      iex> Sequencer.current_session_seq("session-123")
      5

  """
  @spec current_session_seq(String.t()) :: non_neg_integer()
  def current_session_seq(session_id) when is_binary(session_id) do
    # Use same mechanism as jobs - session-level event counter
    key = {:session_events, session_id}

    case :ets.lookup(@ets_scoped, key) do
      [{^key, value}] -> value
      [] -> 0
    end
  end

  @doc """
  Get next session event sequence number for a specific session.

  Thread-safe monotonic counter scoped to specific session for event ordering.

  ## Parameters

    * `session_id` - Session UUID

  ## Returns

    Positive integer event sequence number (1, 2, 3, ...) within session

  ## Examples

      iex> Sequencer.next_session_event("session-123")
      1

      iex> Sequencer.next_session_event("session-123")
      2

  """
  @spec next_session_event(String.t()) :: pos_integer()
  def next_session_event(session_id) when is_binary(session_id) do
    key = {:session_events, session_id}

    # Initialize counter if doesn't exist
    :ets.insert_new(@ets_scoped, {key, 0})

    # Atomically increment and return new value
    :ets.update_counter(@ets_scoped, key, {2, 1})
  end
end
