defmodule PrismaticCore.Schema.Agent.RegistryTest do
  use ExUnit.Case, async: true

  alias PrismaticCore.Schema.Agent.Registry

  @valid_attrs %{
    name: "test-agent-001",
    type: "osint_specialist",
    capabilities: ["web_scraping", "data_analysis"],
    status: :active,
    node: "nonode@nohost"
  }

  describe "changeset/2" do
    test "creates valid changeset with valid attributes" do
      changeset = Registry.changeset(%Registry{}, @valid_attrs)
      assert changeset.valid?
    end

    test "requires name and type" do
      changeset = Registry.changeset(%Registry{}, %{})
      refute changeset.valid?
      errors = errors_on(changeset)
      assert errors[:name]
      assert errors[:type]
    end

    test "validates name length" do
      # Too short
      changeset = Registry.changeset(%Registry{}, %{@valid_attrs | name: ""})
      refute changeset.valid?

      # Too long (> 255 chars)
      long_name = String.duplicate("a", 256)
      changeset = Registry.changeset(%Registry{}, %{@valid_attrs | name: long_name})
      refute changeset.valid?
    end

    test "validates type length" do
      # Too short
      changeset = Registry.changeset(%Registry{}, %{@valid_attrs | type: ""})
      refute changeset.valid?

      # Too long (> 100 chars)
      long_type = String.duplicate("a", 101)
      changeset = Registry.changeset(%Registry{}, %{@valid_attrs | type: long_type})
      refute changeset.valid?
    end

    test "validates capabilities are strings" do
      changeset = Registry.changeset(%Registry{}, %{@valid_attrs | capabilities: [1, 2, 3]})
      refute changeset.valid?
    end

    test "accepts empty capabilities list" do
      changeset = Registry.changeset(%Registry{}, %{@valid_attrs | capabilities: []})
      assert changeset.valid?
    end

    test "validates metadata is a map" do
      changeset = Registry.changeset(%Registry{}, Map.put(@valid_attrs, :metadata, "invalid"))
      refute changeset.valid?
    end

    test "default status is :idle" do
      changeset = Registry.changeset(%Registry{}, Map.drop(@valid_attrs, [:status]))
      assert Ecto.Changeset.get_field(changeset, :status) == :idle
    end

    test "trims whitespace from name, type, and node" do
      attrs = %{@valid_attrs | name: "  agent  ", type: " specialist ", node: " node@host "}
      changeset = Registry.changeset(%Registry{}, attrs)
      assert Ecto.Changeset.get_change(changeset, :name) == "agent"
      assert Ecto.Changeset.get_change(changeset, :type) == "specialist"
      assert Ecto.Changeset.get_change(changeset, :node) == "node@host"
    end
  end

  describe "status_changeset/3" do
    test "updates status with heartbeat" do
      agent = %Registry{status: :idle}
      changeset = Registry.status_changeset(agent, :active)
      assert changeset.valid?
      assert Ecto.Changeset.get_change(changeset, :status) == :active
      assert Ecto.Changeset.get_change(changeset, :last_heartbeat)
    end

    test "uses provided timestamp" do
      agent = %Registry{status: :idle}
      timestamp = ~U[2024-01-01 12:00:00.000000Z]
      changeset = Registry.status_changeset(agent, :active, timestamp)
      assert Ecto.Changeset.get_change(changeset, :last_heartbeat) == timestamp
    end
  end

  describe "heartbeat_changeset/2" do
    test "updates heartbeat timestamp" do
      agent = %Registry{}
      changeset = Registry.heartbeat_changeset(agent)
      assert changeset.valid?
      assert Ecto.Changeset.get_change(changeset, :last_heartbeat)
    end

    test "uses provided timestamp" do
      agent = %Registry{}
      timestamp = ~U[2024-01-01 12:00:00.000000Z]
      changeset = Registry.heartbeat_changeset(agent, timestamp)
      assert Ecto.Changeset.get_change(changeset, :last_heartbeat) == timestamp
    end
  end

  describe "register/4" do
    test "creates registration changeset" do
      pid = self()
      changeset = Registry.register("agent-001", "analyst", pid)
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :name) == "agent-001"
      assert Ecto.Changeset.get_field(changeset, :type) == "analyst"
      assert Ecto.Changeset.get_field(changeset, :status) == :active
    end

    test "accepts capabilities option" do
      pid = self()
      changeset = Registry.register("agent-001", "analyst", pid, capabilities: ["analysis"])
      assert Ecto.Changeset.get_field(changeset, :capabilities) == ["analysis"]
    end

    test "accepts metadata option" do
      pid = self()
      changeset = Registry.register("agent-001", "analyst", pid, metadata: %{priority: 1})
      assert Ecto.Changeset.get_field(changeset, :metadata) == %{priority: 1}
    end
  end

  describe "deterministic_id/2" do
    test "generates consistent UUID for same name and node" do
      id1 = Registry.deterministic_id("agent-001", "node@host")
      id2 = Registry.deterministic_id("agent-001", "node@host")
      assert id1 == id2
    end

    test "generates different UUIDs for different names" do
      id1 = Registry.deterministic_id("agent-001", "node@host")
      id2 = Registry.deterministic_id("agent-002", "node@host")
      refute id1 == id2
    end

    test "generates different UUIDs for different nodes" do
      id1 = Registry.deterministic_id("agent-001", "node1@host")
      id2 = Registry.deterministic_id("agent-001", "node2@host")
      refute id1 == id2
    end

    test "returns valid UUID format" do
      id = Registry.deterministic_id("agent-001", "node@host")
      assert {:ok, _} = Ecto.UUID.cast(id)
    end
  end

  describe "alive?/2" do
    test "returns false if no heartbeat" do
      agent = %Registry{last_heartbeat: nil}
      refute Registry.alive?(agent)
    end

    test "returns true if heartbeat is recent" do
      agent = %Registry{last_heartbeat: DateTime.utc_now()}
      assert Registry.alive?(agent)
    end

    test "returns false if heartbeat is too old" do
      old_heartbeat = DateTime.utc_now() |> DateTime.add(-120, :second)
      agent = %Registry{last_heartbeat: old_heartbeat}
      refute Registry.alive?(agent, 60)
    end

    test "respects custom timeout" do
      old_heartbeat = DateTime.utc_now() |> DateTime.add(-30, :second)
      agent = %Registry{last_heartbeat: old_heartbeat}
      assert Registry.alive?(agent, 60)
      refute Registry.alive?(agent, 20)
    end
  end

  describe "statuses/0" do
    test "returns all valid statuses" do
      statuses = Registry.statuses()
      assert :active in statuses
      assert :busy in statuses
      assert :idle in statuses
      assert :error in statuses
      assert :stopped in statuses
      assert length(statuses) == 5
    end
  end

  describe "with_capability/2" do
    test "filters agents by capability" do
      agents = [
        %Registry{name: "a1", capabilities: ["web_scraping"]},
        %Registry{name: "a2", capabilities: ["data_analysis"]},
        %Registry{name: "a3", capabilities: ["web_scraping", "data_analysis"]}
      ]

      result = Registry.with_capability(agents, "web_scraping")
      assert length(result) == 2
      assert Enum.all?(result, fn a -> "web_scraping" in a.capabilities end)
    end

    test "returns empty list if no agents have capability" do
      agents = [
        %Registry{name: "a1", capabilities: ["web_scraping"]}
      ]

      assert [] = Registry.with_capability(agents, "unknown")
    end
  end

  describe "with_status/2" do
    test "filters agents by status" do
      agents = [
        %Registry{name: "a1", status: :active},
        %Registry{name: "a2", status: :busy},
        %Registry{name: "a3", status: :active}
      ]

      result = Registry.with_status(agents, :active)
      assert length(result) == 2
      assert Enum.all?(result, fn a -> a.status == :active end)
    end
  end

  describe "with_type/2" do
    test "filters agents by type" do
      agents = [
        %Registry{name: "a1", type: "analyst"},
        %Registry{name: "a2", type: "collector"},
        %Registry{name: "a3", type: "analyst"}
      ]

      result = Registry.with_type(agents, "analyst")
      assert length(result) == 2
      assert Enum.all?(result, fn a -> a.type == "analyst" end)
    end
  end

  describe "count_by_status/1" do
    test "counts agents by status" do
      agents = [
        %Registry{status: :active},
        %Registry{status: :busy},
        %Registry{status: :active},
        %Registry{status: :idle}
      ]

      counts = Registry.count_by_status(agents)
      assert counts[:active] == 2
      assert counts[:busy] == 1
      assert counts[:idle] == 1
    end

    test "returns empty map for empty list" do
      assert %{} = Registry.count_by_status([])
    end
  end

  # Helper to extract errors from changeset
  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Enum.reduce(opts, msg, fn {key, value}, acc ->
        String.replace(acc, "%{#{key}}", to_string(value))
      end)
    end)
  end
end
