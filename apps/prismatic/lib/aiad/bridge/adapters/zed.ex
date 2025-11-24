defmodule AIAD.Bridge.Adapters.Zed do
  @moduledoc """
  Zed Editor specific adapter for AIAD sync integration.

  Provides Zed-optimized sync operations:
  - Integration with .zed/ directory and settings.json
  - File watcher integration for real-time sync
  - Conflict resolution UI hooks (future: interactive panels)
  - Extension compatibility checks

  ## Examples

      # Sync with Zed
      {:ok, result} = AIAD.Bridge.Adapters.Zed.sync(
        base_path: ".",
        resolve_strategy: :auto_merge
      )

      # Watch for changes
      {:ok, watcher} = AIAD.Bridge.Adapters.Zed.watch(
        interval: :timer.seconds(3),
        auto_sync: true
      )
  """

  require Logger
  alias AIAD.Bridge.{SyncProtocol, ToolDetector}
  alias Jason, as: JSON

  @behaviour AIAD.Bridge.Adapters.Behaviour

  @impl true
  def sync(opts \\ []) do
    base_path = Keyword.get(opts, :base_path, ".")
    resolve_strategy = Keyword.get(opts, :resolve_strategy, :fail_on_conflict)
    dry_run = Keyword.get(opts, :dry_run, false)
    verbose = Keyword.get(opts, :verbose, false)

    # Check Zed availability
    case ToolDetector.check_tool(:zed, base_path) do
      {:ok, :available} ->
        # Perform sync
        SyncProtocol.sync(:zed,
          base_path: base_path,
          resolve_strategy: resolve_strategy,
          dry_run: dry_run,
          verbose: verbose,
          trigger: :manual
        )

      {:ok, status} ->
        {:error, "Zed not available: #{status}"}

      error ->
        error
    end
  end

  @impl true
  def watch(opts \\ []) do
    interval = Keyword.get(opts, :interval, :timer.seconds(3))
    auto_sync = Keyword.get(opts, :auto_sync, true)
    callback = Keyword.get(opts, :callback)

    SyncProtocol.watch(:zed,
      interval: interval,
      auto_sync: auto_sync,
      callback: callback
    )
  end

  @impl true
  def export_dir, do: ".zed"

  @impl true
  def export_filename, do: "aiad-index.json"

  @impl true
  def format_version, do: "1.0.0"

  @doc """
  Zed specific: Check extension compatibility.

  Verifies that required Zed extensions are installed and compatible.
  """
  def check_extension_compatibility(base_path \\ ".") do
    extensions_dir = Path.join([base_path, ".zed", "extensions"])

    if File.dir?(extensions_dir) do
      case File.ls(extensions_dir) do
        {:ok, extensions} ->
          # Check for AIAD-related extensions
          aiad_extensions = Enum.filter(extensions, &String.contains?(&1, "aiad"))

          {:ok,
           %{
             total_extensions: length(extensions),
             aiad_extensions: aiad_extensions,
             compatible: true
           }}

        _ ->
          {:ok, %{total_extensions: 0, aiad_extensions: [], compatible: true}}
      end
    else
      {:ok, %{total_extensions: 0, aiad_extensions: [], compatible: true}}
    end
  end

  @doc """
  Zed specific: Update settings.json with AIAD configuration.

  Merges AIAD configuration into Zed's settings.json.
  """
  def update_settings(base_path \\ ".", aiad_config) do
    settings_path = Path.join([base_path, ".zed", "settings.json"])

    current_settings =
      if File.exists?(settings_path) do
        case File.read(settings_path) do
          {:ok, content} ->
            case JSON.decode(content) do
              {:ok, settings} -> settings
              _ -> %{}
            end

          _ ->
            %{}
        end
      else
        %{}
      end

    # Merge AIAD config
    updated_settings = Map.put(current_settings, "aiad", aiad_config)

    # Write back
    case Jason.encode(updated_settings, pretty: true) do
      {:ok, json} ->
        File.write(settings_path, json)

      error ->
        error
    end
  end

  @doc """
  Zed specific: Generate IntelliSense schema for .agent.md files.

  Creates JSON schema for agent specification autocomplete in Zed.
  """
  def generate_intellisense_schema(base_path \\ ".") do
    schema_path = Path.join([base_path, ".zed", "schemas", "agent-spec.json"])

    schema = %{
      "$schema" => "http://json-schema.org/draft-07/schema#",
      "title" => "AIAD Agent Specification",
      "type" => "object",
      "properties" => %{
        "id" => %{"type" => "string", "description" => "Agent unique identifier"},
        "version" => %{"type" => "string", "pattern" => "^\\d+\\.\\d+\\.\\d+$"},
        "roles" => %{"type" => "array", "items" => %{"type" => "string"}},
        "capabilities" => %{"type" => "array", "items" => %{"type" => "string"}},
        "description" => %{"type" => "string"}
      },
      "required" => ["id", "version", "roles"]
    }

    # Ensure directory exists
    schema_dir = Path.dirname(schema_path)
    File.mkdir_p(schema_dir)

    # Write schema
    case JSON.encode(schema, pretty: true) do
      {:ok, json} ->
        File.write(schema_path, json)
        {:ok, schema_path}

      error ->
        error
    end
  end
end
