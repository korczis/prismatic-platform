# Dynamic Loading Pattern

**Pattern Type**: Behavioral
**Complexity**: Advanced
**Use Case**: Runtime resource discovery and loading from file systems

## Problem

Applications need to discover, load, and manage resources (configurations, plugins, templates, etc.) from directory structures without hardcoded file paths or manual registration. Resources should be hot-reloadable and type-safe.

## Solution

Implement a recursive directory scanner with type detection, metadata parsing, and caching that can dynamically load resources at runtime with hot-reload capabilities.

## Implementation Template

### Core Loader Structure

```elixir
defmodule MyApp.ResourceLoader do
  @moduledoc """
  Dynamic resource loader with type detection and metadata parsing.
  """

  require Logger

  @type scan_result :: %{
    resources: [resource_entry()],
    total_loaded: non_neg_integer(),
    total_errors: non_neg_integer(),
    errors: [map()]
  }

  @type resource_entry :: %{
    id: String.t(),
    type: atom(),
    name: String.t(),
    path: String.t(),
    content: String.t(),
    metadata: map(),
    parsed_metadata: map(),
    hash: String.t(),
    loaded_at: DateTime.t(),
    file_modified_at: DateTime.t()
  }

  @doc """
  Scan a directory tree and load all supported resources.
  """
  @spec scan_directory(String.t(), atom()) :: {:ok, scan_result()} | {:error, term()}
  def scan_directory(dir_path, source_type) do
    try do
      scan_result = %{
        resources: [],
        total_loaded: 0,
        total_errors: 0,
        errors: []
      }

      if File.exists?(dir_path) do
        result = scan_recursive(dir_path, source_type, scan_result)
        {:ok, result}
      else
        Logger.warning("Directory does not exist: #{dir_path}")
        {:ok, scan_result}
      end
    rescue
      error ->
        Logger.error("Scan failed for #{dir_path}: #{inspect(error)}")
        {:error, {:scan_failed, error}}
    end
  end

  ## Private Implementation

  defp scan_recursive(dir_path, source_type, acc) do
    case File.ls(dir_path) do
      {:ok, entries} ->
        Enum.reduce(entries, acc, fn entry, acc_inner ->
          full_path = Path.join(dir_path, entry)
          process_entry(full_path, source_type, acc_inner)
        end)

      {:error, reason} ->
        error = %{path: dir_path, reason: reason, type: :directory_read_error}
        %{acc | errors: [error | acc.errors], total_errors: acc.total_errors + 1}
    end
  end

  defp process_entry(path, source_type, acc) do
    cond do
      File.dir?(path) ->
        scan_recursive(path, source_type, acc)

      File.regular?(path) ->
        process_file(path, source_type, acc)

      true ->
        # Skip special files (symlinks, devices, etc.)
        acc
    end
  end

  defp process_file(file_path, source_type, acc) do
    resource_type = determine_resource_type(file_path, source_type)

    case resource_type do
      nil ->
        acc  # Skip unsupported files

      type ->
        case load_resource_file(file_path, type, source_type) do
          {:ok, resource} ->
            add_resource(acc, resource)

          {:error, reason} ->
            error = %{path: file_path, reason: reason, type: :file_load_error}
            %{acc | errors: [error | acc.errors], total_errors: acc.total_errors + 1}
        end
    end
  end

  defp determine_resource_type(file_path, source_type) do
    basename = Path.basename(file_path)
    dirname = Path.dirname(file_path)
    extension = Path.extname(file_path)

    # Define your type detection rules here
    cond do
      # Example: Configuration files
      source_type == :config and extension in [".json", ".yaml", ".yml"] ->
        :configuration

      # Example: Template files
      source_type == :templates and extension in [".html", ".eex"] ->
        :template

      # Example: Plugin files
      source_type == :plugins and extension == ".ex" and String.contains?(dirname, "/plugins") ->
        :plugin

      true ->
        nil
    end
  end

  defp load_resource_file(file_path, type, source_type) do
    try do
      case File.read(file_path) do
        {:ok, content} ->
          case File.stat(file_path) do
            {:ok, stat} ->
              resource = create_resource_entry(file_path, content, type, source_type, stat.mtime)
              {:ok, resource}

            {:error, reason} ->
              {:error, {:stat_failed, reason}}
          end

        {:error, reason} ->
          {:error, {:read_failed, reason}}
      end
    rescue
      error ->
        {:error, {:load_failed, error}}
    end
  end

  defp create_resource_entry(file_path, content, type, source_type, mtime) do
    id = generate_resource_id(file_path, type)
    name = extract_resource_name(file_path, type)
    parsed_metadata = parse_metadata(content, type, file_path)
    content_hash = :crypto.hash(:sha256, content) |> Base.encode16(case: :lower)

    # Convert Erlang datetime to DateTime
    file_modified_at = erlang_datetime_to_datetime(mtime)

    %{
      id: id,
      type: type,
      name: name,
      path: file_path,
      source: source_type,
      content: content,
      metadata: %{
        file_size: byte_size(content),
        line_count: count_lines(content),
        extension: Path.extname(file_path)
      },
      parsed_metadata: parsed_metadata,
      hash: content_hash,
      loaded_at: DateTime.utc_now(),
      file_modified_at: file_modified_at
    }
  end

  defp generate_resource_id(file_path, type) do
    basename = Path.basename(file_path, Path.extname(file_path))

    basename
    |> String.replace(~r/[^a-zA-Z0-9_-]/, "-")
    |> String.replace(~r/-+/, "-")
    |> String.trim("-")
    |> case do
      "" -> "#{type}-#{:crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)}"
      cleaned -> cleaned
    end
  end

  defp extract_resource_name(file_path, _type) do
    basename = Path.basename(file_path, Path.extname(file_path))

    basename
    |> String.replace("-", " ")
    |> String.replace("_", " ")
    |> String.split()
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  defp add_resource(acc, resource) do
    %{acc |
      resources: [resource | acc.resources],
      total_loaded: acc.total_loaded + 1
    }
  end

  defp count_lines(content) when is_binary(content) do
    content
    |> String.split("\n")
    |> length()
  end

  defp erlang_datetime_to_datetime({{year, month, day}, {hour, minute, second}}) do
    {:ok, datetime} = DateTime.new(Date.new!(year, month, day), Time.new!(hour, minute, second))
    datetime
  end
  defp erlang_datetime_to_datetime(_), do: DateTime.utc_now()
end
```

