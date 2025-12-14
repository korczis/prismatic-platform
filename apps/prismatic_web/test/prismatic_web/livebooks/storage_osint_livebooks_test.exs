defmodule PrismaticWeb.StorageOsintLivebooksTest do
  @moduledoc """
  Comprehensive test suite for Livebook files covering Storage & OSINT features.

  Tests Livebook files for features F021-F040:
  - F021: ETS Cache Dashboard
  - F022: PostgreSQL Adapter Dashboard
  - F023: Meilisearch Adapter Dashboard
  - F024: KuzuDB Adapter Dashboard
  - F025: Redis Adapter Dashboard
  - F026: Storage Adapter Health Monitoring
  - F027: Adapter Performance Metrics
  - F028: Storage Configuration Manager
  - F029: Data Migration Dashboard
  - F030: Storage Capacity Planning
  - F031: Backup Management
  - F032: Replication Monitor
  - F033: Storage Analytics
  - F034: Query Performance Analyzer
  - F035: Storage Optimization Tools
  - F036: OSINT Investigation Dashboard
  - F037: Email Investigation
  - F038: Person Profile OSINT
  - F039: Relationship Graph
  - F040: Investigation Timeline
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.LivebookTestHelper

  @livebook_base_path "livebooks/features"

  describe "F021: ETS Cache Dashboard Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f021_ets_cache_dashboard.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.exists
      assert livebook.valid
    end

    test "contains ETS adapter sections" do
      {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert Enum.any?(livebook.sections, &String.contains?(&1, "ETS"))
    end
  end

  describe "F022: PostgreSQL Adapter Dashboard Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f022_postgresql_dashboard.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end

    test "contains database adapter sections" do
      {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert Enum.any?(livebook.sections, &String.contains?(&1, "PostgreSQL"))
    end
  end

  describe "F023: Meilisearch Adapter Dashboard Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f023_meilisearch_dashboard.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end

    test "contains search adapter sections" do
      {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert Enum.any?(livebook.sections, &String.contains?(&1, "Meilisearch"))
    end
  end

  describe "F024: KuzuDB Adapter Dashboard Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f024_kuzudb_dashboard.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end

    test "contains graph database sections" do
      {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert Enum.any?(livebook.sections, &String.contains?(&1, "Kuzu"))
    end
  end

  describe "F025: Redis Adapter Dashboard Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f025_redis_dashboard.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end
  end

  describe "F026: Storage Adapter Health Monitoring Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f026_adapter_health.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end
  end

  describe "F027: Adapter Performance Metrics Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f027_adapter_performance.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end
  end

  describe "F028: Storage Configuration Manager Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f028_storage_config.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end
  end

  describe "F029: Data Migration Dashboard Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f029_migration_dashboard.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end

    test "contains migration workflow sections" do
      {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert Enum.any?(livebook.sections, &String.contains?(&1, "Migration"))
    end
  end

  describe "F030: Storage Capacity Planning Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f030_capacity_planning.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end
  end

  describe "F031: Backup Management Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f031_backup_management.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end
  end

  describe "F032: Replication Monitor Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f032_replication_monitor.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end
  end

  describe "F033: Storage Analytics Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f033_storage_analytics.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end
  end

  describe "F034: Query Performance Analyzer Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f034_query_performance.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end
  end

  describe "F035: Storage Optimization Tools Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f035_storage_optimization.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end
  end

  describe "F036: OSINT Investigation Dashboard Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f036_osint_dashboard.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end

    test "contains OSINT investigation sections" do
      {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert Enum.any?(livebook.sections, &String.contains?(&1, "OSINT"))
    end
  end

  describe "F037: Email Investigation Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f037_email_investigation.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end

    test "contains email OSINT sections" do
      {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert Enum.any?(livebook.sections, &String.contains?(&1, "Email"))
    end
  end

  describe "F038: Person Profile OSINT Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f038_person_profile.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end

    test "contains person profiling sections" do
      {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert Enum.any?(livebook.sections, &String.contains?(&1, "Profile"))
    end
  end

  describe "F039: Relationship Graph Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f039_relationship_graph.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end

    test "contains graph visualization sections" do
      {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert Enum.any?(livebook.sections, &String.contains?(&1, "Graph"))
    end
  end

  describe "F040: Investigation Timeline Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f040_investigation_timeline.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end

    test "contains timeline visualization sections" do
      {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert Enum.any?(livebook.sections, &String.contains?(&1, "Timeline"))
    end
  end

  describe "Integration: Storage Adapter Livebook Consistency" do
    test "all storage adapter livebooks use consistent patterns" do
      adapter_livebooks = [
        "f021_ets_cache_dashboard.livemd",
        "f022_postgresql_dashboard.livemd",
        "f023_meilisearch_dashboard.livemd",
        "f024_kuzudb_dashboard.livemd",
        "f025_redis_dashboard.livemd"
      ]

      parsed_livebooks =
        adapter_livebooks
        |> Enum.map(&Path.join(@livebook_base_path, &1))
        |> Enum.map(&LivebookTestHelper.parse_livebook/1)
        |> Enum.filter(& &1.exists)

      # All adapter livebooks should have similar section structures
      Enum.each(parsed_livebooks, fn livebook ->
        sections = livebook.sections
        assert Enum.any?(sections, &String.contains?(&1, "Setup"))
        assert !Enum.empty?(livebook.code_cells)
      end)
    end
  end

  describe "Integration: OSINT Livebook Workflow" do
    test "OSINT livebooks follow investigation workflow" do
      osint_livebooks = [
        "f036_osint_dashboard.livemd",
        "f037_email_investigation.livemd",
        "f038_person_profile.livemd",
        "f039_relationship_graph.livemd",
        "f040_investigation_timeline.livemd"
      ]

      parsed_livebooks =
        osint_livebooks
        |> Enum.map(&Path.join(@livebook_base_path, &1))
        |> Enum.map(&LivebookTestHelper.parse_livebook/1)
        |> Enum.filter(& &1.exists)

      # All OSINT livebooks should have investigation-related sections
      Enum.each(parsed_livebooks, fn livebook ->
        assert !Enum.empty?(livebook.code_cells)
        assert livebook.valid
      end)
    end
  end
end
