defmodule AIAD.Bridge.Adapters.ClaudeCode do
  @moduledoc """
  Claude Code specific adapter for AIAD sync integration.

  Provides Claude Code-optimized sync operations:
  - Direct integration with .claude/ directory structure
  - Session context preservation during sync
  - Real-time conflict detection
  - Automatic index updates

  ## Examples

      # Sync with Claude Code
      {:ok, result} = AIAD.Bridge.Adapters.ClaudeCode.sync(
        base_path: ".",
        resolve_strategy: :auto_merge
      )

      # Watch for changes
      {:ok, watcher} = AIAD.Bridge.Adapters.ClaudeCode.watch(
        interval: :timer.seconds(5),
        auto_sync: true
      )
  """

  require Logger
  alias AIAD.Bridge.{SyncProtocol, ToolDetector}

  @behaviour AIAD.Bridge.Adapters.Behaviour

  @spec sync(opts :: keyword()) :: {:ok, term()} | {:error, term()}
  @impl true
  def sync(opts \\ []) do
    base_path = Keyword.get(opts, :base_path, ".")
    resolve_strategy = Keyword.get(opts, :resolve_strategy, :fail_on_conflict)
    dry_run = Keyword.get(opts, :dry_run, false)
    verbose = Keyword.get(opts, :verbose, false)

    # Check Claude Code availability
    case ToolDetector.check_tool(:claude_code, base_path) do
      {:ok, :available} ->
        # Perform sync
        SyncProtocol.sync(:claude_code,
          base_path: base_path,
          resolve_strategy: resolve_strategy,
          dry_run: dry_run,
          verbose: verbose,
          trigger: :manual
        )

      {:ok, status} ->
        {:error, "Claude Code not available: #{status}"}

      error ->
        error
    end
  end

  @spec watch(opts :: keyword()) :: {:ok, term()} | {:error, term()}
  @impl true
  def watch(opts \\ []) do
    interval = Keyword.get(opts, :interval, :timer.seconds(5))
    auto_sync = Keyword.get(opts, :auto_sync, true)
    callback = Keyword.get(opts, :callback)

    SyncProtocol.watch(:claude_code,
      interval: interval,
      auto_sync: auto_sync,
      callback: callback
    )
  end

  @spec export_dir() :: String.t()
  @impl true
  def export_dir, do: ".claude"

  @spec export_filename() :: String.t()
  @impl true
  def export_filename, do: "aiad-index.json"

  @spec format_version() :: String.t()
  @impl true
  def format_version, do: "1.0.0"

  @doc """
  Claude Code specific: Preserve session context during sync.

  Ensures active session context is not lost during sync operations.
  """
  @spec preserve_session_context(sync_opts :: map() | keyword()) :: map() | keyword()
  def preserve_session_context(sync_opts) do
    session_context_dir =
      Path.join([Map.get(sync_opts, :base_path) || ".", ".claude", "session-context"])

    if File.dir?(session_context_dir) do
      # Find latest session context
      latest_session = find_latest_session(session_context_dir)

      if latest_session do
        Logger.info("Preserving active session context: #{latest_session}")
        Keyword.put(sync_opts, :session_context, latest_session)
      else
        sync_opts
      end
    else
      sync_opts
    end
  end

  @doc """
  Claude Code specific: Check if sync conflicts with active development.

  Returns true if sync should be deferred due to active Claude Code session.
  """
  @spec check_active_session(base_path :: String.t()) :: boolean() | {:error, term()}
  def check_active_session(base_path \\ ".") do
    session_context_dir = Path.join([base_path, ".claude", "session-context"])

    if File.dir?(session_context_dir) do
      latest_session = find_latest_session(session_context_dir)

      if latest_session do
        session_path = Path.join(session_context_dir, latest_session)

        case File.stat(session_path) do
          {:ok, stat} ->
            age_seconds =
              DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), stat.mtime, :second)

            # Consider active if modified within last 5 minutes
            {:active, age_seconds < 300}

          _ ->
            {:active, false}
        end
      else
        {:active, false}
      end
    else
      {:active, false}
    end
  end

  # Private functions

  defp find_latest_session(session_dir) do
    case File.ls(session_dir) do
      {:ok, files} ->
        files
        |> Enum.filter(&String.ends_with?(&1, "-session.md"))
        |> Enum.sort(:desc)
        |> List.first()

      _ ->
        nil
    end
  end
end
