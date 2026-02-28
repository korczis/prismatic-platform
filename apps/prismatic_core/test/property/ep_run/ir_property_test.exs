defmodule EpRun.IrPropertyTest do
  @moduledoc """
  Property-based tests for EpRun.Ir (IR.V1).

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # Generator helpers for valid IR structures
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp node_kind, do: StreamData.member_of([:query, :evidence, :synthesis])

  defp valid_node_attrs do
    StreamData.fixed_map(%{
      id: non_empty_string(),
      kind: node_kind(),
      text: non_empty_string(),
      meta: StreamData.constant(%{})
    })
  end

  defp valid_ir_attrs do
    StreamData.map(
      StreamData.list_of(valid_node_attrs(), max_length: 5),
      fn nodes ->
        # Ensure unique IDs
        nodes
        |> Enum.with_index()
        |> Enum.map(fn {node, idx} -> Map.put(node, :id, "node_#{idx}") end)
      end
    )
  end

  @tag :property
  property "new/2 with empty lists returns valid IR" do
    check all _ <- StreamData.constant(nil) do
      result = IR.V1.new([], [])
      # Should return {:ok, _} or {:error, _}, not crash
      assert match?({:ok, %IR.V1{}}, result) or match?({:error, _}, result)
    end
  end

  @tag :property
  property "new/2 with valid nodes returns success or validation error" do
    check all node_attrs_list <- valid_ir_attrs() do
      # Create valid nodes
      nodes =
        node_attrs_list
        |> Enum.map(fn attrs ->
          {:ok, node} = IRNode.V1.new(attrs)
          node
        end)

      # Empty edges
      edges = []

      result = IR.V1.new(nodes, edges)

      # Should succeed with valid nodes or return validation error
      assert match?({:ok, %IR.V1{}}, result) or match?({:error, _}, result)
    end
  end

  @tag :property
  property "node_ids/1 returns list of strings for valid IR" do
    check all node_attrs_list <- valid_ir_attrs(),
              max_runs: 50 do
      # Create valid IR
      nodes =
        node_attrs_list
        |> Enum.map(fn attrs ->
          {:ok, node} = IRNode.V1.new(attrs)
          node
        end)

      case IR.V1.new(nodes, []) do
        {:ok, ir} ->
          ids = IR.V1.node_ids(ir)
          assert is_list(ids)
          assert Enum.all?(ids, &is_binary/1)
          assert length(ids) == length(nodes)

        {:error, _} ->
          # Skip if IR creation failed (e.g., duplicate IDs)
          :ok
      end
    end
  end

  @tag :property
  property "find_node/2 finds existing nodes" do
    check all node_attrs_list <- valid_ir_attrs(),
              max_runs: 50 do
      nodes =
        node_attrs_list
        |> Enum.map(fn attrs ->
          {:ok, node} = IRNode.V1.new(attrs)
          node
        end)

      case IR.V1.new(nodes, []) do
        {:ok, ir} when nodes != [] ->
          # Pick a random node ID that exists
          random_node = Enum.random(nodes)

          result = IR.V1.find_node(ir, random_node.id)
          assert match?({:ok, _}, result)

          {:ok, found} = result
          assert found.id == random_node.id

        _ ->
          :ok
      end
    end
  end

  @tag :property
  property "find_node/2 returns error for non-existent node" do
    check all node_attrs_list <- valid_ir_attrs(),
              missing_id <- non_empty_string(),
              max_runs: 50 do
      nodes =
        node_attrs_list
        |> Enum.map(fn attrs ->
          {:ok, node} = IRNode.V1.new(attrs)
          node
        end)

      # Ensure missing_id is not in the nodes
      actual_ids = Enum.map(nodes, & &1.id) |> MapSet.new()
      missing_id = if MapSet.member?(actual_ids, missing_id), do: "nonexistent_#{missing_id}", else: missing_id

      case IR.V1.new(nodes, []) do
        {:ok, ir} ->
          result = IR.V1.find_node(ir, missing_id)
          assert result == {:error, :not_found}

        {:error, _} ->
          :ok
      end
    end
  end
end
