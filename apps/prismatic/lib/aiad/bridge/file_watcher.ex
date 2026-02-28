defmodule AIAD.Bridge.FileWatcher do
  @moduledoc """
  File system watcher for automatic AIAD synchronization.

  Monitors AIAD source files and triggers sync when changes detected.
  Uses GenServer for stateful polling with configurable intervals.
  """

  use GenServer
  require Logger

  @type watcher_state :: %{
          tool: atom(),
          interval: non_neg_integer(),
          auto_sync: boolean(),
          paths: [String.t()],
          callback: function() | nil,
          last_mtimes: %{String.t() => DateTime.t()}
        }

  # Client API

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts)
  end

  def stop(watcher_pid) do
    GenServer.stop(watcher_pid, :normal)
  end

  def check_now(watcher_pid) do
    GenServer.call(watcher_pid, :check_now, 5_000)
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    state = %{
      tool: Map.get(opts, :tool),
      interval: Map.get(opts, :interval),
      auto_sync: Map.get(opts, :auto_sync),
      paths: Map.get(opts, :paths),
      callback: Map.get(opts, :callback),
      last_mtimes: Map.get(opts, :last_mtimes)
    }

    # Schedule first check
    schedule_check(state.interval)

    Logger.info("File watcher initialized for tool: #{state.tool}")
    {:ok, state}
  end

  @impl true
  def handle_info(:check_files, state) do
    # Check for changes
    current_mtimes = get_current_mtimes(state.paths)
    changes_detected = detect_changes(state.last_mtimes, current_mtimes)

    new_state =
      if changes_detected && state.auto_sync do
        Logger.info("Changes detected, triggering sync for tool: #{state.tool}")

        case AIAD.Bridge.SyncProtocol.sync(state.tool, trigger: :file_change) do
          {:ok, result} ->
            if state.callback do
              state.callback.(result)
            end

            Logger.info("Auto-sync completed: #{inspect(result)}")

          {:error, reason} ->
            Logger.error("Auto-sync failed: #{inspect(reason)}")
        end

        %{state | last_mtimes: current_mtimes}
      else
        state
      end

    # Schedule next check
    schedule_check(state.interval)

    {:noreply, new_state}
  end

  @impl true
  def handle_call(:check_now, _from, state) do
    current_mtimes = get_current_mtimes(state.paths)
    changes_detected = detect_changes(state.last_mtimes, current_mtimes)

    {:reply, {:ok, changes_detected}, %{state | last_mtimes: current_mtimes}}
  end

  # Private functions

  defp schedule_check(interval) do
    Process.send_after(self(), :check_files, interval)
  end

  defp get_current_mtimes(paths) do
    Enum.reduce(paths, %{}, fn path, acc ->
      case get_directory_mtime(path) do
        {:ok, mtime} -> Map.put(acc, path, mtime)
        :error -> acc
      end
    end)
  end

  defp get_directory_mtime(path) do
    if File.dir?(path) do
      # Get max mtime of all tracked files in directory using GitTrees O(1) lookup
      {:ok, relative_files} = PrismaticCore.GitTrees.list_files(path)
      files = Enum.map(relative_files, &Path.join(path, &1))

      # Filter for monitored file types
      monitored_files =
        Enum.filter(files, fn file ->
          ext = Path.extname(file)
          ext in [".md", ".yaml", ".toml", ".json"]
        end)

      max_mtime =
        Enum.reduce(monitored_files, nil, fn file, acc ->
          case File.stat(file) do
            {:ok, stat} ->
              if is_nil(acc) || DateTime.compare(stat.mtime, acc) == :gt do
                stat.mtime
              else
                acc
              end

            _ ->
              acc
          end
        end)

      if max_mtime, do: {:ok, max_mtime}, else: :error
    else
      case File.stat(path) do
        {:ok, stat} -> {:ok, stat.mtime}
        _ -> :error
      end
    end
  end

  defp detect_changes(old_mtimes, new_mtimes) do
    Enum.any?(new_mtimes, fn {path, new_mtime} ->
      case Map.get(old_mtimes, path) do
        nil -> true
        old_mtime -> DateTime.compare(new_mtime, old_mtime) == :gt
      end
    end)
  end
end
