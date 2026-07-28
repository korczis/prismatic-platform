defmodule Mix.Tasks.Refs.OutgoingTest do
  use Prismatic.DataCase, async: true

  import ExUnit.CaptureIO

  alias Mix.Tasks.Refs.Outgoing
  alias Prismatic.Evidence.Reference.{Edge, Node}

  describe "run/1" do
    test "lists outgoing references from a node" do
      {:ok, a} = Node.upsert(%{canonical_id: "outgoing.a", kind: :document, title: "A"})
      {:ok, b} = Node.upsert(%{canonical_id: "outgoing.b", kind: :document, title: "B"})
      {:ok, _edge} = Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :cites})

      output = capture_io(fn -> Outgoing.run(["outgoing.a"]) end)

      assert output =~ "outgoing.b"
      assert output =~ "cites"
    end

    test "reports no outgoing references for a leaf node" do
      {:ok, _node} = Node.upsert(%{canonical_id: "outgoing.leaf", kind: :document, title: "L"})

      output = capture_io(fn -> Outgoing.run(["outgoing.leaf"]) end)

      assert output =~ "no outgoing references"
    end

    test "filters by --edge-type" do
      {:ok, a} = Node.upsert(%{canonical_id: "outgoing.filter.a", kind: :document, title: "A"})
      {:ok, b} = Node.upsert(%{canonical_id: "outgoing.filter.b", kind: :document, title: "B"})
      {:ok, _} = Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :cites})
      {:ok, _} = Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :references})

      output = capture_io(fn -> Outgoing.run(["outgoing.filter.a", "--edge-type=cites"]) end)

      assert output =~ "[cites]"
      refute output =~ "[references]"
    end
  end
end
