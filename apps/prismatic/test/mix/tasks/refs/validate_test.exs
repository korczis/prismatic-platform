defmodule Mix.Tasks.Refs.ValidateTest do
  use Prismatic.DataCase, async: true

  import ExUnit.CaptureIO

  alias Mix.Tasks.Refs.Validate
  alias Prismatic.Evidence.Reference.{Edge, Node}

  describe "run/1" do
    test "reports OK for an internally consistent graph with no orphans" do
      {:ok, a} = Node.upsert(%{canonical_id: "validate.a", kind: :document, title: "A"})
      {:ok, b} = Node.upsert(%{canonical_id: "validate.b", kind: :document, title: "B"})
      {:ok, _edge} = Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :cites})

      output = capture_io(fn -> Validate.run([]) end)

      assert output =~ "OK"
    end

    test "--allow-orphans skips the orphan check" do
      {:ok, _orphan} =
        Node.upsert(%{canonical_id: "validate.orphan", kind: :document, title: "O"})

      output = capture_io(fn -> Validate.run(["--allow-orphans"]) end)

      assert output =~ "OK"
    end

    test "supports --json output on success" do
      {:ok, a} = Node.upsert(%{canonical_id: "validate.json.a", kind: :document, title: "A"})
      {:ok, b} = Node.upsert(%{canonical_id: "validate.json.b", kind: :document, title: "B"})
      {:ok, _edge} = Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :cites})

      output = capture_io(fn -> Validate.run(["--json"]) end)

      assert {:ok, %{"errors" => [], "error_count" => 0}} = Jason.decode(output)
    end
  end
end