### Metadata Parser Module

```elixir
defmodule MyApp.ResourceLoader.Parser do
  @moduledoc """
  Metadata parsing for various file formats.
  """

  @doc """
  Parse metadata from file content based on type and format.
  """
  @spec parse_metadata(String.t(), atom(), String.t()) :: map()
  def parse_metadata(content, type, file_path) do
    extension = Path.extname(file_path)

    case extension do
      ".md" -> parse_markdown_frontmatter(content)
      ".json" -> parse_json_metadata(content)
      ext when ext in [".yaml", ".yml"] -> parse_yaml_metadata(content)
      _ -> %{}
    end
  rescue
    error ->
      Logger.warning("Failed to parse metadata for #{file_path}: #{inspect(error)}")
      %{}
  end

  defp parse_markdown_frontmatter(content) do
    case Regex.run(~r/^---\s*\n(.*?)\n---\s*\n/s, content) do
      [_, yaml_content] ->
        parse_yaml_string(yaml_content)

      nil ->
        %{}
    end
  end

  defp parse_json_metadata(content) do
    case Jason.decode(content) do
      {:ok, data} when is_map(data) -> data
      _ -> %{}
    end
  end

  defp parse_yaml_metadata(content) do
    parse_yaml_string(content)
  end

  defp parse_yaml_string(yaml_content) do
    case YamlElixir.read_from_string(yaml_content) do
      {:ok, data} when is_map(data) -> data
      _ -> %{}
    end
  end
end
```

### Hot Reload Integration

