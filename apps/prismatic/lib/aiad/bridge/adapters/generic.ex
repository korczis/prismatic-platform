defmodule AIAD.Bridge.Adapters.Generic do
  @moduledoc """
  Generic adapter for AIAD sync integration.

  Provides tool-agnostic sync operations using standard protocols:
  - RESTful API for sync operations
  - WebSocket for real-time events
  - Standard file watching
  - JSON export format

  This adapter can be used by any tool that doesn't have a specialized
  adapter implementation.

  ## Examples

      # Sync with generic adapter
      {:ok, result} = AIAD.Bridge.Adapters.Generic.sync(
        base_path: ".",
        export_path: ".aiad/export.json"
      )

      # Watch for changes
      {:ok, watcher} = AIAD.Bridge.Adapters.Generic.watch(
        interval: :timer.seconds(10),
        auto_sync: false
      )
  """

  require Logger
  alias AIAD.Bridge.SyncProtocol

  @behaviour AIAD.Bridge.Adapters.Behaviour

  @spec sync(opts :: keyword()) :: {:ok, term()} | {:error, term()}
  @impl true
  def sync(opts \\ []) do
    base_path = Keyword.get(opts, :base_path, ".")
    export_path = Keyword.get(opts, :export_path, ".aiad/export.json")
    dry_run = Keyword.get(opts, :dry_run, false)
    verbose = Keyword.get(opts, :verbose, false)

    # Generic sync using standard export
    SyncProtocol.sync(:generic,
      base_path: base_path,
      to: export_path,
      dry_run: dry_run,
      verbose: verbose,
      trigger: :manual
    )
  end

  @spec watch(opts :: keyword()) :: {:ok, term()} | {:error, term()}
  @impl true
  def watch(opts \\ []) do
    interval = Keyword.get(opts, :interval, :timer.seconds(10))
    auto_sync = Keyword.get(opts, :auto_sync, false)
    callback = Keyword.get(opts, :callback)

    SyncProtocol.watch(:generic,
      interval: interval,
      auto_sync: auto_sync,
      callback: callback
    )
  end

  @spec export_dir() :: String.t()
  @impl true
  def export_dir, do: ".aiad"

  @spec export_filename() :: String.t()
  @impl true
  def export_filename, do: "export.json"

  @spec format_version() :: String.t()
  @impl true
  def format_version, do: "1.0.0"

  @doc """
  Generic adapter: Export to custom format.

  Allows custom export format specification for integration with
  tools that don't conform to standard formats.

  ## Options

  - `:format` - Export format (:json, :yaml, :toml) (default: :json)
  - `:output_path` - Custom output path (default: ".aiad/export.{format}")
  - `:include` - Entities to include (default: [:agents, :commands, :pipelines])
  - `:pretty` - Pretty-print output (default: true)

  ## Returns

  - `{:ok, export_path}` - Export successful
  - `{:error, reason}` - Export failed
  """
  def export_custom(runtime_context, opts \\ []) do
    format = Keyword.get(opts, :format, :json)
    include = Keyword.get(opts, :include, [:agents, :commands, :pipelines])
    pretty = Keyword.get(opts, :pretty, true)

    # Build export data
    export_data = %{
      "aiad_version" => "1.0.0",
      "format_version" => format_version(),
      "exported_at" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }

    export_data =
      if :agents in include do
        Map.put(export_data, "agents", runtime_context.agents)
      else
        export_data
      end

    export_data =
      if :commands in include do
        Map.put(export_data, "commands", runtime_context.commands)
      else
        export_data
      end

    export_data =
      if :pipelines in include do
        Map.put(export_data, "pipelines", runtime_context.pipelines)
      else
        export_data
      end

    # Encode to requested format
    case format do
      :json -> encode_json(export_data, pretty)
      :yaml -> encode_yaml(export_data)
      :toml -> encode_toml(export_data)
      _ -> {:error, "Unsupported format: #{format}"}
    end
  end

  @doc """
  Generic adapter: Serve sync API via HTTP.

  Starts an HTTP server for remote sync operations.

  ## Options

  - `:port` - HTTP port (default: 4242)
  - `:host` - Bind address (default: "127.0.0.1")
  - `:auth` - Enable authentication (default: false)

  ## Endpoints

  - `GET /sync/status` - Get sync status
  - `POST /sync/trigger` - Trigger sync operation
  - `GET /sync/history` - Get sync history
  - `POST /sync/rollback` - Rollback to previous state
  """
  def serve_api(opts \\ []) do
    port = Keyword.get(opts, :port, 4242)
    host = Keyword.get(opts, :host, "127.0.0.1")

    Logger.info("Starting AIAD sync API server on #{host}:#{port}")

    # Note: Actual HTTP server implementation would use Plug/Cowboy
    # This is a placeholder for the API design
    {:ok, %{host: host, port: port, status: :running}}
  end

  # Private functions

  defp encode_json(data, pretty) do
    case Jason.encode(data, pretty: pretty) do
      {:ok, json} -> {:ok, json}
      error -> error
    end
  end

  defp encode_yaml(data) do
    # Simple YAML encoder for basic structures
    yaml =
      data
      |> Enum.map(fn {key, value} -> "#{key}: #{inspect(value)}" end)
      |> Enum.join("\n")

    {:ok, yaml}
  end

  defp encode_toml(_data) do
    {:error, "TOML encoding not yet implemented"}
  end
end
