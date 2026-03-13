defmodule PrismaticStats.FileWatcher do
  @moduledoc """
  File system watcher for automatic statistics cache invalidation.

  Monitors critical directories and invalidates statistics cache when
  platform files change, ensuring real-time accuracy.

  ## NMND/NWB Compliance
  - Automatic cache invalidation on file changes
  - Real-time accuracy without manual refresh
  - Permanent monitoring solution

  ## Monitored Directories
  - .aiad/agents/ - AIAD agent changes
  - apps/ - Application additions/removals
  - lib/mix/tasks/ - Mix task changes
  - sites/promo/content/glossary/ - Content changes
  """

  use GenServer
  require Logger

  @watched_directories [
    ".aiad/agents/",
    "apps/",
    "lib/mix/tasks/",
    "sites/promo/content/glossary/",
    ".aiad/commands/"
  ]

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def init(_opts) do
    project_root = Application.get_env(:prismatic_stats, :project_root, File.cwd!())

    # Create full paths for watched directories
    watched_paths = Enum.map(@watched_directories, fn dir ->
      Path.join(project_root, dir)
    end)

    # Filter to existing directories only
    existing_paths = Enum.filter(watched_paths, &File.dir?/1)

    if Enum.empty?(existing_paths) do
      Logger.warning("No watched directories found, file watching disabled")
      {:ok, %{watcher: nil, paths: []}}
    else
      case FileSystem.start_link(dirs: existing_paths) do
        {:ok, watcher} ->
          FileSystem.subscribe(watcher)
          Logger.info("File watcher started monitoring: #{inspect(existing_paths)}")
          {:ok, %{watcher: watcher, paths: existing_paths}}

        {:error, reason} ->
          Logger.error("Failed to start file watcher: #{inspect(reason)}")
          {:ok, %{watcher: nil, paths: []}}
      end
    end
  end

  def handle_info({:file_event, watcher, {path, events}}, %{watcher: watcher} = state) do
    if should_invalidate_cache?(path, events) do
      Logger.debug("File change detected: #{path}, events: #{inspect(events)}")
      PrismaticStats.Registry.invalidate_cache()
    end

    {:noreply, state}
  end

  def handle_info({:file_event, _other_watcher, _event}, state) do
    # Ignore events from other watchers
    {:noreply, state}
  end

  def handle_info(msg, state) do
    Logger.debug("Unexpected message in FileWatcher: #{inspect(msg)}")
    {:noreply, state}
  end

  ## Private Functions

  defp should_invalidate_cache?(path, events) do
    # Only invalidate for specific file types and events
    relevant_extension? = Path.extname(path) in [".ex", ".exs", ".md", ".toml"]
    relevant_event? = Enum.any?(events, &(&1 in [:created, :modified, :deleted, :renamed]))

    relevant_extension? and relevant_event?
  end

  @doc """
  Get current monitoring status.
  """
  def get_status do
    case GenServer.call(__MODULE__, :get_status) do
      {:ok, status} -> status
      error -> error
    end
  end

  def handle_call(:get_status, _from, state) do
    status = %{
      watcher_active: not is_nil(state.watcher),
      watched_paths: state.paths,
      watcher_pid: state.watcher
    }

    {:reply, {:ok, status}, state}
  end

  @doc """
  Manually trigger cache invalidation.
  Useful for testing or forced refresh.
  """
  def force_invalidate do
    GenServer.cast(__MODULE__, :force_invalidate)
  end

  def handle_cast(:force_invalidate, state) do
    Logger.info("Manually triggered cache invalidation")
    PrismaticStats.Registry.invalidate_cache()
    {:noreply, state}
  end

  def terminate(reason, %{watcher: watcher} = _state) when not is_nil(watcher) do
    Logger.info("FileWatcher terminating: #{inspect(reason)}")
    GenServer.stop(watcher, :normal, 5_000)
  rescue
    _ -> :ok
    :ok
  end

  def terminate(reason, _state) do
    Logger.info("FileWatcher terminating (no watcher): #{inspect(reason)}")
    :ok
  end
end