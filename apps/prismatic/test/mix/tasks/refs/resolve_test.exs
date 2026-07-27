defmodule Mix.Tasks.Refs.ResolveTest do
  use Prismatic.DataCase, async: true

  import ExUnit.CaptureIO

  alias Mix.Tasks.Refs.Resolve
  alias Prismatic.Evidence.Reference.Node

  describe "run/1" do
    test "prints the resolved node for a canonical id" do
      {:ok, _node} =
        Node.upsert(%{canonical_id: "resolve.doc.a", kind: :document, title: "Doc A"})

      output = capture_io(fn -> Resolve.run(["resolve.doc.a"]) end)

      assert output =~ "resolve.doc.a"
      assert output =~ "Doc A"
    end

    test "resolves via alias" do
      {:ok, node} = Node.upsert(%{canonical_id: "resolve.doc.b", kind: :document, title: "Doc B"})
      {:ok, _alias} = Node.add_alias(node, "old-doc-b-name")

      output = capture_io(fn -> Resolve.run(["old-doc-b-name"]) end)

      assert output =~ "resolve.doc.b"
    end

    test "supports --json output" do
      {:ok, _node} =
        Node.upsert(%{canonical_id: "resolve.doc.c", kind: :document, title: "Doc C"})

      output = capture_io(fn -> Resolve.run(["resolve.doc.c", "--json"]) end)

      assert {:ok, data} = Jason.decode(output)
      assert data["canonical_id"] == "resolve.doc.c"
    end
  end
end
