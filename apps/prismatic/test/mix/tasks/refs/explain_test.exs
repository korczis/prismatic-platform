defmodule Mix.Tasks.Refs.ExplainTest do
  use Prismatic.DataCase, async: true

  import ExUnit.CaptureIO

  alias Mix.Tasks.Refs.Explain
  alias Prismatic.Evidence.Reference.{Edge, Node}

  describe "run/1" do
    test "reports the shortest path between two connected nodes" do
      a = new_node!("explain.a")
      b = new_node!("explain.b")
      c = new_node!("explain.c")
      {:ok, _} = Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :cites})
      {:ok, _} = Edge.create(%{source_id: b.id, target_id: c.id, edge_type: :cites})

      output = capture_io(fn -> Explain.run(["explain.a", "explain.c"]) end)

      assert output =~ "2 hop"
    end

    test "reports no path when none exists within depth" do
      _a = new_node!("explain.isolated.a")
      _b = new_node!("explain.isolated.b")

      output =
        capture_io(fn ->
          Explain.run(["explain.isolated.a", "explain.isolated.b", "--depth=2"])
        end)

      assert output =~ "no path found"
    end

    test "supports --json output" do
      a = new_node!("explain.json.a")
      b = new_node!("explain.json.b")
      {:ok, _} = Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :cites})

      output = capture_io(fn -> Explain.run(["explain.json.a", "explain.json.b", "--json"]) end)

      assert {:ok, %{"connected" => true, "steps" => [%{"edge_type" => "cites"}]}} =
               Jason.decode(output)
    end
  end

  defp new_node!(canonical_id, kind \\ :document) do
    {:ok, node} = Node.upsert(%{canonical_id: canonical_id, kind: kind, title: canonical_id})
    node
  end
end
