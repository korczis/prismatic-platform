defmodule Mix.Tasks.Refs.BacklinksTest do
  use Prismatic.DataCase, async: true

  import ExUnit.CaptureIO

  alias Mix.Tasks.Refs.Backlinks
  alias Prismatic.Evidence.Reference.{Edge, Node}

  describe "run/1" do
    test "lists incoming references to a node" do
      {:ok, a} = Node.upsert(%{canonical_id: "backlinks.a", kind: :document, title: "A"})
      {:ok, b} = Node.upsert(%{canonical_id: "backlinks.b", kind: :document, title: "B"})
      {:ok, _edge} = Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :cites})

      output = capture_io(fn -> Backlinks.run(["backlinks.b"]) end)

      assert output =~ "backlinks.a"
      assert output =~ "cites"
    end

    test "reports no backlinks for an unreferenced node" do
      {:ok, _node} = Node.upsert(%{canonical_id: "backlinks.lonely", kind: :document, title: "L"})

      output = capture_io(fn -> Backlinks.run(["backlinks.lonely"]) end)

      assert output =~ "no backlinks"
    end

    test "supports --json output" do
      {:ok, a} = Node.upsert(%{canonical_id: "backlinks.json.a", kind: :document, title: "A"})
      {:ok, b} = Node.upsert(%{canonical_id: "backlinks.json.b", kind: :document, title: "B"})
      {:ok, _edge} = Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :cites})

      output = capture_io(fn -> Backlinks.run(["backlinks.json.b", "--json"]) end)

      assert {:ok, [entry]} = Jason.decode(output)
      assert entry["from"] == "backlinks.json.a"
    end
  end
end
