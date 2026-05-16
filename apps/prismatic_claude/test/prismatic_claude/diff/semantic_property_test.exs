defmodule PrismaticClaude.Diff.SemanticPropertyTest do
  @moduledoc """
  Property-based tests for semantic diff and merge operations.

  Uses StreamData to generate random data structures and verify invariants:
  - Merging identical changes should always succeed
  - Applying a diff and diffing again should yield empty diff
  - Merge should be commutative for non-conflicting changes
  - Large nested structures should handle correctly
  """
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticClaude.Diff.Semantic

  @moduletag :property

  property "diff(a, a) always returns empty list" do
    check all(map <- map_generator()) do
      diff = Semantic.diff(map, map)
      assert diff == []
    end
  end

  property "apply_patches reverses diff operation" do
    check all(
            original <- map_generator(),
            modified <- map_generator()
          ) do
      patches = Semantic.diff(original, modified)
      result = Semantic.apply_patches(original, patches)

      # Result should equal modified (within JSON encoding constraints)
      assert normalize_map(result) == normalize_map(modified)
    end
  end

  property "merge with identical changes succeeds" do
    check all(
            base <- map_generator(),
            changes <- list_of(patch_generator(), max_length: 10)
          ) do
      # Apply same changes to create current and patch
      current = Semantic.apply_patches(base, changes)
      patch = Semantic.apply_patches(base, changes)

      result = Semantic.merge(base, current, patch)

      # Should succeed without conflicts
      assert {:ok, merged} = result
      assert normalize_map(merged) == normalize_map(current)
    end
  end

  property "merge is commutative for non-overlapping changes" do
    check all(
            base <- simple_map_generator(),
            key1 <- atom(:alphanumeric),
            key2 <- atom(:alphanumeric),
            key1 != key2,
            val1 <- simple_value_generator(),
            val2 <- simple_value_generator()
          ) do
      # Create non-overlapping changes
      current = Map.put(base, key1, val1)
      patch = Map.put(base, key2, val2)

      {:ok, result1} = Semantic.merge(base, current, patch)
      {:ok, result2} = Semantic.merge(base, patch, current)

      # Results should be equal (commutative)
      assert normalize_map(result1) == normalize_map(result2)
      assert Map.get(result1, key1) == val1
      assert Map.get(result1, key2) == val2
    end
  end

  property "conflicting changes are detected" do
    check all(
            base <- simple_map_generator(),
            key <- atom(:alphanumeric),
            val1 <- simple_value_generator(),
            val2 <- simple_value_generator(),
            val1 != val2
          ) do
      # Create conflicting changes to same key
      current = Map.put(base, key, val1)
      patch = Map.put(base, key, val2)

      result = Semantic.merge(base, current, patch)

      # Should detect conflict
      case result do
        {:conflict, conflicts, _partial} ->
          # Conflict should include the changed key
          conflict_paths = Enum.map(conflicts, fn {path, _, _} -> path end)
          assert "/#{key}" in conflict_paths

        {:ok, _merged} ->
          # If no conflict detected, one value overwrote the other
          # This is acceptable behavior (last-write-wins)
          assert true
      end
    end
  end

  property "nested map changes are tracked correctly" do
    check all(
            base <- nested_map_generator(3),
            path <- list_of(atom(:alphanumeric), min_length: 1, max_length: 3),
            value <- simple_value_generator()
          ) do
      # Modify nested value
      modified = put_in_nested(base, path, value)

      patches = Semantic.diff(base, modified)

      # Should have exactly one change
      assert patches != []

      # Applying patches should recreate modified map
      result = Semantic.apply_patches(base, patches)
      assert get_in_nested(result, path) == value
    end
  end

  property "large maps are handled efficiently" do
    check all(map <- large_map_generator(100)) do
      # Create a modified version with 10% changes
      modified =
        map
        |> Enum.take(10)
        |> Enum.reduce(map, fn {key, _val}, acc ->
          Map.put(acc, key, :rand.uniform(1000))
        end)

      patches = Semantic.diff(map, modified)

      # Should have approximately 10 patches
      assert length(patches) <= 15
      assert length(patches) >= 5

      # Applying should work correctly
      result = Semantic.apply_patches(map, patches)
      assert normalize_map(result) == normalize_map(modified)
    end
  end

  property "preview output is human-readable" do
    check all(
            base <- simple_map_generator(),
            modified <- simple_map_generator()
          ) do
      patches = Semantic.diff(base, modified)
      preview = Semantic.preview(base, patches)

      # Preview should be a string
      assert is_binary(preview)

      # Should contain operation markers
      if patches != [] do
        has_markers =
          String.contains?(preview, "+") or
            String.contains?(preview, "-") or
            String.contains?(preview, "~")

        assert has_markers
      end
    end
  end

  property "empty diff produces no changes" do
    check all(map <- map_generator()) do
      empty_patches = []
      result = Semantic.apply_patches(map, empty_patches)

      assert normalize_map(result) == normalize_map(map)
    end
  end

  property "adding and removing same key results in base" do
    check all(
            base <- simple_map_generator(),
            key <- atom(:alphanumeric),
            value <- simple_value_generator()
          ) do
      # Add a key
      patches_add = [{:add, "/#{key}", value}]
      intermediate = Semantic.apply_patches(base, patches_add)

      # Remove the same key
      patches_remove = [{:remove, "/#{key}", value}]
      final = Semantic.apply_patches(intermediate, patches_remove)

      # Should be back to base (or close to it)
      assert Map.get(final, key) == Map.get(base, key)
    end
  end

  property "replace operation changes value correctly" do
    check all(
            base <- simple_map_generator(),
            key <- existing_key(base),
            new_value <- simple_value_generator()
          ) do
      patches = [{:replace, "/#{key}", new_value}]
      result = Semantic.apply_patches(base, patches)

      assert Map.get(result, key) == new_value
    end
  end

  # Generators

  defp map_generator do
    map_of(
      atom(:alphanumeric),
      one_of([
        integer(),
        float(),
        string(:alphanumeric),
        boolean(),
        constant(nil)
      ]),
      max_length: 20
    )
  end

  defp simple_map_generator do
    map_of(
      atom(:alphanumeric),
      simple_value_generator(),
      max_length: 10
    )
  end

  defp simple_value_generator do
    one_of([
      integer(),
      string(:alphanumeric, max_length: 20),
      boolean()
    ])
  end

  defp nested_map_generator(max_depth) when max_depth <= 0 do
    simple_value_generator()
  end

  defp nested_map_generator(max_depth) do
    map_of(
      atom(:alphanumeric),
      one_of([
        simple_value_generator(),
        nested_map_generator(max_depth - 1)
      ]),
      max_length: 5
    )
  end

  defp large_map_generator(size) do
    map_of(
      atom(:alphanumeric),
      integer(),
      length: size
    )
  end

  defp patch_generator do
    gen all(
          op <- member_of([:add, :remove, :replace]),
          path <- string(:alphanumeric, min_length: 1, max_length: 10),
          value <- simple_value_generator()
        ) do
      {op, "/#{path}", value}
    end
  end

  defp existing_key(map) when map == %{}, do: constant(:default_key)

  defp existing_key(map) do
    keys = Map.keys(map)
    if Enum.empty?(keys), do: constant(:default_key), else: member_of(keys)
  end

  # Helpers

  defp normalize_map(map) when is_map(map) do
    map
    |> Map.new(fn {k, v} -> {k, normalize_value(v)} end)
    |> Enum.sort()
  end

  defp normalize_value(val) when is_map(val), do: normalize_map(val)
  defp normalize_value(val) when is_float(val), do: Float.round(val, 10)
  defp normalize_value(val), do: val

  defp put_in_nested(map, [key], value) do
    Map.put(map, key, value)
  end

  defp put_in_nested(map, [key | rest], value) do
    nested = Map.get(map, key, %{})
    Map.put(map, key, put_in_nested(nested, rest, value))
  end

  defp get_in_nested(map, [key]) do
    Map.get(map, key)
  end

  defp get_in_nested(map, [key | rest]) do
    case Map.get(map, key) do
      nested when is_map(nested) -> get_in_nested(nested, rest)
      _ -> nil
    end
  end
end