```elixir
defmodule MyApp.HotReloader do
  @moduledoc """
  File system watcher for hot reload capabilities.
  """

  use GenServer
  require Logger

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def watch_directory(path) do
    GenServer.cast(__MODULE__, {:watch, path})
  end

  def init(_opts) do
    # Setup file system watcher (using FileSystem library)
    {:ok, watcher_pid} = FileSystem.start_link(dirs: [])
    FileSystem.subscribe(watcher_pid)

    {:ok, %{watcher: watcher_pid, watched_dirs: []}}
  end

  def handle_cast({:watch, path}, %{watcher: watcher} = state) do
    :ok = FileSystem.watch(watcher, path)
    new_watched = [path | state.watched_dirs]
    {:noreply, %{state | watched_dirs: new_watched}}
  end

  def handle_info({:file_event, watcher_pid, {path, events}}, state) do
    if should_reload?(events) do
      Logger.info("File changed: #{path}, triggering reload...")
      MyApp.ResourceRegistry.reload()
    end

    {:noreply, state}
  end

  defp should_reload?(events) do
    Enum.any?(events, &(&1 in [:created, :modified, :removed]))
  end
end
```

## Key Design Principles

### Type Detection Strategy

```elixir
# Path-based detection
".config/*.json"         -> :configuration
".templates/*.html.eex"  -> :template
".plugins/*.ex"          -> :plugin

# Content-based detection
"defmodule" in content   -> :elixir_module
"<template>" in content  -> :vue_component
"FROM" at start         -> :dockerfile
```

### Error Isolation

```elixir
# Individual file failures don't stop directory scan
case load_resource_file(path) do
  {:ok, resource} ->
    add_resource(acc, resource)
  {:error, reason} ->
    log_error_and_continue(path, reason, acc)
end
```

### Incremental Loading

```elixir
def incremental_scan(last_scan_time) do
  scan_directory("./resources")
  |> filter_by_modification_time(last_scan_time)
  |> detect_changes()
  |> apply_changes()
end

defp filter_by_modification_time(resources, since) do
  Enum.filter(resources, fn resource ->
    DateTime.compare(resource.file_modified_at, since) == :gt
  end)
end
```

## Configuration Patterns

### Resource Type Registry

```elixir
# Define supported resource types
@resource_types %{
  config: %{
    extensions: [".json", ".yaml", ".yml"],
    parser: &parse_config/1,
    validator: &validate_config/1
  },
  template: %{
    extensions: [".eex", ".html", ".md"],
    parser: &parse_template/1,
    validator: &validate_template/1
  },
  plugin: %{
    extensions: [".ex"],
    parser: &parse_elixir_metadata/1,
    validator: &validate_plugin/1
  }
}
```

### Directory Structure Mapping

```elixir
@directory_mappings %{
  "config/" => :configuration,
  "templates/" => :template,
  "plugins/" => :plugin,
  "locales/" => :translation
}

def map_path_to_type(path) do
  @directory_mappings
  |> Enum.find(fn {prefix, _type} -> String.starts_with?(path, prefix) end)
  |> case do
    {_prefix, type} -> type
    nil -> :unknown
  end
end
```

## Performance Optimizations

### Parallel Directory Scanning

```elixir
def scan_parallel(directories) do
  directories
  |> Task.async_stream(&scan_directory/1, max_concurrency: 4)
  |> Enum.reduce(%{}, &merge_results/2)
end
```

### Content Hash Caching

```elixir
def load_with_cache(file_path, cache) do
  case File.stat(file_path) do
    {:ok, %{mtime: mtime}} ->
      cache_key = {file_path, mtime}
      case Map.get(cache, cache_key) do
        nil ->
          # Load and cache
          resource = load_resource_file(file_path)
          {resource, Map.put(cache, cache_key, resource)}

        cached_resource ->
          # Return cached version
          {cached_resource, cache}
      end
  end
end
```

### Memory Usage Control

```elixir
# Stream large directories to avoid memory spikes
def scan_streaming(directory) do
  directory
  |> File.stream!()
  |> Stream.map(&load_resource/1)
  |> Stream.filter(& &1 != nil)
  |> Enum.to_list()
end
```

## Testing Strategies

### Fixture-Based Testing

