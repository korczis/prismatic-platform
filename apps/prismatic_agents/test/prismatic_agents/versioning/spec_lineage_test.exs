defmodule PrismaticAgents.Versioning.SpecLineageTest do
  @moduledoc """
  Comprehensive tests for the SpecLineage module.

  Tests lineage tracking, version ancestry, descendants,
  and evolution metadata.
  """

  use ExUnit.Case, async: false

  alias PrismaticAgents.Versioning.SpecLineage

  @test_lineage_file ".aiad/agent-lineage.json"

  setup do
    # Backup existing lineage file if it exists
    backup_path = "#{@test_lineage_file}.backup"

    if File.exists?(@test_lineage_file) do
      File.rename(@test_lineage_file, backup_path)
    end

    on_exit(fn ->
      # Restore backup if it exists
      if File.exists?(backup_path) do
        File.rename(backup_path, @test_lineage_file)
      else
        File.rm(@test_lineage_file)
      end
    end)

    :ok
  end

  describe "initialize/0" do
    test "creates lineage file if it doesn't exist" do
      # Initialize creates the default lineage file
      assert :ok = SpecLineage.initialize()
    end

    test "returns :ok if file already exists" do
      :ok = SpecLineage.initialize()
      assert :ok = SpecLineage.initialize()
    end
  end

  describe "record_evolution/4" do
    test "records first evolution for new agent" do
      :ok = SpecLineage.initialize()

      assert :ok =
               SpecLineage.record_evolution("test-agent", "1.0.0", "1.1.0", %{
                 reason: "Test evolution",
                 breaking_changes: []
               })

      {:ok, lineage} = SpecLineage.get_lineage("test-agent")
      assert length(lineage) == 2
    end

    test "records evolution with breaking changes" do
      :ok = SpecLineage.initialize()

      assert :ok =
               SpecLineage.record_evolution("test-agent", "1.0.0", "2.0.0", %{
                 reason: "Major upgrade",
                 breaking_changes: ["Changed API", "Removed tool"],
                 bump_type: :major
               })

      {:ok, lineage} = SpecLineage.get_lineage("test-agent")
      latest = List.last(lineage)

      assert latest["version"] == "2.0.0"
      assert latest["parent"] == "1.0.0"
      assert latest["breaking_changes"] == ["Changed API", "Removed tool"]
    end

    test "tracks rollback metadata" do
      :ok = SpecLineage.initialize()

      assert :ok =
               SpecLineage.record_evolution("test-agent", "2.0.0", "2.0.1", %{
                 reason: "Rollback to 1.0.0",
                 rollback_from: "2.0.0",
                 rollback_to: "1.0.0"
               })

      {:ok, lineage} = SpecLineage.get_lineage("test-agent")
      latest = List.last(lineage)

      assert latest["rollback_from"] == "2.0.0"
      assert latest["rollback_to"] == "1.0.0"
    end
  end

  describe "record_snapshot/3" do
    test "records snapshot with checksum" do
      :ok = SpecLineage.initialize()

      checksum = "abc123def456"
      assert :ok = SpecLineage.record_snapshot("test-agent", "1.0.0", checksum)

      {:ok, entry} = SpecLineage.get_version_entry("test-agent", "1.0.0")
      assert entry["checksum"] == checksum
    end

    test "creates initial entry if agent doesn't exist" do
      :ok = SpecLineage.initialize()

      checksum = "xyz789"
      assert :ok = SpecLineage.record_snapshot("new-agent", "1.0.0", checksum)

      {:ok, lineage} = SpecLineage.get_lineage("new-agent")
      assert length(lineage) == 1
      assert hd(lineage)["version"] == "1.0.0"
      assert hd(lineage)["checksum"] == checksum
    end
  end

  describe "get_lineage/1" do
    test "returns empty list for non-existent agent" do
      :ok = SpecLineage.initialize()
      assert {:ok, []} = SpecLineage.get_lineage("non-existent")
    end

    test "returns all versions in order" do
      :ok = SpecLineage.initialize()

      SpecLineage.record_evolution("test-agent", nil, "1.0.0", %{reason: "Initial"})
      SpecLineage.record_evolution("test-agent", "1.0.0", "1.1.0", %{reason: "Minor"})
      SpecLineage.record_evolution("test-agent", "1.1.0", "2.0.0", %{reason: "Major"})

      {:ok, lineage} = SpecLineage.get_lineage("test-agent")
      versions = Enum.map(lineage, & &1["version"])

      assert "1.0.0" in versions
      assert "1.1.0" in versions
      assert "2.0.0" in versions
    end
  end

  describe "get_current_version/1" do
    test "returns :not_found for non-existent agent" do
      :ok = SpecLineage.initialize()
      assert {:error, :not_found} = SpecLineage.get_current_version("non-existent")
    end

    test "returns current version after evolutions" do
      :ok = SpecLineage.initialize()

      SpecLineage.record_evolution("test-agent", "1.0.0", "2.0.0", %{reason: "Test"})

      assert {:ok, "2.0.0"} = SpecLineage.get_current_version("test-agent")
    end
  end

  describe "get_version_entry/2" do
    test "returns :not_found for non-existent version" do
      :ok = SpecLineage.initialize()
      assert {:error, :not_found} = SpecLineage.get_version_entry("test-agent", "99.0.0")
    end

    test "returns version entry with all metadata" do
      :ok = SpecLineage.initialize()

      SpecLineage.record_evolution("test-agent", nil, "1.0.0", %{
        reason: "Initial version",
        breaking_changes: []
      })

      {:ok, entry} = SpecLineage.get_version_entry("test-agent", "1.0.0")

      assert entry["version"] == "1.0.0"
      assert is_binary(entry["created_at"])
      assert is_binary(entry["reason"])
    end
  end

  describe "get_ancestors/2" do
    test "returns empty list for root version" do
      :ok = SpecLineage.initialize()

      SpecLineage.record_evolution("test-agent", nil, "1.0.0", %{reason: "Initial"})

      {:ok, ancestors} = SpecLineage.get_ancestors("test-agent", "1.0.0")
      assert ancestors == []
    end

    test "returns complete ancestor chain" do
      :ok = SpecLineage.initialize()

      SpecLineage.record_evolution("test-agent", nil, "1.0.0", %{reason: "v1"})
      SpecLineage.record_evolution("test-agent", "1.0.0", "1.1.0", %{reason: "v1.1"})
      SpecLineage.record_evolution("test-agent", "1.1.0", "2.0.0", %{reason: "v2"})

      {:ok, ancestors} = SpecLineage.get_ancestors("test-agent", "2.0.0")

      # Ancestors should include both parent versions (order may vary)
      assert "1.0.0" in ancestors
      assert "1.1.0" in ancestors
      assert length(ancestors) == 2
    end
  end

  describe "get_descendants/2" do
    test "returns empty list for latest version" do
      :ok = SpecLineage.initialize()

      SpecLineage.record_evolution("test-agent", nil, "1.0.0", %{reason: "Only version"})

      {:ok, descendants} = SpecLineage.get_descendants("test-agent", "1.0.0")
      assert descendants == []
    end

    test "returns all descendants" do
      :ok = SpecLineage.initialize()

      SpecLineage.record_evolution("test-agent", nil, "1.0.0", %{reason: "v1"})
      SpecLineage.record_evolution("test-agent", "1.0.0", "1.1.0", %{reason: "v1.1"})
      SpecLineage.record_evolution("test-agent", "1.0.0", "1.0.1", %{reason: "v1.0.1"})
      SpecLineage.record_evolution("test-agent", "1.1.0", "2.0.0", %{reason: "v2"})

      {:ok, descendants} = SpecLineage.get_descendants("test-agent", "1.0.0")

      assert "1.1.0" in descendants
      assert "1.0.1" in descendants
      assert "2.0.0" in descendants
    end
  end

  describe "list_agents/0" do
    test "returns empty list when no agents" do
      :ok = SpecLineage.initialize()
      assert {:ok, []} = SpecLineage.list_agents()
    end

    test "returns all agents with versions" do
      :ok = SpecLineage.initialize()

      SpecLineage.record_evolution("agent-a", nil, "1.0.0", %{reason: "A"})
      SpecLineage.record_evolution("agent-b", nil, "1.0.0", %{reason: "B"})
      SpecLineage.record_evolution("agent-c", nil, "1.0.0", %{reason: "C"})

      {:ok, agents} = SpecLineage.list_agents()

      assert length(agents) == 3
      assert "agent-a" in agents
      assert "agent-b" in agents
      assert "agent-c" in agents
    end
  end

  describe "get_statistics/0" do
    test "returns correct statistics" do
      :ok = SpecLineage.initialize()

      SpecLineage.record_evolution("agent-a", nil, "1.0.0", %{reason: "A v1"})
      SpecLineage.record_evolution("agent-a", "1.0.0", "2.0.0", %{reason: "A v2"})
      SpecLineage.record_evolution("agent-b", nil, "1.0.0", %{reason: "B v1"})

      {:ok, stats} = SpecLineage.get_statistics()

      assert stats.total_agents == 2
      assert stats.total_versions >= 3
      assert stats.agents_with_multiple_versions == 1
      assert is_binary(stats.last_updated)
    end
  end
end
