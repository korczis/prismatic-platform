defmodule Prismatic.MycelialHub.EventsTest do
  use ExUnit.Case, async: true

  alias Prismatic.MycelialHub.Events

  describe "event creation" do
    test "creates event with required fields" do
      event = Events.new(:mcp_tool_created, :mcp, :aiad, %{tool_name: "test"})

      assert event.id =~ "evt_"
      assert event.type == :mcp_tool_created
      assert event.source == :mcp
      assert event.target == :aiad
      assert event.payload == %{tool_name: "test"}
      assert event.version == "1.0.0"
      assert %DateTime{} = event.created_at
      assert is_nil(event.propagated_at)
    end

    test "generates unique IDs for each event" do
      event1 = Events.new(:mcp_tool_created, :mcp, :aiad, %{})
      event2 = Events.new(:mcp_tool_created, :mcp, :aiad, %{})

      assert event1.id != event2.id
    end

    test "initializes propagation metadata" do
      event = Events.new(:mcp_tool_created, :mcp, :aiad, %{})

      assert event.metadata.propagation_path == ["mcp"]
      assert MapSet.member?(event.metadata.visited_nodes, "mcp")
      assert event.metadata.max_hops == 10
      assert event.metadata.current_hop == 1
      assert %DateTime{} = event.metadata.timestamp
    end

    test "supports custom propagation path" do
      event =
        Events.new(
          :mcp_tool_created,
          :mcp,
          :aiad,
          %{},
          propagation_path: ["claude", "aiad"]
        )

      assert event.metadata.propagation_path == ["claude", "aiad", "mcp"]
      assert event.metadata.current_hop == 3
    end

    test "supports custom max hops" do
      event = Events.new(:mcp_tool_created, :mcp, :aiad, %{}, max_hops: 5)

      assert event.metadata.max_hops == 5
    end

    test "supports additional metadata" do
      event =
        Events.new(
          :mcp_tool_created,
          :mcp,
          :aiad,
          %{},
          metadata: %{custom_field: "value"}
        )

      assert event.metadata.custom_field == "value"
    end
  end

  describe "cycle detection" do
    test "detects cycle when target node already visited" do
      event = Events.new(:mcp_tool_created, :mcp, :aiad, %{})

      # Try to propagate back to mcp (already in path)
      assert Events.check_cycle(event, "mcp") == {:error, :cycle_detected}
    end

    test "allows propagation to unvisited nodes" do
      event = Events.new(:mcp_tool_created, :mcp, :aiad, %{})

      # Claude not yet visited
      assert Events.check_cycle(event, "claude") == {:ok, event}
    end

    test "detects max hops exceeded" do
      event = Events.new(:mcp_tool_created, :mcp, :aiad, %{}, max_hops: 2)

      # Manually set current hop to max
      event_at_max = %{event | metadata: %{event.metadata | current_hop: 2}}

      assert Events.check_cycle(event_at_max, "claude") == {:error, :max_hops_exceeded}
    end

    test "allows propagation below max hops" do
      event = Events.new(:mcp_tool_created, :mcp, :aiad, %{}, max_hops: 5)

      # Current hop 1, max 5 - should be ok
      assert Events.check_cycle(event, "claude") == {:ok, event}
    end
  end

  describe "hop tracking" do
    test "adds hop to propagation path" do
      event = Events.new(:mcp_tool_created, :mcp, :aiad, %{})
      updated = Events.add_hop(event, "aiad")

      assert updated.metadata.propagation_path == ["mcp", "aiad"]
      assert MapSet.member?(updated.metadata.visited_nodes, "aiad")
      assert updated.metadata.current_hop == 2
      assert %DateTime{} = updated.propagated_at
    end

    test "preserves existing hops" do
      event = Events.new(:mcp_tool_created, :mcp, :aiad, %{}, propagation_path: ["claude"])
      updated = Events.add_hop(event, "aiad")

      assert updated.metadata.propagation_path == ["claude", "mcp", "aiad"]
      assert updated.metadata.current_hop == 3
    end

    test "updates propagated_at timestamp" do
      event = Events.new(:mcp_tool_created, :mcp, :aiad, %{})
      assert is_nil(event.propagated_at)

      updated = Events.add_hop(event, "aiad")
      assert %DateTime{} = updated.propagated_at
    end
  end

  describe "eligibility for propagation" do
    test "event is eligible when below max hops" do
      event = Events.new(:mcp_tool_created, :mcp, :aiad, %{}, max_hops: 10)

      assert Events.eligible_for_propagation?(event) == true
    end

    test "event is not eligible when at max hops" do
      event = Events.new(:mcp_tool_created, :mcp, :aiad, %{}, max_hops: 2)
      event_at_max = %{event | metadata: %{event.metadata | current_hop: 2}}

      assert Events.eligible_for_propagation?(event_at_max) == false
    end

    test "event is not eligible when exceeding max hops" do
      event = Events.new(:mcp_tool_created, :mcp, :aiad, %{}, max_hops: 5)
      event_over_max = %{event | metadata: %{event.metadata | current_hop: 6}}

      assert Events.eligible_for_propagation?(event_over_max) == false
    end
  end

  describe "serialization" do
    test "converts event to map" do
      event = Events.new(:mcp_tool_created, :mcp, :aiad, %{tool_name: "test"})
      map = Events.to_map(event)

      assert Map.get(map, "id") == event.id
      assert Map.get(map, "type") == "mcp_tool_created"
      assert Map.get(map, "source") == "mcp"
      assert Map.get(map, "target") == "aiad"
      assert Map.get(map, "payload") == %{tool_name: "test"}
      assert Map.get(map, "version") == "1.0.0"
      assert is_binary(Map.get(map, "created_at"))
    end

    test "serializes visited nodes as list" do
      event = Events.new(:mcp_tool_created, :mcp, :aiad, %{})
      map = Events.to_map(event)

      assert is_list(Map.get(Map.get(map, "metadata"), "visited_nodes"))
      assert "mcp" in Map.get(Map.get(map, "metadata"), "visited_nodes")
    end

    test "serializes timestamps as ISO8601" do
      event = Events.new(:mcp_tool_created, :mcp, :aiad, %{})
      map = Events.to_map(event)

      assert is_binary(Map.get(map, "created_at"))
      assert String.contains?(Map.get(map, "created_at"), "T")
      assert String.contains?(Map.get(map, "created_at"), "Z")
    end
  end

  describe "deserialization" do
    test "creates event from map" do
      map = %{
        "id" => "evt_test123",
        "type" => "mcp_tool_created",
        "source" => "mcp",
        "target" => "aiad",
        "payload" => %{"tool_name" => "test"},
        "version" => "1.0.0"
      }

      {:ok, event} = Events.from_map(map)

      assert event.id == "evt_test123"
      assert event.type == :mcp_tool_created
      assert event.source == :mcp
      assert event.target == :aiad
      assert event.payload == %{"tool_name" => "test"}
      assert event.version == "1.0.0"
    end

    test "deserializes metadata" do
      map = %{
        "id" => "evt_test",
        "type" => "mcp_tool_created",
        "source" => "mcp",
        "target" => "aiad",
        "payload" => %{},
        "metadata" => %{
          "propagation_path" => ["mcp", "aiad"],
          "visited_nodes" => ["mcp", "aiad"],
          "max_hops" => 10,
          "current_hop" => 2
        }
      }

      {:ok, event} = Events.from_map(map)

      assert event.metadata.propagation_path == ["mcp", "aiad"]
      assert %MapSet{} = event.metadata.visited_nodes
      assert event.metadata.max_hops == 10
      assert event.metadata.current_hop == 2
    end

    test "parses ISO8601 timestamps" do
      timestamp = DateTime.utc_now() |> DateTime.to_iso8601()

      map = %{
        "id" => "evt_test",
        "type" => "mcp_tool_created",
        "source" => "mcp",
        "target" => "aiad",
        "payload" => %{},
        "created_at" => timestamp
      }

      {:ok, event} = Events.from_map(map)

      assert %DateTime{} = event.created_at
    end

    test "generates new ID if not provided" do
      map = %{
        "type" => "mcp_tool_created",
        "source" => "mcp",
        "target" => "aiad",
        "payload" => %{}
      }

      {:ok, event} = Events.from_map(map)

      assert is_binary(event.id)
      assert event.id =~ "evt_"
    end

    test "returns error for invalid event type" do
      map = %{
        "id" => "evt_test",
        "type" => "invalid_unknown_type",
        "source" => "mcp",
        "target" => "aiad",
        "payload" => %{}
      }

      assert {:error, {:invalid_event_type, "invalid_unknown_type"}} = Events.from_map(map)
    end

    test "returns error for invalid source system" do
      map = %{
        "id" => "evt_test",
        "type" => "mcp_tool_created",
        "source" => "completely_unknown_system",
        "target" => "aiad",
        "payload" => %{}
      }

      assert {:error, {:invalid_system, "completely_unknown_system"}} = Events.from_map(map)
    end
  end

  describe "round-trip serialization" do
    test "serializes and deserializes correctly" do
      original =
        Events.new(:mcp_tool_created, :mcp, :aiad, %{
          tool_name: "test",
          capabilities: [:storage, :coordination]
        })

      map = Events.to_map(original)
      {:ok, deserialized} = Events.from_map(map)

      assert deserialized.id == original.id
      assert deserialized.type == original.type
      assert deserialized.source == original.source
      assert deserialized.target == original.target
      assert deserialized.payload == original.payload
      assert deserialized.version == original.version
    end

    test "preserves propagation metadata" do
      original =
        Events.new(:mcp_tool_created, :mcp, :aiad, %{}, max_hops: 5)
        |> Events.add_hop("aiad")
        |> Events.add_hop("claude")

      map = Events.to_map(original)
      {:ok, deserialized} = Events.from_map(map)

      assert length(deserialized.metadata.propagation_path) ==
               length(original.metadata.propagation_path)

      assert deserialized.metadata.max_hops == original.metadata.max_hops
      assert deserialized.metadata.current_hop == original.metadata.current_hop
    end
  end
end
