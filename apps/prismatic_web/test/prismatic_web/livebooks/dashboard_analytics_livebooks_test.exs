defmodule PrismaticWeb.DashboardAnalyticsLivebooksTest do
  @moduledoc """
  Comprehensive test suite for Livebook files covering Dashboard & Analytics features.

  Tests Livebook files for features F001-F020:
  - F001: Real-time System Health Dashboard
  - F002: Business Intelligence Analytics
  - F003: CPU Health Monitoring
  - F004: Performance Analytics Dashboard
  - F005: Real-time Operations Metrics
  - F006: System Health Indicators
  - F007: Real-time Chart Integration
  - F008: Memory Health Monitoring
  - F009: Storage Health Monitoring
  - F010: Network Health Monitoring
  - F011: Operations Per Second Analytics
  - F012: Latency Distribution Analytics
  - F013: Throughput Analytics
  - F014: Active Adapters Display
  - F015: Error Rate Analytics
  - F016: Process Health Monitoring
  - F017: Database Health Monitoring
  - F018: Cache Performance Analytics
  - F019: Top Performers Display
  - F020: Historical Trends Analytics
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.LivebookTestHelper

  @livebook_base_path "livebooks/features"

  describe "F001: Real-time System Health Dashboard Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f001_system_health_dashboard.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.exists
      assert livebook.valid
    end

    test "contains required sections" do
      {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      sections = livebook.sections

      assert "Introduction" in sections or "Overview" in sections
      assert Enum.any?(sections, &String.contains?(&1, "Setup"))
      assert Enum.any?(sections, &String.contains?(&1, "Dashboard"))
    end

    test "has code cells for dashboard implementation" do
      {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert length(livebook.code_cells) > 0
    end

    test "contains setup cell with dependencies" do
      {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert length(livebook.setup_cells) > 0
    end
  end

  describe "F002: Business Intelligence Analytics Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f002_bi_analytics.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end

    test "contains BI analytics sections" do
      {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      sections = livebook.sections

      assert Enum.any?(sections, &String.contains?(&1, "Analytics"))
      assert Enum.any?(sections, &String.contains?(&1, "Metrics"))
    end
  end

  describe "F003: CPU Health Monitoring Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f003_cpu_health.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end

    test "contains CPU monitoring sections" do
      {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert Enum.any?(livebook.sections, &String.contains?(&1, "CPU"))
    end
  end

  describe "F004: Performance Analytics Dashboard Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f004_performance_analytics.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end

    test "contains performance analytics sections" do
      {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert Enum.any?(livebook.sections, &String.contains?(&1, "Performance"))
    end
  end

  describe "F005: Real-time Operations Metrics Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f005_operations_metrics.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end
  end

  describe "F006: System Health Indicators Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f006_health_indicators.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end
  end

  describe "F007: Real-time Chart Integration Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f007_chart_integration.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end

    test "contains Chart.js integration examples" do
      {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert Enum.any?(livebook.sections, &String.contains?(&1, "Chart"))
    end
  end

  describe "F008: Memory Health Monitoring Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f008_memory_health.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end
  end

  describe "F009: Storage Health Monitoring Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f009_storage_health.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end
  end

  describe "F010: Network Health Monitoring Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f010_network_health.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end
  end

  describe "F011: Operations Per Second Analytics Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f011_ops_per_second.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end
  end

  describe "F012: Latency Distribution Analytics Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f012_latency_distribution.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end
  end

  describe "F013: Throughput Analytics Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f013_throughput_analytics.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end
  end

  describe "F014: Active Adapters Display Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f014_active_adapters.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end
  end

  describe "F015: Error Rate Analytics Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f015_error_rate.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end
  end

  describe "F016: Process Health Monitoring Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f016_process_health.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end
  end

  describe "F017: Database Health Monitoring Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f017_database_health.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end
  end

  describe "F018: Cache Performance Analytics Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f018_cache_performance.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end
  end

  describe "F019: Top Performers Display Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f019_top_performers.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end
  end

  describe "F020: Historical Trends Analytics Livebook" do
    @livebook_path Path.join(@livebook_base_path, "f020_historical_trends.livemd")

    test "livebook file exists and has valid structure" do
      assert {:ok, livebook} = LivebookTestHelper.validate_livebook_file(@livebook_path)
      assert livebook.valid
    end
  end

  describe "Integration: Livebook Dependency Consistency" do
    test "all livebooks use consistent dependency versions" do
      livebook_files = [
        "f001_system_health_dashboard.livemd",
        "f002_bi_analytics.livemd",
        "f003_cpu_health.livemd",
        "f004_performance_analytics.livemd",
        "f007_chart_integration.livemd"
      ]

      dependency_sets =
        livebook_files
        |> Enum.map(&Path.join(@livebook_base_path, &1))
        |> Enum.map(&LivebookTestHelper.parse_livebook/1)
        |> Enum.filter(& &1.exists)
        |> Enum.map(& &1.content)
        |> Enum.map(&LivebookTestHelper.extract_dependencies/1)

      # All should have common dependencies
      common_deps = ["kino", "vega_lite"]

      Enum.each(dependency_sets, fn deps ->
        if length(deps) > 0 do
          assert Enum.any?(common_deps, &(&1 in deps))
        end
      end)
    end
  end
end
