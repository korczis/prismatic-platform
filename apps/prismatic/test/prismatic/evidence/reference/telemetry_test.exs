defmodule Prismatic.Evidence.Reference.TelemetryTest do
  use Prismatic.DataCase, async: false

  alias Prismatic.Evidence.Reference.{Edge, Node, Resolver, Telemetry}

  @events [
    [:prismatic, :reference_graph, :resolve, :stop],
    [:prismatic, :reference_graph, :edge, :created],
    [:prismatic, :reference_graph, :edge, :rejected],
    [:prismatic, :reference_graph, :traverse, :stop],
    [:prismatic, :reference_graph, :cycle_detected]
  ]

  setup do
    test_pid = self()
    handler_id = {__MODULE__, make_ref()}

    :telemetry.attach_many(
      handler_id,
      @events,
      fn event, measurements, metadata, _config ->
        send(test_pid, {event, make_ref(), measurements, metadata})
      end,
      nil
    )

    on_exit(fn -> :telemetry.detach(handler_id) end)
    :ok
  end

  describe "resolve telemetry" do
    test "Node.resolve/2 emits [:prismatic, :reference_graph, :resolve, :stop]" do
      {:ok, node} =
        Node.upsert(%{canonical_id: "telemetry.resolve.a", kind: :document, title: "T"})

      Node.resolve(node.canonical_id)

      assert_received {[:prismatic, :reference_graph, :resolve, :stop], _ref, measurements,
                       metadata}

      assert measurements.duration_native >= 0
      assert metadata.found == true
      assert metadata.identifier == node.canonical_id
    end

    test "a missed resolve reports found: false" do
      Node.resolve("telemetry.resolve.does-not-exist")

      assert_received {[:prismatic, :reference_graph, :resolve, :stop], _ref, _measurements,
                       metadata}

      assert metadata.found == false
    end
  end

  describe "edge telemetry" do
    test "Edge.create/1 success emits :created" do
      a = new_node!("telemetry.edge.a")
      b = new_node!("telemetry.edge.b")

      Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :cites})

      assert_received {[:prismatic, :reference_graph, :edge, :created], _ref, %{count: 1},
                       metadata}

      assert metadata.edge_type == :cites
    end

    test "Edge.create/1 rejection (self-loop) emits :rejected" do
      a = new_node!("telemetry.edge.selfloop")

      Edge.create(%{source_id: a.id, target_id: a.id, edge_type: :cites})

      assert_received {[:prismatic, :reference_graph, :edge, :rejected], _ref, %{count: 1},
                       metadata}

      assert metadata.reason == :self_loop
    end
  end

  describe "traverse telemetry" do
    test "Resolver.traverse/3 emits :stop with node/edge counts" do
      a = new_node!("telemetry.traverse.a")
      b = new_node!("telemetry.traverse.b")
      {:ok, _} = Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :cites})

      Resolver.traverse(a.id, :outgoing)

      assert_received {[:prismatic, :reference_graph, :traverse, :stop], _ref, measurements,
                       metadata}

      assert measurements.node_count == 2
      assert measurements.edge_count == 1
      assert metadata.truncated == false
    end
  end

  describe "cycle_detected telemetry" do
    test "Resolver.find_cycles/2 emits :cycle_detected only when a cycle exists" do
      a = new_node!("telemetry.cycle.a")
      b = new_node!("telemetry.cycle.b")
      {:ok, _} = Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :depends_on})
      {:ok, _} = Edge.create(%{source_id: b.id, target_id: a.id, edge_type: :depends_on})

      Resolver.find_cycles(:depends_on)

      assert_received {[:prismatic, :reference_graph, :cycle_detected], _ref, %{cycle_count: 1},
                       metadata}

      assert metadata.edge_type == :depends_on
    end
  end

  describe "attach/0 and detach/0" do
    test "attach/0 is idempotent and detach/0 removes the handler" do
      assert Telemetry.attach() == :ok
      assert Telemetry.attach() == :ok
      assert Telemetry.detach() == :ok
      assert Telemetry.detach() == :ok
    end
  end

  defp new_node!(canonical_id, kind \\ :document) do
    {:ok, node} = Node.upsert(%{canonical_id: canonical_id, kind: kind, title: canonical_id})
    node
  end
end
