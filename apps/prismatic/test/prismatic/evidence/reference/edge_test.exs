defmodule Prismatic.Evidence.Reference.EdgeTest do
  use Prismatic.DataCase, async: true

  alias Prismatic.Evidence.Reference.{Edge, Error, Node}

  defp new_node!(canonical_id, kind \\ :document) do
    {:ok, node} = Node.upsert(%{canonical_id: canonical_id, kind: kind, title: canonical_id})
    node
  end

  describe "create/1" do
    test "creates an edge and derives the inverse_edge_type from the registry" do
      a = new_node!("a")
      b = new_node!("b")

      assert {:ok, edge} = Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :cites})
      assert edge.edge_type == :cites
      assert edge.inverse_edge_type == :cited_by
    end

    test "rejects a self-loop" do
      a = new_node!("a")

      assert {:error, %Error{code: :invalid_edge_type}} =
               Edge.create(%{source_id: a.id, target_id: a.id, edge_type: :references})
    end

    test "rejects an unregistered edge type" do
      a = new_node!("a")
      b = new_node!("b")

      assert {:error, %Error{code: :invalid_edge_type}} =
               Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :not_a_real_type})
    end

    test "rejects a duplicate canonical edge (same source, target, edge_type)" do
      a = new_node!("a")
      b = new_node!("b")

      assert {:ok, _} = Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :references})

      assert {:error, changeset} =
               Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :references})

      assert %{source_id: [_ | _]} = errors_on(changeset)
    end

    test "allows the same two nodes to be linked by two different edge types" do
      a = new_node!("a")
      b = new_node!("b")

      assert {:ok, _} = Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :references})
      assert {:ok, _} = Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :cites})
    end

    test "rejects an edge that would close a cycle for a cycle-forbidden type" do
      a = new_node!("a")
      b = new_node!("b")
      c = new_node!("c")

      assert {:ok, _} = Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :parent_of})
      assert {:ok, _} = Edge.create(%{source_id: b.id, target_id: c.id, edge_type: :parent_of})

      assert {:error, %Error{code: :forbidden_cycle}} =
               Edge.create(%{source_id: c.id, target_id: a.id, edge_type: :parent_of})
    end

    test "allows a cycle for a cycle-allowed type" do
      a = new_node!("a")
      b = new_node!("b")

      assert {:ok, _} = Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :references})
      assert {:ok, _} = Edge.create(%{source_id: b.id, target_id: a.id, edge_type: :references})
    end

    test "cycle check is scoped to the same edge_type — an existing chain of a different type does not block" do
      a = new_node!("a")
      b = new_node!("b")
      c = new_node!("c")

      assert {:ok, _} = Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :parent_of})
      assert {:ok, _} = Edge.create(%{source_id: b.id, target_id: c.id, edge_type: :contains})

      assert {:ok, _} = Edge.create(%{source_id: c.id, target_id: a.id, edge_type: :parent_of})
    end
  end

  describe "would_create_cycle?/4" do
    test "false when target cannot reach source" do
      a = new_node!("a")
      b = new_node!("b")

      refute Edge.would_create_cycle?(a.id, b.id, :parent_of)
    end

    test "true when target can already reach source via the same edge type" do
      a = new_node!("a")
      b = new_node!("b")
      {:ok, _} = Edge.create(%{source_id: b.id, target_id: a.id, edge_type: :parent_of})

      assert Edge.would_create_cycle?(a.id, b.id, :parent_of)
    end
  end
end
