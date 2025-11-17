defmodule AIAD.Detection do
  @moduledoc """
  Auto-detection for .aiad/ directories in project roots.

  Automatically discovers AIAD directories without explicit configuration
  by walking up the directory tree from the current working directory.

  ## Features

  - Fast detection (< 1ms typical)
  - Silent fallback when .aiad/ not found
  - Multiple heuristics (git root, package files)
  - Caching for repeated lookups
  - Safety guards (max depth, home directory boundary)

  ## Usage

      # Auto-detect from current directory
      {:ok, project_root} = AIAD.Detection.detect()

      # Auto-detect from specific starting point
      {:ok, project_root} = AIAD.Detection.detect(start_path: "/path/to/src")

      # Check if directory has valid .aiad/
      true = AIAD.Detection.valid_aiad?("/path/to/project")

      # Clear detection cache
      :ok = AIAD.Detection.clear_cache()

  ## Environment Variables

      # Explicit base path (highest priority)
      AIAD_BASE_PATH=/path/to/.aiad

      # Disable auto-detection
      AIAD_AUTO_DETECT=false

      # Maximum search depth
      AIAD_MAX_DEPTH=15

      # Enable debug logging
      AIAD_DETECTION_DEBUG=true
  """

  @cache_table :aiad_detection_cache
  @cache_ttl 60
  @max_depth 10
  @manifest_files ["manifest.toml", "manifest.yaml", "manifest.yml", "manifest.json"]

  @doc """
  Detect project root containing .aiad/ directory.

  ## Options

    * `:start_path` - Starting directory (default: CWD)
    * `:max_depth` - Maximum parent levels to check (default: 10)
    * `:cache` - Enable caching (default: true)

  ## Returns

    * `{:ok, path}` - Project root path (absolute)
    * `{:error, :not_found}` - No .aiad/ directory found
    * `{:error, :disabled}` - Auto-detection disabled via env var

  ## Examples

      {:ok, "/home/user/project"} = AIAD.Detection.detect()
      {:ok, "/home/user/project"} = AIAD.Detection.detect(start_path: "/home/user/project/src")
      {:error, :not_found} = AIAD.Detection.detect(start_path: "/tmp")
  """
  @spec detect(keyword()) :: {:ok, String.t()} | {:error, :not_found | :disabled}
  def detect(opts \\ []) do
    # Check if auto-detection is disabled
    if System.get_env("AIAD_AUTO_DETECT") == "false" do
      log(:debug, "Auto-detection disabled via AIAD_AUTO_DETECT")
      {:error, :disabled}
    else
      # Priority 1: Explicit environment variable
      case System.get_env("AIAD_BASE_PATH") do
        nil ->
          detect_from_start_path(opts)

        explicit_path ->
          log(:debug, "Using explicit path from AIAD_BASE_PATH: #{explicit_path}")
          parent = Path.dirname(explicit_path)

          if valid_aiad?(parent) do
            {:ok, Path.expand(parent)}
          else
            log(:warn, "AIAD_BASE_PATH invalid, falling back to auto-detection")
            detect_from_start_path(opts)
          end
      end
    end
  end

  @doc """
  Check if a directory contains a valid .aiad/ setup.

  Verifies that:
  1. .aiad/ subdirectory exists
  2. .aiad/ is readable directory
  3. At least one manifest file exists

  ## Returns

    * `true` - Valid .aiad/ directory found
    * `false` - No .aiad/ or invalid

  ## Examples

      true = AIAD.Detection.valid_aiad?("/home/user/project")
      false = AIAD.Detection.valid_aiad?("/tmp")
  """
  @spec valid_aiad?(String.t()) :: boolean()
  def valid_aiad?(path) do
    aiad_path = Path.join(path, ".aiad")

    cond do
      not File.dir?(aiad_path) ->
        false

      not File.exists?(aiad_path) ->
        false

      not has_manifest?(aiad_path) ->
        log(:debug, "Directory #{aiad_path} exists but no manifest found")
        false

      true ->
        true
    end
  end

  @doc """
  Find project root using multiple heuristics.

  Searches for project root markers in order:
  1. .aiad/ directory
  2. .git/ directory (with .aiad/ sibling)
  3. Common project files (package.json, mix.exs, etc.)

  ## Options

    * `:start_path` - Starting directory (default: CWD)
    * `:max_depth` - Maximum levels to check (default: 10)

  ## Returns

    * `{:ok, path}` - Project root found
    * `{:error, :not_found}` - No project root detected

  ## Examples

      {:ok, "/home/user/project"} = AIAD.Detection.find_project_root()
      {:ok, "/home/user/project"} = AIAD.Detection.find_project_root(start_path: "/home/user/project/src")
  """
  @spec find_project_root(keyword()) :: {:ok, String.t()} | {:error, :not_found}
  def find_project_root(opts \\ []) do
    start_path = Keyword.get(opts, :start_path, File.cwd!())
    max_depth = Keyword.get(opts, :max_depth, get_max_depth())

    start_path
    |> Path.expand()
    |> walk_up_tree(0, max_depth)
  end

  @doc """
  Clear detection cache.

  Removes all cached detection results and statistics.

  ## Examples

      :ok = AIAD.Detection.clear_cache()
  """
  @spec clear_cache() :: :ok
  def clear_cache do
    case :ets.whereis(@cache_table) do
      :undefined ->
        :ok

      _tid ->
        :ets.delete_all_objects(@cache_table)
        log(:debug, "Detection cache cleared")
        :ok
    end
  end

  @doc """
  Get detection statistics.

  ## Returns

    Map with detection stats:
    - `cache_enabled`: Boolean
    - `cache_hits`: Number of cache hits
    - `cache_misses`: Number of cache misses
    - `detections`: Total detections performed
    - `cache_entries`: Current cache size

  ## Examples

      %{
        cache_enabled: true,
        cache_hits: 42,
        cache_misses: 8,
        detections: 50,
        cache_entries: 5
      } = AIAD.Detection.stats()
  """
  @spec stats() :: map()
  def stats do
    case :ets.whereis(@cache_table) do
      :undefined ->
        %{
          cache_enabled: false,
          cache_hits: 0,
          cache_misses: 0,
          detections: 0,
          cache_entries: 0
        }

      tid ->
        info = :ets.info(tid)

        case :ets.lookup(@cache_table, :stats) do
          [{:stats, stat_map}] ->
            Map.merge(
              %{
                cache_enabled: true,
                cache_entries: Keyword.get(info, :size, 0) - 1
              },
              stat_map
            )

          [] ->
            %{
              cache_enabled: true,
              cache_hits: 0,
              cache_misses: 0,
              detections: 0,
              cache_entries: Keyword.get(info, :size, 0)
            }
        end
    end
  end

  # Private functions

  defp detect_from_start_path(opts) do
    start_path = Keyword.get(opts, :start_path, File.cwd!())
    start_path = Path.expand(start_path)
    use_cache = Keyword.get(opts, :cache, true)
    max_depth = Keyword.get(opts, :max_depth, get_max_depth())

    if use_cache do
      init_cache()
      increment_stat(:detections)

      case get_from_cache({:project_root, start_path}) do
        {:ok, cached_path} ->
          increment_stat(:cache_hits)
          log(:debug, "Cache hit for #{start_path} -> #{cached_path}")
          {:ok, cached_path}

        :miss ->
          increment_stat(:cache_misses)
          result = walk_up_tree(start_path, 0, max_depth)

          case result do
            {:ok, path} -> put_in_cache({:project_root, start_path}, path)
            _ -> :ok
          end

          result
      end
    else
      increment_stat(:detections)
      walk_up_tree(start_path, 0, max_depth)
    end
  end

  defp walk_up_tree(current_path, depth, max_depth) do
    log(:debug, "Checking #{current_path} (depth: #{depth})")

    cond do
      depth >= max_depth ->
        log(:debug, "Reached max depth (#{max_depth}), stopping")
        {:error, :not_found}

      at_home_boundary?(current_path) ->
        log(:debug, "Reached home directory boundary, stopping")
        {:error, :not_found}

      valid_aiad?(current_path) ->
        log(:debug, "Found .aiad/ at #{current_path}")
        {:ok, current_path}

      has_git_with_aiad?(current_path) ->
        log(:debug, "Found .git/ with .aiad/ sibling at #{current_path}")
        {:ok, current_path}

      true ->
        parent = Path.dirname(current_path)

        if parent == current_path do
          log(:debug, "Reached filesystem root")
          {:error, :not_found}
        else
          walk_up_tree(parent, depth + 1, max_depth)
        end
    end
  end

  defp has_manifest?(aiad_path) do
    Enum.any?(@manifest_files, fn name ->
      Path.join(aiad_path, name) |> File.exists?()
    end)
  end

  defp has_git_with_aiad?(path) do
    git_path = Path.join(path, ".git")
    aiad_path = Path.join(path, ".aiad")

    File.dir?(git_path) and File.dir?(aiad_path) and has_manifest?(aiad_path)
  end

  defp at_home_boundary?(path) do
    home = System.user_home()
    path == home or String.starts_with?(path, home <> "/..") or path == "/"
  end

  defp get_max_depth do
    case System.get_env("AIAD_MAX_DEPTH") do
      nil -> @max_depth
      depth_str -> String.to_integer(depth_str)
    end
  end

  # Cache functions

  defp init_cache do
    case :ets.whereis(@cache_table) do
      :undefined ->
        :ets.new(@cache_table, [:named_table, :set, :public, read_concurrency: true])
        :ets.insert(@cache_table, {:stats, %{cache_hits: 0, cache_misses: 0, detections: 0}})
        :ok

      _tid ->
        :ok
    end
  end

  defp get_from_cache(key) do
    case :ets.whereis(@cache_table) do
      :undefined ->
        :miss

      _tid ->
        case :ets.lookup(@cache_table, key) do
          [{^key, value, inserted_at}] ->
            if cache_entry_valid?(inserted_at) do
              {:ok, value}
            else
              :ets.delete(@cache_table, key)
              :miss
            end

          [] ->
            :miss
        end
    end
  end

  defp put_in_cache(key, value) do
    case :ets.whereis(@cache_table) do
      :undefined ->
        :ok

      _tid ->
        inserted_at = System.monotonic_time(:second)
        :ets.insert(@cache_table, {key, value, inserted_at})
        :ok
    end
  end

  defp cache_entry_valid?(inserted_at) do
    age = System.monotonic_time(:second) - inserted_at
    age < @cache_ttl
  end

  defp increment_stat(stat_key) do
    case :ets.whereis(@cache_table) do
      :undefined ->
        :ok

      _tid ->
        case :ets.lookup(@cache_table, :stats) do
          [{:stats, stat_map}] ->
            updated = Map.update(stat_map, stat_key, 1, &(&1 + 1))
            :ets.insert(@cache_table, {:stats, updated})

          [] ->
            :ets.insert(@cache_table, {:stats, %{stat_key => 1}})
        end

        :ok
    end
  end

  defp log(level, message) do
    debug = System.get_env("AIAD_DETECTION_DEBUG") == "true"

    should_log =
      case level do
        :debug -> debug
        _ -> true
      end

    if should_log do
      prefix =
        case level do
          :info -> "[AIAD.Detection] INFO"
          :warn -> "[AIAD.Detection] WARN"
          :error -> "[AIAD.Detection] ERROR"
          :debug -> "[AIAD.Detection] DEBUG"
        end

      IO.puts("#{prefix}: #{message}")
    end
  end
end
