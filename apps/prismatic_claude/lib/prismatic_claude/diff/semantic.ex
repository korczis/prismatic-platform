defmodule PrismaticClaude.Diff.Semantic do
  @moduledoc """
  3-way semantic merge for AgentSpec/FlowSpec/PromptVars.

  Performs object-level diffing (JSON-Patch-like) with conflict detection.

  ## Usage

      iex> base = %{"name" => "agent-a", "version" => 1}
      iex> current = %{"name" => "agent-a", "version" => 2}
      iex> patch = %{"name" => "agent-a", "version" => 1, "new_field" => "value"}
      iex> Semantic.merge(base, current, patch)
      {:ok, %{"name" => "agent-a", "version" => 2, "new_field" => "value"}}

  ## Telemetry

  Emits:
  - `[:prismatic_claude, :diff, :preview]` - `%{conflicts: count, applied: count}`
  - `[:prismatic_claude, :diff, :applied]` - `%{paths: [string], count: integer}`
  """

  require Logger

  @type diff_result :: {:ok, map()} | {:conflict, list(String.t()), map()} | {:error, term()}

  @doc """
  Performs 3-way merge: BASE → CURRENT vs BASE → PATCH.

  Returns:
  - `{:ok, merged}` - no conflicts
  - `{:conflict, paths, partial_merge}` - conflicts detected at paths
  - `{:error, reason}` - invalid input
  """
  @spec merge(base :: map(), current :: map(), patch :: map()) :: diff_result()
  @doc """
  Executes merge.

    iex> PrismaticClaude.Diff.Semantic.merge(arg_1, arg_1, arg_1)
    result

    iex> PrismaticClaude.Diff.Semantic.merge(arg_2, arg_2, arg_2)
    result

    iex> PrismaticClaude.Diff.Semantic.merge(arg_3, arg_3, arg_3)
    result
  """
  def merge(base, current, patch) when is_map(base) and is_map(current) and is_map(patch) do
    base_to_current = diff(base, current)
    base_to_patch = diff(base, patch)

    conflicts = detect_conflicts(base_to_current, base_to_patch)

    case conflicts do
      [] ->
        merged = apply_patches(base, base_to_current ++ base_to_patch)
        emit_telemetry(:preview, %{conflicts: 0, applied: length(base_to_current) + length(base_to_patch)})
        {:ok, merged}

      conflict_paths ->
        partial = apply_non_conflicting(base, base_to_current, base_to_patch, conflict_paths)
        emit_telemetry(:preview, %{conflicts: length(conflict_paths), applied: 0})
        {:conflict, conflict_paths, partial}
    end
  end

  def merge(_base, _current, _patch), do: {:error, :invalid_input}

  @doc """
  Generates JSON-Patch-like diff between two maps.

  Returns list of operations: `[{:add | :remove | :replace, path, value}]`
  """
  @spec diff(old :: map(), new :: map()) :: list({atom(), String.t(), term()})
  @doc """
  Executes diff.

    iex> PrismaticClaude.Diff.Semantic.diff(arg_1, arg_1)
    result

    iex> PrismaticClaude.Diff.Semantic.diff(arg_2, arg_2)
    result

    iex> PrismaticClaude.Diff.Semantic.diff(arg_3, arg_3)
    result
  """
  def diff(old, new) when is_map(old) and is_map(new) do
    all_keys = MapSet.union(MapSet.new(Map.keys(old)), MapSet.new(Map.keys(new)))

    Enum.flat_map(all_keys, fn key ->
      old_val = Map.get(old, key)
      new_val = Map.get(new, key)

      cond do
        old_val == new_val ->
          []

        is_nil(old_val) ->
          [{:add, "/#{key}", new_val}]

        is_nil(new_val) ->
          [{:remove, "/#{key}", old_val}]

        is_map(old_val) and is_map(new_val) ->
          nested_diff = diff(old_val, new_val)
          Enum.map(nested_diff, fn {op, path, val} -> {op, "/#{key}#{path}", val} end)

        true ->
          [{:replace, "/#{key}", new_val}]
      end
    end)
  end

  @doc """
  Applies list of patch operations to base map.
  """
  @spec apply_patches(base :: map(), patches :: list({atom(), String.t(), term()})) :: map()
  @doc """
  Executes apply patches.

    iex> PrismaticClaude.Diff.Semantic.apply_patches(arg_1, arg_1)
    result

    iex> PrismaticClaude.Diff.Semantic.apply_patches(arg_2, arg_2)
    result

    iex> PrismaticClaude.Diff.Semantic.apply_patches(arg_3, arg_3)
    result
  """
  def apply_patches(base, patches) when is_map(base) and is_list(patches) do
    Enum.reduce(patches, base, fn {op, path, val}, acc ->
      apply_single_patch(acc, op, path, val)
    end)
  end

  @doc """
  Preview patch operations without applying.

  Returns human-readable representation of changes.
  """
  @spec preview(base :: map(), patches :: list({atom(), String.t(), term()})) :: String.t()
  @doc """
  Executes preview.

    iex> PrismaticClaude.Diff.Semantic.preview(arg_1, arg_1)
    result

    iex> PrismaticClaude.Diff.Semantic.preview(arg_2, arg_2)
    result

    iex> PrismaticClaude.Diff.Semantic.preview(arg_3, arg_3)
    result
  """
  def preview(base, patches) when is_map(base) and is_list(patches) do
    patches
    |> Enum.map(fn {op, path, val} ->
      case op do
        :add -> "+ #{path}: #{inspect(val)}"
        :remove -> "- #{path}: #{inspect(val)}"
        :replace -> "~ #{path}: #{inspect(val)}"
      end
    end)
    |> Enum.join("\n")
  end

  # Private functions

  defp detect_conflicts(current_changes, patch_changes) do
    current_paths = Enum.map(current_changes, fn {_op, path, _val} -> path end) |> MapSet.new()
    patch_paths = Enum.map(patch_changes, fn {_op, path, _val} -> path end) |> MapSet.new()

    conflicting_paths = MapSet.intersection(current_paths, patch_paths)

    # Check if operations are identical (no conflict)
    Enum.filter(MapSet.to_list(conflicting_paths), fn path ->
      current_op = Enum.find(current_changes, fn {_op, p, _val} -> p == path end)
      patch_op = Enum.find(patch_changes, fn {_op, p, _val} -> p == path end)

      current_op != patch_op
    end)
  end

  defp apply_non_conflicting(base, current_changes, patch_changes, conflict_paths) do
    conflict_set = MapSet.new(conflict_paths)

    safe_changes =
      (current_changes ++ patch_changes)
      |> Enum.reject(fn {_op, path, _val} -> MapSet.member?(conflict_set, path) end)
      |> Enum.uniq_by(fn {_op, path, _val} -> path end)

    apply_patches(base, safe_changes)
  end

  defp apply_single_patch(map, :add, path, value) do
    put_in_path(map, path, value)
  end

  defp apply_single_patch(map, :remove, path, _value) do
    delete_in_path(map, path)
  end

  defp apply_single_patch(map, :replace, path, value) do
    put_in_path(map, path, value)
  end

  defp put_in_path(map, path, value) do
    keys = parse_path(path)
    do_put_in(map, keys, value)
  end

  defp delete_in_path(map, path) do
    keys = parse_path(path)
    do_delete_in(map, keys)
  end

  defp parse_path(path) do
    path
    |> String.trim_leading("/")
    |> String.split("/")
    |> Enum.reject(&(&1 == ""))
  end

  defp do_put_in(map, [key], value) when is_map(map) do
    Map.put(map, key, value)
  end

  defp do_put_in(map, [key | rest], value) when is_map(map) do
    nested = Map.get(map, key, %{})
    Map.put(map, key, do_put_in(nested, rest, value))
  end

  defp do_delete_in(map, [key]) when is_map(map) do
    Map.delete(map, key)
  end

  defp do_delete_in(map, [key | rest]) when is_map(map) do
    case Map.get(map, key) do
      nil -> map
      nested when is_map(nested) ->
        Map.put(map, key, do_delete_in(nested, rest))
      _ -> map
    end
  end

  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_claude, :diff, event],
      %{count: 1},
      metadata
    )
  end
end
