defmodule Prismatic.GitLab.SecureSessionStore do
  @moduledoc """
  Secure session tracking replacement for GitLabEnforcer.

  Fixes critical security issues:
  - Changes from :public to :protected ETS access
  - Adds TTL for automatic cleanup
  - Adds size limits to prevent memory exhaustion
  - Sanitizes all logged data
  """

  use GenServer
  require Logger

  @table_name :gitlab_session_tracking_secure
  @max_sessions 1000
  # 24 hour cleanup
  @session_ttl :timer.hours(24)
  # Cleanup every hour
  @cleanup_interval :timer.hours(1)

  defstruct [
    :table_ref,
    :cleanup_timer,
    sessions_count: 0,
    last_cleanup: nil
  ]

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Store session association with TTL and size limits.
  """
  def store_session(session_id, gitlab_issue_data) when is_binary(session_id) do
    GenServer.call(__MODULE__, {:store_session, session_id, gitlab_issue_data}, 5_000)
  end

  @doc """
  Retrieve session association.
  """
  def get_session(session_id) when is_binary(session_id) do
    GenServer.call(__MODULE__, {:get_session, session_id}, 5_000)
  end

  @doc """
  Archive session (soft delete with metadata).
  """
  def archive_session(session_id) when is_binary(session_id) do
    GenServer.cast(__MODULE__, {:archive_session, session_id})
  end

  @doc """
  Get session statistics (non-sensitive).
  """
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  # GenServer Implementation

  @impl true
  def init(_opts) do
    # Create PROTECTED table (not public!)
    table_ref =
      :ets.new(@table_name, [
        :set,
        # Only owner process can write
        :protected,
        :named_table,
        {:read_concurrency, true}
      ])

    # Schedule periodic cleanup
    cleanup_timer = schedule_cleanup()

    state = %__MODULE__{
      table_ref: table_ref,
      cleanup_timer: cleanup_timer,
      sessions_count: 0,
      last_cleanup: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.info("[SecureSessionStore] Started with protected ETS table")

    {:ok, state}
  end

  @impl true
  def handle_call({:store_session, session_id, gitlab_data}, _from, state) do
    cond do
      state.sessions_count >= @max_sessions ->
        {:reply, {:error, :max_sessions_reached}, state}

      true ->
        # Store with TTL
        entry = %{
          session_id: session_id,
          gitlab_iid: Map.get(gitlab_data, :gitlab_iid),
          gitlab_url: sanitize_url(Map.get(gitlab_data, :gitlab_url)),
          created_at: DateTime.utc_now() |> DateTime.truncate(:second),
          expires_at: DateTime.add(DateTime.utc_now(), @session_ttl, :millisecond)
        }

        :ets.insert(state.table_ref, {session_id, entry})

        new_state = %{state | sessions_count: state.sessions_count + 1}
        {:reply, {:ok, entry}, new_state}
    end
  end

  @impl true
  def handle_call({:get_session, session_id}, _from, state) do
    case :ets.lookup(state.table_ref, session_id) do
      [{^session_id, entry}] ->
        # Check TTL
        if DateTime.compare(DateTime.utc_now(), entry.expires_at) == :lt do
          {:reply, {:ok, entry}, state}
        else
          # Expired - delete and return not found
          :ets.delete(state.table_ref, session_id)
          new_state = %{state | sessions_count: max(0, state.sessions_count - 1)}
          {:reply, {:error, :expired}, new_state}
        end

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      sessions_count: state.sessions_count,
      last_cleanup: state.last_cleanup,
      table_memory_words: :ets.info(state.table_ref, :memory),
      table_size: :ets.info(state.table_ref, :size)
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_cast({:archive_session, session_id}, state) do
    case :ets.lookup(state.table_ref, session_id) do
      [{^session_id, entry}] ->
        # Update entry to archived status
        archived_entry =
          Map.put(entry, :archived_at, DateTime.utc_now() |> DateTime.truncate(:second))

        :ets.insert(state.table_ref, {session_id, archived_entry})

        Logger.info("[SecureSessionStore] Archived session: #{session_id}")

      [] ->
        Logger.warning(
          "[SecureSessionStore] Attempted to archive non-existent session: #{session_id}"
        )
    end

    {:noreply, state}
  end

  @impl true
  def handle_info(:cleanup_expired, state) do
    cleanup_count = cleanup_expired_sessions(state.table_ref)

    new_state = %{
      state
      | sessions_count: max(0, state.sessions_count - cleanup_count),
        last_cleanup: DateTime.utc_now() |> DateTime.truncate(:second),
        cleanup_timer: schedule_cleanup()
    }

    if cleanup_count > 0 do
      Logger.info("[SecureSessionStore] Cleaned up #{cleanup_count} expired sessions")
    end

    {:noreply, new_state}
  end

  # Private functions

  defp sanitize_url(nil), do: nil

  defp sanitize_url(url) when is_binary(url) do
    # Remove any potential tokens from URLs
    String.replace(url, ~r/[?&]token=[^&]+/, "")
  end

  defp cleanup_expired_sessions(table_ref) do
    now = DateTime.utc_now()

    # Find expired sessions
    expired_keys =
      :ets.foldl(
        fn {session_id, entry}, acc ->
          if DateTime.compare(now, entry.expires_at) == :gt do
            [session_id | acc]
          else
            acc
          end
        end,
        [],
        table_ref
      )

    # Delete expired sessions
    Enum.each(expired_keys, fn session_id ->
      :ets.delete(table_ref, session_id)
    end)

    length(expired_keys)
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup_expired, @cleanup_interval)
  end
end
