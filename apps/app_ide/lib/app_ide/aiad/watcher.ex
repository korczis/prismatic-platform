defmodule AppIde.AIAD.Watcher do
  @moduledoc """
  File system watcher for AIAD and Claude ecosystem files.

  Monitors `.aiad/` and `.claude/` directories for changes and triggers
  hot-reload of the AIAD Registry when files are created, modified, or
  deleted. Uses polling-based file monitoring to avoid external dependencies.

  ## Monitored Directories

  - `.aiad/agents/` - Agent definitions
  - `.aiad/commands/` - Command definitions
  - `.aiad/policies/` - Policy definitions
  - `.aiad/pipelines/` - Pipeline definitions
  - `.aiad/patterns/` - Pattern definitions
  - `.claude/workflows/` - Workflow definitions
  - `.claude/protocols/` - Protocol definitions
  - `.claude/session-context/` - Session context files
  - `.claude/quality-dna/` - Quality DNA state

  ## Architecture

  Uses periodic polling with file modification time tracking. When a change
  is detected, the affected resource is rescanned and the Registry is updated.
  Debounces rapid changes to avoid redundant rescans.
  """

  use GenServer

  require Logger

  @watched_dirs [
    ".aiad/agents",
    ".aiad/commands",
    ".aiad/policies",
    ".aiad/pipelines",
    ".aiad/patterns",
    ".claude/workflows",
    ".claude/protocols",
    ".claude/session-context",
    ".claude/quality-dna"
  ]

  @poll_interval_ms 5_000
  @debounce_ms 1_000

  # -------------------------------------------------------------------------
  # Client API
  # -------------------------------------------------------------------------

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Returns the current watcher status.
  """
  @spec status() :: map()
  def status do
    GenServer.call(__MODULE__, :status, 15_000)
  end

  @doc """
  Forces an immediate check for changes.
  """
  @spec check_now() :: :ok
  def check_now do
    GenServer.cast(__MODULE__, :check_now)
  end

  # -------------------------------------------------------------------------
  # Server callbacks
  # -------------------------------------------------------------------------

  @impl true
  @spec init(keyword()) :: {:ok, map()}
  def init(opts) do
    project_root = Keyword.get(opts, :project_root, default_project_root())

    state = %{
      project_root: project_root,
      file_mtimes: %{},
      last_check: nil,
      changes_detected: 0,
      debounce_timer: nil,
      pending_changes: []
    }

    Logger.info("[AppIde.AIAD.Watcher] Watching #{project_root} for AIAD/Claude changes")
    {:ok, state, {:continue, :initial_scan}}
  end

  @impl true
  def handle_continue(:initial_scan, state) do
    # Build initial snapshot of file modification times
    state = build_mtime_snapshot(state)

    # Schedule first poll
    schedule_poll()

    {:noreply, state}
  end

  @impl true
  def handle_call(:status, _from, state) do
    status = %{
      project_root: state.project_root,
      watched_dirs: @watched_dirs,
      tracked_files: map_size(state.file_mtimes),
      changes_detected: state.changes_detected,
      last_check: state.last_check,
      poll_interval_ms: @poll_interval_ms
    }

    {:reply, status, state}
  end

  @impl true
  def handle_cast(:check_now, state) do
    state = check_for_changes(state)
    {:noreply, state}
  end

  @impl true
  def handle_info(:poll, state) do
    state = check_for_changes(state)
    schedule_poll()
    {:noreply, state}
  end

  @impl true
  def handle_info(:flush_changes, state) do
    if state.pending_changes != [] do
      Enum.each(state.pending_changes, fn file_path ->
        AppIde.AIAD.Registry.rescan_file(file_path)
      end)

      # Also update quality DNA if it changed
      quality_dna_changed =
        Enum.any?(state.pending_changes, &String.contains?(&1, "quality-dna"))

      if quality_dna_changed do
        AppIde.AIAD.QualityDNA.reload()
      end
    end

    {:noreply, %{state | pending_changes: [], debounce_timer: nil}}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # -------------------------------------------------------------------------
  # Private functions
  # -------------------------------------------------------------------------

  defp check_for_changes(state) do
    current_mtimes = scan_file_mtimes(state.project_root)

    # Detect new or modified files
    changed =
      Enum.filter(current_mtimes, fn {path, mtime} ->
        case Map.get(state.file_mtimes, path) do
          nil -> true
          old_mtime -> mtime != old_mtime
        end
      end)
      |> Enum.map(fn {path, _mtime} -> path end)

    # Detect deleted files
    deleted =
      state.file_mtimes
      |> Map.keys()
      |> Enum.reject(&Map.has_key?(current_mtimes, &1))

    all_changes = changed ++ deleted

    state =
      if all_changes != [] do
        changed_names =
          all_changes
          |> Enum.take(5)
          |> Enum.map(&Path.basename/1)
          |> Enum.join(", ")

        Logger.debug(
          "[AppIde.AIAD.Watcher] Detected #{length(all_changes)} change(s): #{changed_names}"
        )

        # Debounce: cancel existing timer, schedule new one
        if state.debounce_timer do
          Process.cancel_timer(state.debounce_timer)
        end

        timer = Process.send_after(self(), :flush_changes, @debounce_ms)

        %{
          state
          | file_mtimes: current_mtimes,
            changes_detected: state.changes_detected + length(all_changes),
            debounce_timer: timer,
            pending_changes: Enum.uniq(state.pending_changes ++ all_changes),
            last_check: DateTime.utc_now()
        }
      else
        %{state | file_mtimes: current_mtimes, last_check: DateTime.utc_now()}
      end

    state
  end

  defp build_mtime_snapshot(state) do
    mtimes = scan_file_mtimes(state.project_root)
    %{state | file_mtimes: mtimes}
  end

  defp scan_file_mtimes(project_root) do
    @watched_dirs
    |> Enum.flat_map(fn dir ->
      full_dir = Path.join(project_root, dir)

      if File.dir?(full_dir) do
        full_dir
        |> Path.join("*.md")
        |> Path.wildcard()
        |> Enum.concat(
          full_dir
          |> Path.join("*.json")
          |> Path.wildcard()
        )
      else
        []
      end
    end)
    |> Enum.map(fn path ->
      case File.stat(path) do
        {:ok, %{mtime: mtime}} -> {path, mtime}
        _ -> nil
      end
    end)
    |> Enum.reject(&is_nil/1)
    |> Map.new()
  end

  defp schedule_poll do
    Process.send_after(self(), :poll, @poll_interval_ms)
  end

  defp default_project_root do
    Application.get_env(:app_ide, :aiad_project_root, File.cwd!())
  end
end
