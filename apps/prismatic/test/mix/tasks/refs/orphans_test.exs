defmodule Mix.Tasks.Refs.OrphansTest do
  use Prismatic.DataCase, async: true

  import ExUnit.CaptureIO

  alias Mix.Tasks.Refs.Orphans
  alias Prismatic.Evidence.Reference.{Edge, Node}

  describe "run/1" do
    test "lists nodes with no edges" do
      {:ok, orphan} =
        Node.upsert(%{canonical_id: "orphans.lonely", kind: :document, title: "Lonely"})

      {:ok, a} = Node.upsert(%{canonical_id: "orphans.a", kind: :document, title: "A"})
      {:ok, b} = Node.upsert(%{canonical_id: "orphans.b", kind: :document, title: "B"})
      {:ok, _edge} = Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :cites})

      output = capture_io(fn -> Orphans.run([]) end)

      assert output =~ orphan.canonical_id
      refute output =~ "orphans.a "
    end

    test "filters by --kind" do
      {:ok, _doc_orphan} =
        Node.upsert(%{canonical_id: "orphans.kind.doc", kind: :document, title: "D"})

      {:ok, _mod_orphan} =
        Node.upsert(%{canonical_id: "orphans.kind.mod", kind: :module, title: "M"})

      output = capture_io(fn -> Orphans.run(["--kind=document"]) end)

      assert output =~ "orphans.kind.doc"
      refute output =~ "orphans.kind.mod"
    end

    test "supports --json output" do
      {:ok, orphan} = Node.upsert(%{canonical_id: "orphans.json", kind: :document, title: "J"})

      output = capture_io(fn -> Orphans.run(["--json"]) end)

      assert {:ok, entries} = Jason.decode(output)
      assert Enum.any?(entries, &(&1["canonical_id"] == orphan.canonical_id))
    end
  end
end
