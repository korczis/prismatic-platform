defmodule AIAD.Bridge.SyncProtocol do
  @moduledoc """
  Standard synchronization protocol for cross-tool AIAD integration.

  Provides tool-agnostic interface for bidirectional sync operations:
  - Event-driven sync triggers (file changes, commands, timers)
  - Unified sync interface for all tools
  - Conflict resolution coordination
  - Progress monitoring

  ## Sync Protocol Flow

      User Action (file edit, command, timer) →
      Event Trigger →
      SyncProtocol.sync/2 →
      Tool-Specific Adapter →
      AIAD.Bridge.Sync.sync/1 (core sync engine) →
      Write-back / Conflict Resolution →
      Tool Index Update →
      Broadcast Completion Event

  ## Examples

      # Sync Claude Code with auto-resolve
      {:ok, result} = AIAD.Bridge.SyncProtocol.sync(:claude_code,
        trigger: :manual,
        resolve_strategy: :auto_merge
      )

      # Watch for file changes and auto-sync
      {:ok, watcher_pid} = AIAD.Bridge.SyncProtocol.watch(:zed,
        interval: :timer.seconds(5),
        auto_sync: true
      )

      # Broadcast sync event
      :ok = AIAD.Bridge.SyncProtocol.broadcast_event(%{
        type: :sync_complete,
        tool: :claude_code,
        changes: 5
      })
  """

  require Logger
  alias AIAD.Bridge.{ConflictResolver, Sync, ToolDetector}

  @type sync_trigger :: :manual | :file_change | :timer | :command
  @type sync_result :: %{
          tool: ToolDetector.tool_name(),
          status: :success | :failed | :conflict,
          changes: non_neg_integer(),
          conflicts: [map()],
          duration_ms: non_neg_integer()
        }

  @doc """
  Synchronize AIAD with a specific tool.

  ## Options

  - `:trigger` - Sync trigger type (default: :manual)
  - `:resolve_strategy` - Conflict resolution strategy (default: :fail_on_conflict)
  - `:auto_resolve` - Automatically resolve conflicts (default: false)
  - `:dry_run` - Preview changes without applying (default: false)
  - `:verbose` - Detailed logging (default: false)
  - `:base_path` - AIAD base directory (default: ".")

  ## Returns

  - `{:ok, result}` - Sync successful
  - `{:error, reason}` - Sync failed
  """
  @spec sync(ToolDetector.tool_name(), keyword()) :: {:ok, sync_result()} | {:error, term()}
  def sync(tool, opts \\ []) do
    trigger = Keyword.get(opts, :trigger, :manual)
    _resolve_strategy = Keyword.get(opts, :resolve_strategy, :fail_on_conflict)
    auto_resolve = Keyword.get(opts, :auto_resolve, false)
    dry_run = Keyword.get(opts, :dry_run, false)
    verbose = Keyword.get(opts, :verbose, false)
    base_path = Keyword.get(opts, :base_path, ".")

    start_time = System.monotonic_time(:millisecond)

    if verbose do
      Logger.info("Starting sync for tool: #{tool}, trigger: #{trigger}")
    end

    with {:ok, :available} <- ToolDetector.check_tool(tool, base_path),
         {:ok, tool_config} <- ToolDetector.get_tool_config(tool, base_path),
         {:ok, sync_opts} <- build_sync_options(tool, tool_config, opts),
         {:ok, core_result} <- Sync.sync(sync_opts) do
      duration_ms = System.monotonic_time(:millisecond) - start_time

      # Check for conflicts
      conflicts =
        case Map.get(core_result, :conflicts) do
          nil -> []
          conflicts -> conflicts
        end

      status =
        cond do
          not Enum.empty?(conflicts) && !auto_resolve -> :conflict
          Map.get(core_result, :error) -> :failed
          true -> :success
        end

      result = %{
        tool: tool,
        status: status,
        changes: core_result.changes.added + core_result.changes.modified,
        conflicts: conflicts,
        duration_ms: duration_ms,
        trigger: trigger,
        dry_run: dry_run,
        sync_id: Map.get(core_result, :sync_id)
      }

      # Broadcast completion event
      unless dry_run do
        broadcast_event(%{
          type: :sync_complete,
          tool: tool,
          result: result
        })
      end

      if verbose do
        Logger.info("Sync completed: #{inspect(result)}")
      end

      {:ok, result}
    else
      {:ok, :not_found} ->
        {:error, "Tool #{tool} not found or not configured"}

      {:ok, :misconfigured} ->
        {:error, "Tool #{tool} is misconfigured"}

      {:error, reason} ->
        Logger.error("Sync failed for tool #{tool}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Watch for file changes and trigger automatic sync.

  Starts a background process that monitors AIAD source files and
  automatically syncs when changes are detected.

  ## Options

  - `:interval` - Check interval in milliseconds (default: 5000)
  - `:auto_sync` - Auto-sync on change detection (default: true)
  - `:paths` - Paths to watch (default: [".aiad/agents", ".aiad/commands", ".aiad/pipelines"])
  - `:callback` - Callback function on sync complete (default: nil)

  ## Returns

  - `{:ok, watcher_pid}` - Watcher process started
  - `{:error, reason}` - Failed to start watcher
  """
  @spec watch(ToolDetector.tool_name(), keyword()) :: {:ok, pid()} | {:error, term()}
  def watch(tool, opts \\ []) do
    interval = Keyword.get(opts, :interval, :timer.seconds(5))
    auto_sync = Keyword.get(opts, :auto_sync, true)
    paths = Keyword.get(opts, :paths, [".aiad/agents", ".aiad/commands", ".aiad/pipelines"])
    callback = Keyword.get(opts, :callback)

    watcher_opts = %{
      tool: tool,
      interval: interval,
      auto_sync: auto_sync,
      paths: paths,
      callback: callback,
      last_mtimes: get_current_mtimes(paths)
    }

    case AIAD.Bridge.FileWatcher.start_link(watcher_opts) do
      {:ok, pid} ->
        Logger.info("Started file watcher for tool: #{tool}")
        {:ok, pid}

      error ->
        Logger.error("Failed to start file watcher: #{inspect(error)}")
        error
    end
  end

  @doc """
  Resolve conflicts interactively or automatically.

  Coordinates with ConflictResolver to handle detected conflicts.
  """
  @spec resolve_conflicts([map()], keyword()) :: {:ok, [map()]} | {:error, term()}
  def resolve_conflicts(conflicts, opts \\ []) do
    strategy = Keyword.get(opts, :strategy, :interactive)
    dry_run = Keyword.get(opts, :dry_run, false)
    verbose = Keyword.get(opts, :verbose, false)

    ConflictResolver.resolve_conflicts(conflicts,
      strategy: strategy,
      dry_run: dry_run,
      verbose: verbose
    )
  end

  @doc """
  Broadcast sync event to all subscribers.

  Events are published via Phoenix.PubSub for cross-tool coordination.
  """
  @spec broadcast_event(map()) :: :ok
  def broadcast_event(event) do
    topic = "aiad:sync:events"

    case Process.whereis(PrismaticWeb.PubSub) do
      nil ->
        # PubSub not available, log event
        Logger.debug("PubSub not available, skipping event broadcast: #{inspect(event)}")
        :ok

      _pid ->
        Phoenix.PubSub.broadcast(PrismaticWeb.PubSub, topic, event)
        :ok
    end
  end

  @doc """
  Subscribe to sync events for a specific tool or all tools.

  ## Examples

      # Subscribe to all sync events
      :ok = AIAD.Bridge.SyncProtocol.subscribe()

      # Subscribe to events for specific tool
      :ok = AIAD.Bridge.SyncProtocol.subscribe(:claude_code)
  """
  @spec subscribe(ToolDetector.tool_name() | :all) :: :ok
  def subscribe(tool \\ :all) do
    topic =
      case tool do
        :all -> "aiad:sync:events"
        tool_name -> "aiad:sync:events:#{tool_name}"
      end

    case Process.whereis(PrismaticWeb.PubSub) do
      nil ->
        Logger.warning("PubSub not available, cannot subscribe")
        :ok

      _pid ->
        Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, topic)
        :ok
    end
  end

  # Private functions

  defp build_sync_options(tool, tool_config, user_opts) do
    # Get target path from tool configuration
    target_path =
      case get_in(tool_config, ["export", "file"]) do
        nil -> get_default_target_path(tool)
        path -> path
      end

    base_opts = [
      from: :aiad,
      to: target_path,
      strategy: :aiad_wins,
      dry_run: Keyword.get(user_opts, :dry_run, false),
      backup: Keyword.get(user_opts, :backup, true),
      validate_first: Keyword.get(user_opts, :validate, true),
      save_history: Keyword.get(user_opts, :save_history, true),
      base_path: Keyword.get(user_opts, :base_path, ".")
    ]

    {:ok, base_opts}
  end

  defp get_default_target_path(:claude_code), do: ".claude/aiad-index.json"
  defp get_default_target_path(:zed), do: ".zed/aiad-index.json"
  defp get_default_target_path(:aide), do: ".aide/aiad-index.json"
  defp get_default_target_path(:generic), do: ".aiad/export.json"

  defp get_current_mtimes(paths) do
    Enum.reduce(paths, %{}, fn path, acc ->
      if File.exists?(path) do
        stat = File.stat!(path)
        Map.put(acc, path, stat.mtime)
      else
        acc
      end
    end)
  end
end