```elixir
defmodule ResourceLoaderTest do
  use ExUnit.Case, async: true

  setup do
    # Create temporary directory structure
    temp_dir = System.tmp_dir!()
    test_dir = Path.join(temp_dir, "test_resources")
    File.mkdir_p!(test_dir)

    # Create test resources
    create_test_config(Path.join(test_dir, "config.json"))
    create_test_template(Path.join(test_dir, "template.html.eex"))

    on_exit(fn -> File.rm_rf!(test_dir) end)

    %{test_dir: test_dir}
  end

  test "loads all resource types", %{test_dir: dir} do
    {:ok, result} = ResourceLoader.scan_directory(dir, :test)

    assert result.total_loaded == 2
    assert result.total_errors == 0
    assert length(result.resources) == 2
  end
end
```

### Property-Based Testing

```elixir
property "all loaded resources have required fields" do
  check all directory <- temp_directory_generator(),
            resources <- valid_resource_generator(directory) do

    {:ok, result} = ResourceLoader.scan_directory(directory, :test)

    for resource <- result.resources do
      assert is_binary(resource.id)
      assert is_atom(resource.type)
      assert is_binary(resource.content)
      assert %DateTime{} = resource.loaded_at
    end
  end
end
```

## Error Handling Patterns

### Graceful Degradation

```elixir
def load_with_fallback(primary_path, fallback_path) do
  case scan_directory(primary_path) do
    {:ok, result} -> result
    {:error, _reason} ->
      Logger.warning("Primary scan failed, trying fallback: #{fallback_path}")
      case scan_directory(fallback_path) do
        {:ok, result} -> result
        {:error, reason} ->
          Logger.error("Both scans failed: #{inspect(reason)}")
          empty_scan_result()
      end
  end
end
```

### Error Aggregation

```elixir
def scan_with_error_reporting(directories) do
  {resources, errors} =
    directories
    |> Enum.map(&scan_directory/1)
    |> Enum.split_with(&match?({:ok, _}, &1))

  successful_resources =
    resources
    |> Enum.map(fn {:ok, result} -> result.resources end)
    |> List.flatten()

  error_details =
    errors
    |> Enum.map(fn {:error, reason} -> reason end)

  %{
    resources: successful_resources,
    errors: error_details,
    success_rate: length(resources) / length(directories)
  }
end
```

## Real-World Example

The ResourceRegistry demonstrates this pattern:

```elixir
# Type detection based on directory structure
".aiad/agents/*.md"        -> :agent
".aiad/commands/*.md"      -> :command
".aiad/policies/*.md"      -> :policy
".claude/session-context/*.md" -> :session

# Metadata parsing for different formats
def parse_metadata(content, type, path) do
  case Path.extname(path) do
    ".md" -> extract_yaml_frontmatter(content)
    ".json" -> Jason.decode!(content)
    ext when ext in [".yaml", ".yml"] -> YamlElixir.read_from_string!(content)
  end
end

# Hot reload with telemetry
def rescan_sync() do
  start_time = System.monotonic_time(:millisecond)
  {:ok, result} = scan_all_directories()
  duration = System.monotonic_time(:millisecond) - start_time

  :telemetry.execute([:resource_registry, :scan_complete],
                    %{duration_ms: duration, loaded: result.total_loaded})

  {:ok, result}
end
```

## When to Use

### ✅ Good Fit
- Plugin architectures
- Configuration management
- Template systems
- Content management
- Development tools
- Asset pipelines

### ❌ Poor Fit
- Static resource lists
- Simple key-value configuration
- Performance-critical startup
- Resources with complex dependencies
- Binary asset management

## Related Patterns

- [ETS GenServer Pattern](ets-genserver.md) - For caching loaded resources
- **Observer Pattern** - For hot reload notifications
- **Strategy Pattern** - For different parsing strategies
- **Factory Pattern** - For resource instantiation

---

**Implementation Reference**: `apps/prismatic_claude/lib/prismatic_claude/resource_registry/loader.ex`
**Related Documentation**: [ResourceRegistry Architecture](../architecture/resource-registry.md)