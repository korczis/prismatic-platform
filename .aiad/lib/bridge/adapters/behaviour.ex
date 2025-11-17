defmodule AIAD.Bridge.Adapters.Behaviour do
  @moduledoc """
  Behaviour definition for tool-specific AIAD adapters.

  All adapters must implement this behaviour to ensure consistent
  interface across different AI development tools.
  """

  @doc """
  Synchronize AIAD with the tool.

  ## Options

  - `:base_path` - AIAD base directory (default: ".")
  - `:resolve_strategy` - Conflict resolution strategy (default: :fail_on_conflict)
  - `:dry_run` - Preview without applying (default: false)
  - `:verbose` - Detailed logging (default: false)

  ## Returns

  - `{:ok, sync_result}` - Sync successful
  - `{:error, reason}` - Sync failed
  """
  @callback sync(opts :: keyword()) :: {:ok, map()} | {:error, term()}

  @doc """
  Watch for file changes and auto-sync.

  ## Options

  - `:interval` - Check interval in ms (default: 5000)
  - `:auto_sync` - Auto-sync on change (default: true)
  - `:callback` - Callback on sync (default: nil)

  ## Returns

  - `{:ok, watcher_pid}` - Watcher started
  - `{:error, reason}` - Failed to start
  """
  @callback watch(opts :: keyword()) :: {:ok, pid()} | {:error, term()}

  @doc """
  Get the export directory for this adapter.

  Examples: ".claude", ".zed", ".aide"
  """
  @callback export_dir() :: String.t()

  @doc """
  Get the export filename for this adapter.

  Examples: "aiad-index.json", "settings.json"
  """
  @callback export_filename() :: String.t()

  @doc """
  Get the format version supported by this adapter.

  Uses semantic versioning (e.g., "1.0.0").
  """
  @callback format_version() :: String.t()
end
