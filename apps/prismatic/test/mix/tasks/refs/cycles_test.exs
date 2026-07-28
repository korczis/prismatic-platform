defmodule Mix.Tasks.Refs.CyclesTest do
  use Prismatic.DataCase, async: true

  import ExUnit.CaptureIO

  alias Mix.Tasks.Refs.Cycles
  alias Prismatic.Evidence.Reference.{Edge, Node}

  describe "run/1" do
    test "reports no cycles for an acyclic graph" do
      a = new_node!("cycles.cli.a")
      b = new_node!("cycles.cli.b")
      {:ok, _} = Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :depends_on})

      output = capture_io(fn -> Cycles.run([]) end)

      assert output =~ "no cycles found"
    end

    test "reports a :detect-policy cycle as a warning and exits 0" do
      a = new_node!("cycles.cli.warn.a")
      b = new_node!("cycles.cli.warn.b")
      {:ok, _} = Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :depends_on})
      {:ok, _} = Edge.create(%{source_id: b.id, target_id: a.id, edge_type: :depends_on})

      output = capture_io(fn -> Cycles.run([]) end)

      assert output =~ "WARNING"
      assert output =~ "depends_on"
    end

    test "supports --json output" do
      a = new_node!("cycles.cli.json.a")
      b = new_node!("cycles.cli.json.b")
      {:ok, _} = Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :depends_on})
      {:ok, _} = Edge.create(%{source_id: b.id, target_id: a.id, edge_type: :depends_on})

      output = capture_io(fn -> Cycles.run(["--json"]) end)

      assert {:ok, [%{"edge_type" => "depends_on", "cycle_count" => 1}]} = Jason.decode(output)
    end
  end

  defp new_node!(canonical_id, kind \\ :document) do
    {:ok, node} = Node.upsert(%{canonical_id: canonical_id, kind: kind, title: canonical_id})
    node
  end
end
