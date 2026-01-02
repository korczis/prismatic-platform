defmodule Mix.Tasks.Session.Sync do
  @moduledoc """
  Auto-Session Context Sync Mix Task.

  Manages the automatic session context synchronization daemon that:
  - Auto-saves session context every 30 minutes during active work
  - Detects significant changes (file modifications, git commits) and triggers saves
  - Manages LATEST_SESSION.md symlink automatically
  - Prevents collisions between parallel Claude sessions
  - Compresses old sessions (>7 days) automatically

  ## Usage

      # Start auto-sync daemon
      mix session.sync start

      # Start with custom description
      mix session.sync start --description "Feature implementation"

      # Stop daemon
      mix session.sync stop

      # Show sync status
      mix session.sync status

      # Force immediate save
      mix session.sync save
      mix session.sync save --description "Checkpoint before refactor"

      # List recent sessions
      mix session.sync list
      mix session.sync list --limit 20 --include-compressed

      # Compress old sessions manually
      mix session.sync compress

      # Show help
      mix session.sync --help

  ## Configuration

      # config/config.exs
      config :prismatic_claude, :session_sync,
        interval_ms: 1_800_000,        # 30 minutes
        session_dir: ".claude/session-context",
        compress_after_days: 7,
        enable_git_monitoring: true

  ## Exit Codes

  - 0: Success
  - 1: Error or daemon not running

  """

  use Mix.Task

  @shortdoc "Auto-Session Context Sync management"

  @requirements ["app.config"]

  @valid_commands ~w[start stop status save list compress]

  @impl Mix.Task
  @spec run(list()) :: term()
  @doc """
  Executes run.

    iex> Mix.Tasks.Session.Sync.run(arg_1)
    result

    iex> Mix.Tasks.Session.Sync.run(arg_2)
    result

    iex> Mix.Tasks.Session.Sync.run(arg_3)
    result
  """
  def run(args) do
    {opts, rest, _invalid} =
      OptionParser.parse(args,
        strict: [
          description: :string,
          limit: :integer,
          include_compressed: :boolean,
          interval: :integer,
          help: :boolean,
          verbose: :boolean
        ],
        aliases: [
          d: :description,
          l: :limit,
          c: :include_compressed,
          i: :interval,
          h: :help,
          v: :verbose
        ]
      )

    if Keyword.get(opts, :help) do
      Mix.shell().info(@moduledoc)
      System.halt(0)
    end

    command = parse_command(rest)

    # Ensure application is started for most commands
    unless command in ["start"] do
      Application.ensure_all_started(:prismatic_claude)
    end

    result =
      case command do
        "start" -> run_start(opts)
        "stop" -> run_stop(opts)
        "status" -> run_status(opts)
        "save" -> run_save(opts)
        "list" -> run_list(opts)
        "compress" -> run_compress(opts)
      end

    case result do
      :ok -> System.halt(0)
      {:error, _} -> System.halt(1)
    end
  end

  # ============================================================================
  # Command Handlers
  # ============================================================================

  defp run_start(opts) do
    Mix.shell().info("")
    Mix.shell().info("============================================================")
    Mix.shell().info("SESSION SYNC - STARTING")
    Mix.shell().info("============================================================")
    Mix.shell().info("")

    # Ensure the application is started
    Application.ensure_all_started(:prismatic_claude)

    start_opts = [
      description: Keyword.get(opts, :description),
      interval_ms: Keyword.get(opts, :interval, 1_800_000)
    ]

    case PrismaticClaude.SessionSync.start_link(start_opts) do
      {:ok, _pid} ->
        Mix.shell().info("  Status: STARTED")
        Mix.shell().info("  Auto-save interval: #{div(Keyword.get(start_opts, :interval_ms, 0), 60_000)} minutes")
        Mix.shell().info("  Session directory: .claude/session-context/")

        if Keyword.get(start_opts, :description) do
          Mix.shell().info("  Description: #{Keyword.get(start_opts, :description)}")
        end

        Mix.shell().info("")
        Mix.shell().info("  The daemon is now running in the background.")
        Mix.shell().info("  Use 'mix session.sync status' to check status.")
        Mix.shell().info("  Use 'mix session.sync stop' to stop the daemon.")
        Mix.shell().info("")

        # Keep the process running
        receive do
          :stop -> :ok
        end

      {:error, {:already_started, _pid}} ->
        Mix.shell().info("  Status: ALREADY RUNNING")
        Mix.shell().info("")
        run_status(opts)
        :ok

      {:error, reason} ->
        Mix.shell().error("  Failed to start: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp run_stop(_opts) do
    Mix.shell().info("")
    Mix.shell().info("============================================================")
    Mix.shell().info("SESSION SYNC - STOPPING")
    Mix.shell().info("============================================================")
    Mix.shell().info("")

    case Process.whereis(PrismaticClaude.SessionSync) do
      nil ->
        Mix.shell().info("  Status: NOT RUNNING")
        Mix.shell().info("")
        :ok

      _pid ->
        case PrismaticClaude.SessionSync.stop() do
          :ok ->
            Mix.shell().info("  Status: STOPPED")
            Mix.shell().info("  Final session context saved.")
            Mix.shell().info("")
            :ok

          {:error, reason} ->
            Mix.shell().error("  Failed to stop: #{inspect(reason)}")
            {:error, reason}
        end
    end
  end

  defp run_status(opts) do
    verbose = Keyword.get(opts, :verbose, false)

    Mix.shell().info("")
    Mix.shell().info("============================================================")
    Mix.shell().info("SESSION SYNC - STATUS")
    Mix.shell().info("============================================================")
    Mix.shell().info("")

    case Process.whereis(PrismaticClaude.SessionSync) do
      nil ->
        Mix.shell().info("  Daemon Status: NOT RUNNING")
        Mix.shell().info("")
        Mix.shell().info("  Start with: mix session.sync start")
        Mix.shell().info("")
        :ok

      _pid ->
        status = PrismaticClaude.SessionSync.status()

        Mix.shell().info("  Daemon Status: RUNNING")
        Mix.shell().info("")
        Mix.shell().info("  Session ID: #{status.session_id}")
        Mix.shell().info("  Active: #{status.active}")
        Mix.shell().info("  Save Count: #{status.save_count}")
        Mix.shell().info("  Modified Files: #{status.modified_files_count}")
        Mix.shell().info("  Git Commits: #{status.git_commits_count}")
        Mix.shell().info("  Uptime: #{format_duration(status.uptime_seconds)}")

        if status.last_save do
          Mix.shell().info("  Last Save: #{format_datetime(status.last_save)}")
        else
          Mix.shell().info("  Last Save: Never")
        end

        if status.next_auto_save do
          Mix.shell().info("  Next Auto-Save: #{format_datetime(status.next_auto_save)}")
        end

        if verbose do
          Mix.shell().info("")
          Mix.shell().info("  Session Directory: #{status.session_dir}")

          if status.description do
            Mix.shell().info("  Description: #{status.description}")
          end
        end

        Mix.shell().info("")
        :ok
    end
  end

  defp run_save(opts) do
    description = Keyword.get(opts, :description)

    Mix.shell().info("")
    Mix.shell().info("============================================================")
    Mix.shell().info("SESSION SYNC - FORCE SAVE")
    Mix.shell().info("============================================================")
    Mix.shell().info("")

    case Process.whereis(PrismaticClaude.SessionSync) do
      nil ->
        Mix.shell().error("  Daemon not running. Start with: mix session.sync start")
        {:error, :not_running}

      _pid ->
        case PrismaticClaude.SessionSync.force_save(description) do
          {:ok, file_path} ->
            Mix.shell().info("  Status: SAVED")
            Mix.shell().info("  File: #{file_path}")
            Mix.shell().info("")
            :ok

          {:error, reason} ->
            Mix.shell().error("  Failed to save: #{inspect(reason)}")
            {:error, reason}
        end
    end
  end

  defp run_list(opts) do
    limit = Keyword.get(opts, :limit, 10)
    include_compressed = Keyword.get(opts, :include_compressed, false)

    Mix.shell().info("")
    Mix.shell().info("============================================================")
    Mix.shell().info("SESSION SYNC - RECENT SESSIONS")
    Mix.shell().info("============================================================")
    Mix.shell().info("")

    # Try to use the daemon if running, otherwise scan directly
    result =
      case Process.whereis(PrismaticClaude.SessionSync) do
        nil ->
          list_sessions_directly(limit, include_compressed)

        _pid ->
          PrismaticClaude.SessionSync.list_sessions(limit: limit, include_compressed: include_compressed)
      end

    case result do
      {:ok, []} ->
        Mix.shell().info("  No session files found.")
        Mix.shell().info("")
        :ok

      {:ok, sessions} ->
        Mix.shell().info("  Found #{length(sessions)} session(s):")
        Mix.shell().info("")

        Enum.each(sessions, fn session ->
          compressed_flag = if session.compressed, do: " [compressed]", else: ""
          size = format_size(session.size_bytes)
          date = format_datetime(session.modified_at)

          Mix.shell().info("  - #{session.file_name}#{compressed_flag}")
          Mix.shell().info("    Size: #{size} | Modified: #{date}")
        end)

        Mix.shell().info("")
        :ok

      {:error, reason} ->
        Mix.shell().error("  Failed to list sessions: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp run_compress(_opts) do
    Mix.shell().info("")
    Mix.shell().info("============================================================")
    Mix.shell().info("SESSION SYNC - COMPRESS OLD SESSIONS")
    Mix.shell().info("============================================================")
    Mix.shell().info("")

    result =
      case Process.whereis(PrismaticClaude.SessionSync) do
        nil ->
          compress_sessions_directly()

        _pid ->
          PrismaticClaude.SessionSync.compress_old_sessions()
      end

    case result do
      {:ok, 0} ->
        Mix.shell().info("  No sessions needed compression.")
        Mix.shell().info("")
        :ok

      {:ok, count} ->
        Mix.shell().info("  Compressed #{count} session(s).")
        Mix.shell().info("")
        :ok

      {:error, reason} ->
        Mix.shell().error("  Failed to compress: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp parse_command(args) do
    case args do
      [cmd | _] when cmd in @valid_commands ->
        cmd

      [invalid | _] ->
        Mix.shell().error("Invalid command: #{invalid}")
        Mix.shell().info("Valid commands: #{Enum.join(@valid_commands, ", ")}")
        System.halt(1)

      [] ->
        "status"
    end
  end

  defp list_sessions_directly(limit, include_compressed) do
    session_dir = Path.join(File.cwd!(), ".claude/session-context")

    pattern =
      if include_compressed do
        "*.{md,md.gz}"
      else
        "*-session.md"
      end

    try do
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
            modified_at:
              stat.mtime |> NaiveDateTime.from_erl!() |> DateTime.from_naive!("Etc/UTC"),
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

  defp compress_sessions_directly do
    session_dir = Path.join(File.cwd!(), ".claude/session-context")
    threshold_date = Date.utc_today() |> Date.add(-7)

    try do
      compressed_count =
        Path.join(session_dir, "*-session.md")
        |> Path.wildcard()
        |> Enum.filter(fn path ->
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
        end)
        |> Enum.count(&(&1 == :ok))

      {:ok, compressed_count}
    rescue
      e ->
        {:error, Exception.message(e)}
    end
  end

  defp format_datetime(dt) when is_struct(dt, DateTime) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S UTC")
  end

  defp format_datetime(_), do: "Unknown"

  defp format_duration(seconds) when is_integer(seconds) do
    hours = div(seconds, 3600)
    minutes = div(rem(seconds, 3600), 60)
    secs = rem(seconds, 60)

    cond do
      hours > 0 -> "#{hours}h #{minutes}m #{secs}s"
      minutes > 0 -> "#{minutes}m #{secs}s"
      true -> "#{secs}s"
    end
  end

  defp format_duration(_), do: "Unknown"

  defp format_size(bytes) when is_integer(bytes) do
    cond do
      bytes >= 1_048_576 -> "#{Float.round(bytes / 1_048_576, 1)} MB"
      bytes >= 1024 -> "#{Float.round(bytes / 1024, 1)} KB"
      true -> "#{bytes} B"
    end
  end

  defp format_size(_), do: "Unknown"
end
