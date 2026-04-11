defmodule Prismatic.GitLab.TimeTracker do
  @moduledoc """
  ETS-backed GenServer that accumulates time during work sessions
  and logs spent time to GitLab issues.

  ## Architecture

  Tracks wall-clock time + commit activity during a session, then uses
  the three-signal estimation model from `CommitAnalyzer` to compute
  realistic time spent. Logs to GitLab via the `/add_spent_time` API.

  ## Usage

      # Start tracking linked to an issue
      {:ok, session} = TimeTracker.start_session(issue_iid: 123)

      # Record commits as they happen
      :ok = TimeTracker.record_commit(%{hash: "abc123", type: :feat, diff_lines: 45})

      # Check status
      {:ok, status} = TimeTracker.status()

      # Stop and get summary
      {:ok, summary} = TimeTracker.stop_session()

      # Log time to GitLab
      {:ok, minutes} = TimeTracker.log_spend(123)
  """

  use GenServer
  require Logger

  alias Prismatic.GitLab.CommitAnalyzer

  @ets_table :gitlab_time_tracker
  @persist_interval :timer.seconds(60)
  @persist_dir ".claude/gitlab-time-tracker"
  @persist_file "state.json"

  @type commit_entry :: %{
          hash: String.t(),
          type: CommitAnalyzer.commit_type(),
          diff_lines: non_neg_integer(),
          recorded_at: DateTime.t()
        }

  @type session :: %{
          id: String.t(),
          issue_iid: integer() | nil,
          started_at: DateTime.t(),
          commits: [commit_entry()],
          logged: boolean()
        }

  @type state :: %{
          active_session: session() | nil,
          completed_sessions: [session()],
          ets_table: atom(),
          last_persist: DateTime.t()
        }

  # --- Client API ---

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Start a new time tracking session.

  ## Options

  - `:issue_iid` - GitLab issue IID to link the session to
  """
  @spec start_session(keyword()) :: {:ok, session()} | {:error, :session_active}
  def start_session(opts \\ []) do
    GenServer.call(__MODULE__, {:start_session, opts}, 15_000)
  end

  @doc """
  Stop the active session and return a summary.
  """
  @spec stop_session() :: {:ok, map()} | {:error, :no_active_session}
  def stop_session do
    GenServer.call(__MODULE__, :stop_session, 15_000)
  end

  @doc """
  Record a commit in the active session.
  """
  @spec record_commit(map()) :: :ok | {:error, :no_active_session}
  def record_commit(commit) when is_map(commit) do
    GenServer.call(__MODULE__, {:record_commit, commit}, 15_000)
  end

  @doc """
  Get status of the active session.
  """
  @spec status() :: {:ok, map()} | {:error, :no_active_session}
  def status do
    GenServer.call(__MODULE__, :status, 15_000)
  end

  @doc """
  Log accumulated time to GitLab issue.

  If `issue_iid` is nil, uses the issue linked to the active/last session.
  """
  @spec log_spend(integer() | nil) :: {:ok, pos_integer()} | {:error, term()}
  def log_spend(issue_iid \\ nil) do
    GenServer.call(__MODULE__, {:log_spend, issue_iid}, 30_000)
  end

  @doc """
  Get all completed sessions.
  """
  @spec completed_sessions() :: [session()]
  def completed_sessions do
    GenServer.call(__MODULE__, :completed_sessions, 15_000)
  end

  # --- GenServer Callbacks ---

  @impl true
  def init(_opts) do
    table = ensure_ets_table()
    state = restore_state(table)
    schedule_persist()

    Logger.info(
      "[TimeTracker] Initialized with #{length(state.completed_sessions)} restored sessions"
    )

    {:ok, state}
  end

  @impl true
  def handle_call({:start_session, opts}, _from, %{active_session: nil} = state) do
    session = %{
      id: generate_session_id(),
      issue_iid: Keyword.get(opts, :issue_iid),
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      commits: [],
      logged: false
    }

    new_state = %{state | active_session: session}
    persist_to_ets(new_state)

    :telemetry.execute(
      [:prismatic, :gitlab, :time_tracker, :session_started],
      %{count: 1},
      %{session_id: session.id, issue_iid: session.issue_iid}
    )

    Logger.info(
      "[TimeTracker] Session started: #{session.id}, issue: #{inspect(session.issue_iid)}"
    )

    {:reply, {:ok, session}, new_state}
  end

  def handle_call({:start_session, _opts}, _from, state) do
    {:reply, {:error, :session_active}, state}
  end

  @impl true
  def handle_call(:stop_session, _from, %{active_session: nil} = state) do
    {:reply, {:error, :no_active_session}, state}
  end

  def handle_call(:stop_session, _from, %{active_session: session} = state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    elapsed = DateTime.diff(now, session.started_at, :second)
    session_minutes = div(elapsed, 60)

    estimated =
      if session.commits == [] do
        max(15, CommitAnalyzer.estimate_minutes(session_minutes, :other, 0))
      else
        session.commits
        |> Enum.map(fn c ->
          CommitAnalyzer.estimate_minutes(
            div(session_minutes, max(1, length(session.commits))),
            c.type,
            c.diff_lines
          )
        end)
        |> Enum.sum()
        |> then(&max(&1, CommitAnalyzer.estimate_minutes(session_minutes, :other, 0)))
      end

    summary = %{
      session_id: session.id,
      issue_iid: session.issue_iid,
      started_at: session.started_at,
      ended_at: now,
      elapsed_seconds: elapsed,
      elapsed_formatted: format_elapsed(elapsed),
      commit_count: length(session.commits),
      estimated_minutes: estimated,
      estimated_formatted: CommitAnalyzer.format_duration(estimated)
    }

    completed = Map.put(session, :ended_at, now)

    new_state = %{
      state
      | active_session: nil,
        completed_sessions: [completed | state.completed_sessions]
    }

    persist_to_ets(new_state)

    :telemetry.execute(
      [:prismatic, :gitlab, :time_tracker, :session_stopped],
      %{elapsed_seconds: elapsed, estimated_minutes: estimated},
      %{session_id: session.id, commit_count: length(session.commits)}
    )

    Logger.info(
      "[TimeTracker] Session stopped: #{session.id}, " <>
        "elapsed: #{summary.elapsed_formatted}, " <>
        "estimated: #{summary.estimated_formatted}"
    )

    {:reply, {:ok, summary}, new_state}
  end

  @impl true
  def handle_call({:record_commit, _commit}, _from, %{active_session: nil} = state) do
    {:reply, {:error, :no_active_session}, state}
  end

  def handle_call({:record_commit, commit}, _from, %{active_session: session} = state) do
    entry = %{
      hash: Map.get(commit, :hash, "unknown"),
      type: Map.get(commit, :type, :other),
      diff_lines: Map.get(commit, :diff_lines, 0),
      recorded_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    updated_session = %{session | commits: session.commits ++ [entry]}
    new_state = %{state | active_session: updated_session}
    persist_to_ets(new_state)

    :telemetry.execute(
      [:prismatic, :gitlab, :time_tracker, :commit_recorded],
      %{diff_lines: entry.diff_lines},
      %{session_id: session.id, hash: entry.hash, type: entry.type}
    )

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:status, _from, %{active_session: nil} = state) do
    {:reply, {:error, :no_active_session}, state}
  end

  def handle_call(:status, _from, %{active_session: session} = state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    elapsed = DateTime.diff(now, session.started_at, :second)

    status = %{
      session_id: session.id,
      issue_iid: session.issue_iid,
      started_at: session.started_at,
      elapsed_seconds: elapsed,
      elapsed_formatted: format_elapsed(elapsed),
      commit_count: length(session.commits),
      commits: Enum.map(session.commits, &Map.take(&1, [:hash, :type]))
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call({:log_spend, override_iid}, _from, state) do
    {session, source} = find_session_for_logging(state, override_iid)

    case session do
      nil ->
        {:reply, {:error, :no_session_to_log}, state}

      session ->
        issue_iid = override_iid || session.issue_iid

        if is_nil(issue_iid) do
          {:reply, {:error, :no_issue_linked}, state}
        else
          minutes = compute_session_minutes(session)

          case do_log_spend(issue_iid, minutes) do
            {:ok, _} ->
              new_state = mark_session_logged(state, session.id, source)
              persist_to_ets(new_state)

              :telemetry.execute(
                [:prismatic, :gitlab, :time_tracker, :spend_logged],
                %{minutes: minutes},
                %{issue_iid: issue_iid, session_id: session.id}
              )

              Logger.info(
                "[TimeTracker] Logged #{CommitAnalyzer.format_duration(minutes)} on issue ##{issue_iid}"
              )

              {:reply, {:ok, minutes}, new_state}

            {:error, reason} ->
              {:reply, {:error, reason}, state}
          end
        end
    end
  end

  @impl true
  def handle_call(:completed_sessions, _from, state) do
    {:reply, state.completed_sessions, state}
  end

  @impl true
  def handle_info(:persist, state) do
    persist_to_disk(state)
    schedule_persist()
    {:noreply, %{state | last_persist: DateTime.utc_now() |> DateTime.truncate(:second)}}
  end

  def handle_info(_msg, state), do: {:noreply, state}

  # --- Private ---

  defp ensure_ets_table do
    case :ets.whereis(@ets_table) do
      :undefined ->
        :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])

      ref ->
        ref
    end
  end

  defp persist_to_ets(state) do
    :ets.insert(@ets_table, {:state, serialize_state(state)})
  end

  defp restore_state(table) do
    case :ets.lookup(table, :state) do
      [{:state, data}] ->
        deserialize_state(data, table)

      [] ->
        restored = restore_from_disk(table)

        if restored do
          restored
        else
          %{
            active_session: nil,
            completed_sessions: [],
            ets_table: table,
            last_persist: DateTime.utc_now() |> DateTime.truncate(:second)
          }
        end
    end
  end

  defp serialize_state(state) do
    %{
      active_session: state.active_session,
      completed_sessions: Enum.take(state.completed_sessions, 50)
    }
  end

  defp deserialize_state(data, table) do
    %{
      active_session: Map.get(data, :active_session),
      completed_sessions: Map.get(data, :completed_sessions, []),
      ets_table: table,
      last_persist: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp persist_to_disk(state) do
    dir = Path.join(File.cwd!(), @persist_dir)
    File.mkdir_p!(dir)
    path = Path.join(dir, @persist_file)

    data =
      %{
        active_session: session_to_map(state.active_session),
        completed_sessions: Enum.map(Enum.take(state.completed_sessions, 10), &session_to_map/1),
        persisted_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      }
      |> Jason.encode!(pretty: true)

    File.write!(path, data)
  rescue
    error ->
      Logger.warning("[TimeTracker] Failed to persist state: #{inspect(error)}")
  end

  defp restore_from_disk(table) do
    path = Path.join([File.cwd!(), @persist_dir, @persist_file])

    if File.exists?(path) do
      case File.read(path) do
        {:ok, content} ->
          case Jason.decode(content) do
            {:ok, data} ->
              %{
                active_session: map_to_session(Map.get(data, "active_session")),
                completed_sessions:
                  Enum.map(Map.get(data, "completed_sessions", []), &map_to_session/1)
                  |> Enum.reject(&is_nil/1),
                ets_table: table,
                last_persist: DateTime.utc_now() |> DateTime.truncate(:second)
              }

            _ ->
              nil
          end

        _ ->
          nil
      end
    end
  end

  defp session_to_map(nil), do: nil

  defp session_to_map(session) do
    %{
      "id" => session.id,
      "issue_iid" => session.issue_iid,
      "started_at" => DateTime.to_iso8601(session.started_at),
      "commits" =>
        Enum.map(session.commits, fn c ->
          %{
            "hash" => c.hash,
            "type" => Atom.to_string(c.type),
            "diff_lines" => c.diff_lines,
            "recorded_at" => DateTime.to_iso8601(c.recorded_at)
          }
        end),
      "logged" => Map.get(session, :logged, false),
      "ended_at" =>
        case Map.get(session, :ended_at) do
          nil -> nil
          dt -> DateTime.to_iso8601(dt)
        end
    }
  end

  defp map_to_session(nil), do: nil

  defp map_to_session(data) when is_map(data) do
    %{
      id: Map.get(data, "id"),
      issue_iid: Map.get(data, "issue_iid"),
      started_at: parse_datetime(Map.get(data, "started_at")),
      commits:
        Enum.map(Map.get(data, "commits", []), fn c ->
          %{
            hash: Map.get(c, "hash"),
            type: safe_to_atom(Map.get(c, "type", "other")),
            diff_lines: Map.get(c, "diff_lines", 0),
            recorded_at: parse_datetime(Map.get(c, "recorded_at"))
          }
        end),
      logged: Map.get(data, "logged", false),
      ended_at: parse_datetime(Map.get(data, "ended_at"))
    }
  end

  @allowed_types ~w(feat fix refactor test docs perf chore ci style other)a
  defp safe_to_atom(str) when is_binary(str) do
    atom = String.to_existing_atom(str)
    if atom in @allowed_types, do: atom, else: :other
  rescue
    ArgumentError -> :other
  end

  defp parse_datetime(nil), do: nil

  defp parse_datetime(str) when is_binary(str) do
    case DateTime.from_iso8601(str) do
      {:ok, dt, _offset} -> DateTime.truncate(dt, :second)
      _ -> nil
    end
  end

  defp find_session_for_logging(state, _override_iid) do
    cond do
      state.active_session != nil ->
        {state.active_session, :active}

      state.completed_sessions != [] ->
        latest = hd(state.completed_sessions)
        if not Map.get(latest, :logged, false), do: {latest, :completed}, else: {nil, nil}

      true ->
        {nil, nil}
    end
  end

  defp compute_session_minutes(session) do
    ended = Map.get(session, :ended_at, DateTime.utc_now() |> DateTime.truncate(:second))
    elapsed = DateTime.diff(ended, session.started_at, :second)
    session_minutes = div(elapsed, 60)

    if session.commits == [] do
      max(15, CommitAnalyzer.estimate_minutes(session_minutes, :other, 0))
    else
      total_diff = Enum.sum(Enum.map(session.commits, & &1.diff_lines))
      primary_type = most_common_type(session.commits)
      CommitAnalyzer.estimate_minutes(session_minutes, primary_type, total_diff)
    end
  end

  defp most_common_type(commits) do
    commits
    |> Enum.frequencies_by(& &1.type)
    |> Enum.max_by(fn {_type, count} -> count end, fn -> {:other, 0} end)
    |> elem(0)
  end

  defp mark_session_logged(state, session_id, :active) do
    if state.active_session && state.active_session.id == session_id do
      %{state | active_session: %{state.active_session | logged: true}}
    else
      state
    end
  end

  defp mark_session_logged(state, session_id, :completed) do
    updated =
      Enum.map(state.completed_sessions, fn s ->
        if s.id == session_id, do: Map.put(s, :logged, true), else: s
      end)

    %{state | completed_sessions: updated}
  end

  defp mark_session_logged(state, _session_id, _source), do: state

  defp do_log_spend(issue_iid, minutes) do
    config = gitlab_config()
    duration = CommitAnalyzer.format_duration(minutes)
    project_id = URI.encode_www_form(config.project_id)
    url = "#{config.base_url}/projects/#{project_id}/issues/#{issue_iid}/add_spent_time"
    headers = [{"Content-Type", "application/json"}, {"PRIVATE-TOKEN", config.token}]

    case Req.post(url, headers: headers, json: %{duration: duration}) do
      {:ok, %{status: status}} when status in [200, 201] ->
        {:ok, minutes}

      {:ok, %{status: status, body: body}} ->
        Logger.error("[TimeTracker] GitLab API error #{status}: #{inspect(body)}")
        {:error, {:api_error, status, body}}

      {:error, reason} ->
        Logger.error("[TimeTracker] HTTP error: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp gitlab_config do
    app_config =
      Application.get_env(:prismatic, Prismatic.Issues.Adapters.GitLab, [])
      |> Map.new()

    %{
      token: Map.get(app_config, :token) || System.get_env("GITLAB_TOKEN"),
      project_id:
        Map.get(app_config, :project_id) ||
          System.get_env("GITLAB_PROJECT_ID") || "korczis/prismatic-platform",
      base_url:
        Map.get(app_config, :base_url) ||
          System.get_env("GITLAB_BASE_URL") || "https://gitlab.com/api/v4"
    }
  end

  defp schedule_persist do
    Process.send_after(self(), :persist, @persist_interval)
  end

  defp generate_session_id do
    "tt-#{:erlang.unique_integer([:positive])}-#{System.system_time(:millisecond)}"
  end

  defp format_elapsed(seconds) do
    hours = div(seconds, 3600)
    mins = div(rem(seconds, 3600), 60)
    secs = rem(seconds, 60)

    cond do
      hours > 0 -> "#{hours}h#{mins}m#{secs}s"
      mins > 0 -> "#{mins}m#{secs}s"
      true -> "#{secs}s"
    end
  end
end
