defmodule PrismaticClaude.SessionSync do
  @moduledoc """
  Auto-Session Context Sync GenServer.

  Automatically saves session context based on:
  - Time intervals (every 30 minutes by default)
  - Significant changes (file modifications, git commits)
  - Manual triggers

  Handles parallel session detection via PID files and manages
  the LATEST_SESSION.md symlink automatically.

  ## Features

  - Auto-saves session context every 30 minutes during active work
  - Detects significant changes (file modifications, git commits) and triggers saves
  - Manages LATEST_SESSION.md symlink automatically
  - Prevents collisions between parallel Claude sessions via lock files
  - Compresses old sessions (>7 days) automatically

  ## Usage

      # Start the sync daemon
      {:ok, pid} = PrismaticClaude.SessionSync.start_link([])

      # Force an immediate save
      :ok = PrismaticClaude.SessionSync.force_save("feature-implementation")

      # Get current status
      status = PrismaticClaude.SessionSync.status()

      # Stop the daemon
      :ok = PrismaticClaude.SessionSync.stop()

  ## Configuration

      config :prismatic_claude, :session_sync,
        interval_ms: 1_800_000,  # 30 minutes
        session_dir: ".claude/session-context",
        compress_after_days: 7,
        enable_git_monitoring: true

  """

  use GenServer

  require Logger

  alias PrismaticClaude.SessionContextGenerator

  # Default configuration
  @default_interval_ms 1_800_000  # 30 minutes
  @default_session_dir ".claude/session-context"
  @default_compress_after_days 7
  @lock_file ".session.lock"
  @pid_file ".session.pid"

  @type state :: %{
          session_id: String.t(),
          session_dir: String.t(),
          interval_ms: non_neg_integer(),
          last_save: DateTime.t() | nil,
          save_count: non_neg_integer(),
          modified_files: MapSet.t(),
          git_commits: [String.t()],
          timer_ref: reference() | nil,
          started_at: DateTime.t(),
          description: String.t() | nil,
          active: boolean(),
          compress_after_days: non_neg_integer()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the SessionSync GenServer.

  ## Options

  - `:interval_ms` - Auto-save interval in milliseconds (default: 30 minutes)
  - `:session_dir` - Directory for session files (default: ".claude/session-context")
  - `:description` - Initial session description
  - `:compress_after_days` - Compress sessions older than this (default: 7)

  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> PrismaticClaude.SessionSync.start_link(arg_1)
    result

    iex> PrismaticClaude.SessionSync.start_link(arg_2)
    result

    iex> PrismaticClaude.SessionSync.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Stops the SessionSync daemon gracefully.
  """
  @spec stop() :: :ok
  def stop do
    GenServer.stop(__MODULE__, :normal)
  end

  @doc """
  Forces an immediate session save.

  ## Parameters

  - `description` - Optional description for the session file name

  ## Returns

  - `{:ok, file_path}` on success
  - `{:error, reason}` on failure

  """
  @spec force_save(String.t() | nil) :: {:ok, String.t()} | {:error, term()}
  @doc """
  Executes force save.

    iex> PrismaticClaude.SessionSync.force_save(arg_1)
    result

    iex> PrismaticClaude.SessionSync.force_save(arg_2)
    result

    iex> PrismaticClaude.SessionSync.force_save(arg_3)
    result
  """
  def force_save(description \\ nil) do
    GenServer.call(__MODULE__, {:force_save, description})
  end

  @doc """
  Returns the current status of the sync daemon.

  ## Returns

  A map containing:
  - `:session_id` - Current session UUID
  - `:active` - Whether the daemon is actively monitoring
  - `:last_save` - Timestamp of last save
  - `:save_count` - Number of saves in this session
  - `:modified_files_count` - Number of tracked modified files
  - `:uptime_seconds` - How long the daemon has been running
  - `:next_auto_save` - Estimated time until next auto-save

  """
  @spec status() :: map()
  def status do
    GenServer.call(__MODULE__, :status)
  end

  @doc """
  Lists recent session files.

  ## Options

  - `:limit` - Maximum number of files to return (default: 10)
  - `:include_compressed` - Include compressed sessions (default: false)

  """
  @spec list_sessions(keyword()) :: {:ok, [map()]} | {:error, term()}
  @doc """
  Lists sessions.

    iex> PrismaticClaude.SessionSync.list_sessions(arg_1)
    [...]

    iex> PrismaticClaude.SessionSync.list_sessions(arg_2)
    [...]

    iex> PrismaticClaude.SessionSync.list_sessions(arg_3)
    [...]
  """
  def list_sessions(opts \\ []) do
    GenServer.call(__MODULE__, {:list_sessions, opts})
  end

  @doc """
  Records a file modification for tracking.

  Called by file system monitoring or manually when files are modified.
  """
  @spec record_file_change(String.t()) :: :ok
  @doc """
  Executes record file change.

    iex> PrismaticClaude.SessionSync.record_file_change("/path/to/file_1")
    result

    iex> PrismaticClaude.SessionSync.record_file_change("/path/to/file_2")
    result

    iex> PrismaticClaude.SessionSync.record_file_change("/path/to/file_3")
    result
  """
  def record_file_change(file_path) do
    GenServer.cast(__MODULE__, {:file_changed, file_path})
  end

  @doc """
  Records a git commit for tracking.

  Called after git commits are made.
  """
  @spec record_git_commit(String.t()) :: :ok
  @doc """
  Executes record git commit.

    iex> PrismaticClaude.SessionSync.record_git_commit(arg_1)
    result

    iex> PrismaticClaude.SessionSync.record_git_commit(arg_2)
    result

    iex> PrismaticClaude.SessionSync.record_git_commit(arg_3)
    result
  """
  def record_git_commit(commit_sha) do
    GenServer.cast(__MODULE__, {:git_commit, commit_sha})
  end

  @doc """
  Updates the session description.
  """
  @spec set_description(String.t()) :: :ok
  @doc """
  Sets description given description.

    iex> PrismaticClaude.SessionSync.set_description(arg_1)
    result

    iex> PrismaticClaude.SessionSync.set_description(arg_2)
    result

    iex> PrismaticClaude.SessionSync.set_description(arg_3)
    result
  """
  def set_description(description) do
    GenServer.cast(__MODULE__, {:set_description, description})
  end

  @doc """
  Triggers compression of old session files.

  Compresses sessions older than the configured threshold.
  """
  @spec compress_old_sessions() :: {:ok, non_neg_integer()} | {:error, term()}
  def compress_old_sessions do
    GenServer.call(__MODULE__, :compress_old_sessions, 60_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl GenServer
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticClaude.SessionSync.init([])
    result

    iex> PrismaticClaude.SessionSync.init([])
    result

    iex> PrismaticClaude.SessionSync.init([])
    result
  """
  def init(opts) do
    session_dir = Keyword.get(opts, :session_dir, get_config(:session_dir, @default_session_dir))
    interval_ms = Keyword.get(opts, :interval_ms, get_config(:interval_ms, @default_interval_ms))
    compress_after_days = Keyword.get(opts, :compress_after_days, get_config(:compress_after_days, @default_compress_after_days))
    description = Keyword.get(opts, :description)

    # Ensure session directory exists
    full_session_dir = Path.join(File.cwd!(), session_dir)
    File.mkdir_p!(full_session_dir)

    # Check for parallel sessions and acquire lock
    case acquire_session_lock(full_session_dir) do
      :ok ->
        session_id = generate_session_id()

        state = %{
          session_id: session_id,
          session_dir: full_session_dir,
          interval_ms: interval_ms,
          last_save: nil,
          save_count: 0,
          modified_files: MapSet.new(),
          git_commits: [],
          timer_ref: nil,
          started_at: DateTime.utc_now() |> DateTime.truncate(:second),
          description: description,
          active: true,
          compress_after_days: compress_after_days
        }

        # Schedule first auto-save
        timer_ref = schedule_auto_save(interval_ms)

        # Write PID file
        write_pid_file(full_session_dir)

        # Start git status monitoring
        send(self(), :check_git_status)

        Logger.info("[SessionSync] Started session #{session_id}")

        {:ok, %{state | timer_ref: timer_ref}}

      {:error, :locked} ->
        Logger.warning("[SessionSync] Another session is active, starting in read-only mode")

        state = %{
          session_id: "readonly-#{generate_session_id()}",
          session_dir: full_session_dir,
          interval_ms: interval_ms,
          last_save: nil,
          save_count: 0,
          modified_files: MapSet.new(),
          git_commits: [],
          timer_ref: nil,
          started_at: DateTime.utc_now() |> DateTime.truncate(:second),
          description: description,
          active: false,
          compress_after_days: compress_after_days
        }

        {:ok, state}
    end
  end

  @impl GenServer
  def handle_call({:force_save, description}, _from, state) do
    desc = description || state.description || generate_auto_description(state)

    case do_save_session(state, desc) do
      {:ok, file_path, new_state} ->
        {:reply, {:ok, file_path}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @spec handle_call(term(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> PrismaticClaude.SessionSync.handle_call(arg_1, arg_1, %{})
    result

    iex> PrismaticClaude.SessionSync.handle_call(arg_2, arg_2, %{})
    result

    iex> PrismaticClaude.SessionSync.handle_call(arg_3, arg_3, %{})
    result
  """
  def handle_call(:status, _from, state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    uptime_seconds = DateTime.diff(now, state.started_at, :second)

    next_auto_save =
      if state.timer_ref && state.active do
        case Process.read_timer(state.timer_ref) do
          false -> nil
          ms -> DateTime.add(now, div(ms, 1000), :second)
        end
      else
        nil
      end

    status = %{
      session_id: state.session_id,
      active: state.active,
      last_save: state.last_save,
      save_count: state.save_count,
      modified_files_count: MapSet.size(state.modified_files),
      git_commits_count: length(state.git_commits),
      uptime_seconds: uptime_seconds,
      next_auto_save: next_auto_save,
      description: state.description,
      session_dir: state.session_dir
    }

    {:reply, status, state}
  end

  def handle_call({:list_sessions, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 10)
    include_compressed = Keyword.get(opts, :include_compressed, false)

    result = list_session_files(state.session_dir, limit, include_compressed)
    {:reply, result, state}
  end

  def handle_call(:compress_old_sessions, _from, state) do
    result = do_compress_old_sessions(state.session_dir, state.compress_after_days)
    {:reply, result, state}
  end

  @impl GenServer
  def handle_cast({:file_changed, file_path}, state) do
    new_modified_files = MapSet.put(state.modified_files, file_path)

    # Check if we should trigger an immediate save (significant change)
    new_state =
      if should_trigger_save?(new_modified_files, state) do
        case do_save_session(state, generate_auto_description(state)) do
          {:ok, _file_path, updated_state} ->
            %{updated_state | modified_files: MapSet.new()}

          {:error, _reason} ->
            %{state | modified_files: new_modified_files}
        end
      else
        %{state | modified_files: new_modified_files}
      end

    {:noreply, new_state}
  end

  def handle_cast({:git_commit, commit_sha}, state) do
    new_commits = [commit_sha | state.git_commits] |> Enum.take(100)

    # Git commit is a significant change, trigger save
    case do_save_session(%{state | git_commits: new_commits}, generate_auto_description(state)) do
      {:ok, _file_path, new_state} ->
        {:noreply, %{new_state | modified_files: MapSet.new()}}

      {:error, _reason} ->
        {:noreply, %{state | git_commits: new_commits}}
    end
  end

  def handle_cast({:set_description, description}, state) do
    {:noreply, %{state | description: description}}
  end

  @impl GenServer
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

    iex> PrismaticClaude.SessionSync.handle_info(:value, %{})
    result

    iex> PrismaticClaude.SessionSync.handle_info(:value, %{})
    result

    iex> PrismaticClaude.SessionSync.handle_info(:value, %{})
    result
  """
  def handle_info(:auto_save, state) do
    new_state =
      if state.active and (MapSet.size(state.modified_files) > 0 or state.save_count == 0) do
        case do_save_session(state, generate_auto_description(state)) do
          {:ok, _file_path, updated_state} ->
            %{updated_state | modified_files: MapSet.new()}

          {:error, _reason} ->
            state
        end
      else
        state
      end

    # Schedule next auto-save
    timer_ref = schedule_auto_save(new_state.interval_ms)

    {:noreply, %{new_state | timer_ref: timer_ref}}
  end

  def handle_info(:check_git_status, state) do
    # Check for new git commits
    new_state = check_and_record_git_changes(state)

    # Schedule next check (every 5 minutes)
    Process.send_after(self(), :check_git_status, 300_000)

    {:noreply, new_state}
  end

  def handle_info(_msg, state) do
    {:noreply, state}
  end

  @impl GenServer
  @spec terminate(atom() | term(), map() | term()) :: :ok
  @doc """
  Executes terminate.

    iex> PrismaticClaude.SessionSync.terminate(arg_1, %{})
    result

    iex> PrismaticClaude.SessionSync.terminate(arg_2, %{})
    result

    iex> PrismaticClaude.SessionSync.terminate(arg_3, %{})
    result
  """
  def terminate(reason, state) do
    Logger.info("[SessionSync] Terminating session #{state.session_id}: #{inspect(reason)}")

    # Final save before shutdown
    if state.active do
      _ = do_save_session(state, "session-end-#{state.description || "auto"}")
    end

    # Release lock and cleanup
    release_session_lock(state.session_dir)
    cleanup_pid_file(state.session_dir)

    :ok
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp get_config(key, default) do
    Application.get_env(:prismatic_claude, :session_sync, [])
    |> Keyword.get(key, default)
  end

  defp generate_session_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end

  defp acquire_session_lock(session_dir) do
    lock_path = Path.join(session_dir, @lock_file)

    case File.open(lock_path, [:write, :exclusive]) do
      {:ok, file} ->
        File.write!(lock_path, "#{System.pid()}\n#{DateTime.utc_now()}")
        File.close(file)
        :ok

      {:error, :eexist} ->
        # Check if the lock is stale (older than 2 hours)
        case File.stat(lock_path) do
          {:ok, %{mtime: mtime}} ->
            lock_age = :os.system_time(:second) - :calendar.datetime_to_gregorian_seconds(mtime)

            if lock_age > 7200 do
              # Stale lock, remove and retry
              File.rm!(lock_path)
              acquire_session_lock(session_dir)
            else
              {:error, :locked}
            end

          {:error, _} ->
            {:error, :locked}
        end

      {:error, reason} ->
        Logger.error("[SessionSync] Failed to acquire lock: #{inspect(reason)}")
        {:error, :locked}
    end
  end

  defp release_session_lock(session_dir) do
    lock_path = Path.join(session_dir, @lock_file)
    File.rm(lock_path)
  end

  defp write_pid_file(session_dir) do
    pid_path = Path.join(session_dir, @pid_file)
    File.write!(pid_path, "#{System.pid()}")
  end

  defp cleanup_pid_file(session_dir) do
    pid_path = Path.join(session_dir, @pid_file)
    File.rm(pid_path)
  end

  defp schedule_auto_save(interval_ms) do
    Process.send_after(self(), :auto_save, interval_ms)
  end

  defp do_save_session(state, description) do
    unless state.active do
      {:error, :inactive_session}
    else
      # Generate session context
      context = SessionContextGenerator.generate(%{
        session_id: state.session_id,
        description: description,
        modified_files: MapSet.to_list(state.modified_files),
        git_commits: state.git_commits,
        started_at: state.started_at,
        previous_session: find_previous_session(state.session_dir)
      })

      # Generate file path
      date_str = Date.utc_today() |> Date.to_iso8601()
      slug = slugify(description)
      file_name = "#{date_str}-#{slug}-session.md"
      file_path = Path.join(state.session_dir, file_name)

      # Write the file
      case File.write(file_path, context) do
        :ok ->
          # Update LATEST_SESSION.md symlink
          update_latest_symlink(state.session_dir, file_name)

          new_state = %{state |
            last_save: DateTime.utc_now() |> DateTime.truncate(:second),
            save_count: state.save_count + 1
          }

          Logger.info("[SessionSync] Saved session to #{file_path}")

          {:ok, file_path, new_state}

        {:error, reason} ->
          Logger.error("[SessionSync] Failed to save session: #{inspect(reason)}")
          {:error, reason}
      end
    end
  end

  defp update_latest_symlink(session_dir, file_name) do
    symlink_path = Path.join(session_dir, "LATEST_SESSION.md")

    # Remove existing symlink/file if it exists
    File.rm(symlink_path)

    # Try to create symlink, fall back to copy if symlinks not supported
    case File.ln_s(file_name, symlink_path) do
      :ok ->
        :ok

      {:error, _reason} ->
        # Fall back to copying the content
        source_path = Path.join(session_dir, file_name)
        File.cp(source_path, symlink_path)
    end
  end

  defp find_previous_session(session_dir) do
    case list_session_files(session_dir, 2, false) do
      {:ok, [_current, previous | _]} ->
        Map.get(previous, :file_path)

      {:ok, _} ->
        nil

      {:error, _} ->
        nil
    end
  end

  defp list_session_files(session_dir, limit, include_compressed) do
    pattern = if include_compressed do
      "*.{md,md.gz}"
    else
      "*-session.md"
    end

    try do
      # Session context files are dynamic, user-specific, and not git-tracked
      # credo:disable-for-lines:4 Prismatic.Credo.Check.PathWildcardInLib
      files =
        Path.join(session_dir, pattern)
        |> Path.wildcard()
        |> Enum.filter(&(not String.contains?(&1, "LATEST_SESSION")))
        |> Enum.filter(&(not String.contains?(&1, "README")))
        |> Enum.map(fn path ->
          stat = File.stat!(path)
          %{
            file_path: path,
            file_name: Path.basename(path),
            size_bytes: stat.size,
            modified_at: stat.mtime |> NaiveDateTime.from_erl!() |> DateTime.from_naive!("Etc/UTC"),
            compressed: String.ends_with?(path, ".gz")
          }
        end)
        |> Enum.sort_by(& &1.modified_at, {:desc, DateTime})
        |> Enum.take(limit)

      {:ok, files}
    rescue
      e ->
        {:error, Exception.message(e)}
    end
  end

  defp do_compress_old_sessions(session_dir, days_threshold) do
    threshold_date = Date.utc_today() |> Date.add(-days_threshold)

    try do
      # Session files are dynamic and not git-tracked, Path.wildcard is appropriate here
      # credo:disable-for-lines:4 Prismatic.Credo.Check.PathWildcardInLib
      compressed_count =
        Path.join(session_dir, "*-session.md")
        |> Path.wildcard()
        |> Enum.filter(fn path ->
          # Extract date from filename (YYYY-MM-DD-*)
          case Path.basename(path) |> String.split("-") |> Enum.take(3) do
            [year, month, day | _] ->
              case Date.from_iso8601("#{year}-#{month}-#{day}") do
                {:ok, file_date} -> Date.compare(file_date, threshold_date) == :lt
                _ -> false
              end

            _ ->
              false
          end
        end)
        |> Enum.map(fn path ->
          compress_file(path)
        end)
        |> Enum.count(& &1 == :ok)

      {:ok, compressed_count}
    rescue
      e ->
        {:error, Exception.message(e)}
    end
  end

  defp compress_file(path) do
    try do
      content = File.read!(path)
      compressed = :zlib.gzip(content)
      compressed_path = path <> ".gz"
      File.write!(compressed_path, compressed)
      File.rm!(path)
      :ok
    rescue
      _ -> :error
    end
  end

  defp should_trigger_save?(modified_files, state) do
    # Trigger save if:
    # 1. More than 50 files modified
    # 2. Critical files modified (CLAUDE.md, mix.exs, etc.)
    # 3. No save in the last 10 minutes and at least 10 files modified

    count = MapSet.size(modified_files)

    critical_files = ["CLAUDE.md", "mix.exs", "config/config.exs", ".aiad/"]

    has_critical =
      Enum.any?(modified_files, fn file ->
        Enum.any?(critical_files, &String.contains?(file, &1))
      end)

    time_since_save =
      case state.last_save do
        nil -> 999_999
        dt -> DateTime.diff(DateTime.utc_now(), dt, :second)
      end

    count > 50 or has_critical or (time_since_save > 600 and count > 10)
  end

  defp check_and_record_git_changes(state) do
    case System.cmd("git", ["log", "--oneline", "-n", "5", "--format=%H"], stderr_to_stdout: true) do
      {output, 0} ->
        recent_commits =
          output
          |> String.trim()
          |> String.split("\n")
          |> Enum.filter(&(String.length(&1) > 0))

        new_commits =
          recent_commits
          |> Enum.reject(&Enum.member?(state.git_commits, &1))

        case new_commits do
          [_ | _] ->
            Logger.debug("[SessionSync] Detected #{length(new_commits)} new git commit(s)")
            %{state | git_commits: Enum.take(recent_commits ++ state.git_commits, 100)}

          [] ->
            state
        end

      _ ->
        state
    end
  end

  defp generate_auto_description(state) do
    cond do
      state.description ->
        state.description

      match?([_ | _], state.git_commits) ->
        "git-activity-#{length(state.git_commits)}-commits"

      MapSet.size(state.modified_files) > 0 ->
        "auto-sync-#{MapSet.size(state.modified_files)}-files"

      true ->
        "auto-sync"
    end
  end

  defp slugify(text) when is_binary(text) do
    text
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9\s-]/, "")
    |> String.replace(~r/\s+/, "-")
    |> String.trim("-")
    |> String.slice(0, 50)
  end

  defp slugify(_), do: "auto"
end
