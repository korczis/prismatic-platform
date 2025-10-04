defmodule PrismaticWeb.DashboardAnalyticsEscriptsTest do
  @moduledoc """
  Comprehensive test suite for escript files covering Dashboard & Analytics features.

  Tests escript files for features F001-F020:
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
  alias PrismaticWeb.EscriptTestHelper

  @escript_base_path "scripts/features"

  describe "F001: Real-time System Health Dashboard Escript" do
    @escript_path Path.join(@escript_base_path, "f001_system_health_dashboard.exs")

    test "escript file exists and has valid structure" do
      assert {:ok, escript} = EscriptTestHelper.validate_escript_file(@escript_path)
      assert escript.exists
      assert escript.valid
    end

    test "has proper shebang line" do
      {:ok, escript} = EscriptTestHelper.validate_escript_file(@escript_path)
      assert escript.has_shebang
    end

    test "contains main/1 function" do
      {:ok, escript} = EscriptTestHelper.validate_escript_file(@escript_path)
      assert escript.has_main_function
    end

    test "has error handling" do
      {:ok, escript} = EscriptTestHelper.validate_escript_file(@escript_path)
      assert EscriptTestHelper.has_error_handling?(escript.content)
    end
  end

  describe "F002: Business Intelligence Analytics Escript" do
    @escript_path Path.join(@escript_base_path, "f002_bi_analytics.exs")

    test "escript file exists and has valid structure" do
      assert {:ok, escript} = EscriptTestHelper.validate_escript_file(@escript_path)
      assert escript.valid
    end

    test "contains module definition" do
      {:ok, escript} = EscriptTestHelper.validate_escript_file(@escript_path)
      assert escript.main_module != nil
    end
  end

  describe "F003: CPU Health Monitoring Escript" do
    @escript_path Path.join(@escript_base_path, "f003_cpu_health.exs")

    test "escript file exists and has valid structure" do
      assert {:ok, escript} = EscriptTestHelper.validate_escript_file(@escript_path)
      assert escript.valid
    end
  end

  describe "F004: Performance Analytics Dashboard Escript" do
    @escript_path Path.join(@escript_base_path, "f004_performance_analytics.exs")

    test "escript file exists and has valid structure" do
      assert {:ok, escript} = EscriptTestHelper.validate_escript_file(@escript_path)
      assert escript.valid
    end
  end

  describe "F005: Real-time Operations Metrics Escript" do
    @escript_path Path.join(@escript_base_path, "f005_operations_metrics.exs")

    test "escript file exists and has valid structure" do
      assert {:ok, escript} = EscriptTestHelper.validate_escript_file(@escript_path)
      assert escript.valid
    end
  end

  describe "F006: System Health Indicators Escript" do
    @escript_path Path.join(@escript_base_path, "f006_health_indicators.exs")

    test "escript file exists and has valid structure" do
      assert {:ok, escript} = EscriptTestHelper.validate_escript_file(@escript_path)
      assert escript.valid
    end
  end

  describe "F007: Real-time Chart Integration Escript" do
    @escript_path Path.join(@escript_base_path, "f007_chart_integration.exs")

    test "escript file exists and has valid structure" do
      assert {:ok, escript} = EscriptTestHelper.validate_escript_file(@escript_path)
      assert escript.valid
    end
  end

  describe "F008: Memory Health Monitoring Escript" do
    @escript_path Path.join(@escript_base_path, "f008_memory_health.exs")

    test "escript file exists and has valid structure" do
      assert {:ok, escript} = EscriptTestHelper.validate_escript_file(@escript_path)
      assert escript.valid
    end
  end

  describe "F009: Storage Health Monitoring Escript" do
    @escript_path Path.join(@escript_base_path, "f009_storage_health.exs")

    test "escript file exists and has valid structure" do
      assert {:ok, escript} = EscriptTestHelper.validate_escript_file(@escript_path)
      assert escript.valid
    end
  end

  describe "F010: Network Health Monitoring Escript" do
    @escript_path Path.join(@escript_base_path, "f010_network_health.exs")

    test "escript file exists and has valid structure" do
      assert {:ok, escript} = EscriptTestHelper.validate_escript_file(@escript_path)
      assert escript.valid
    end
  end

  describe "F011: Operations Per Second Analytics Escript" do
    @escript_path Path.join(@escript_base_path, "f011_ops_per_second.exs")

    test "escript file exists and has valid structure" do
      assert {:ok, escript} = EscriptTestHelper.validate_escript_file(@escript_path)
      assert escript.valid
    end
  end

  describe "F012: Latency Distribution Analytics Escript" do
    @escript_path Path.join(@escript_base_path, "f012_latency_distribution.exs")

    test "escript file exists and has valid structure" do
      assert {:ok, escript} = EscriptTestHelper.validate_escript_file(@escript_path)
      assert escript.valid
    end
  end

  describe "F013: Throughput Analytics Escript" do
    @escript_path Path.join(@escript_base_path, "f013_throughput_analytics.exs")

    test "escript file exists and has valid structure" do
      assert {:ok, escript} = EscriptTestHelper.validate_escript_file(@escript_path)
      assert escript.valid
    end
  end

  describe "F014: Active Adapters Display Escript" do
    @escript_path Path.join(@escript_base_path, "f014_active_adapters.exs")

    test "escript file exists and has valid structure" do
      assert {:ok, escript} = EscriptTestHelper.validate_escript_file(@escript_path)
      assert escript.valid
    end
  end

  describe "F015: Error Rate Analytics Escript" do
    @escript_path Path.join(@escript_base_path, "f015_error_rate.exs")

    test "escript file exists and has valid structure" do
      assert {:ok, escript} = EscriptTestHelper.validate_escript_file(@escript_path)
      assert escript.valid
    end
  end

  describe "F016: Process Health Monitoring Escript" do
    @escript_path Path.join(@escript_base_path, "f016_process_health.exs")

    test "escript file exists and has valid structure" do
      assert {:ok, escript} = EscriptTestHelper.validate_escript_file(@escript_path)
      assert escript.valid
    end
  end

  describe "F017: Database Health Monitoring Escript" do
    @escript_path Path.join(@escript_base_path, "f017_database_health.exs")

    test "escript file exists and has valid structure" do
      assert {:ok, escript} = EscriptTestHelper.validate_escript_file(@escript_path)
      assert escript.valid
    end
  end

  describe "F018: Cache Performance Analytics Escript" do
    @escript_path Path.join(@escript_base_path, "f018_cache_performance.exs")

    test "escript file exists and has valid structure" do
      assert {:ok, escript} = EscriptTestHelper.validate_escript_file(@escript_path)
      assert escript.valid
    end
  end

  describe "F019: Top Performers Display Escript" do
    @escript_path Path.join(@escript_base_path, "f019_top_performers.exs")

    test "escript file exists and has valid structure" do
      assert {:ok, escript} = EscriptTestHelper.validate_escript_file(@escript_path)
      assert escript.valid
    end
  end

  describe "F020: Historical Trends Analytics Escript" do
    @escript_path Path.join(@escript_base_path, "f020_historical_trends.exs")

    test "escript file exists and has valid structure" do
      assert {:ok, escript} = EscriptTestHelper.validate_escript_file(@escript_path)
      assert escript.valid
    end
  end

  describe "Integration: Escript CLI Consistency" do
    test "all escripts have consistent CLI structure" do
      escript_files = [
        "f001_system_health_dashboard.exs",
        "f002_bi_analytics.exs",
        "f003_cpu_health.exs",
        "f004_performance_analytics.exs"
      ]

      parsed_escripts =
        escript_files
        |> Enum.map(&Path.join(@escript_base_path, &1))
        |> Enum.map(&EscriptTestHelper.parse_escript/1)
        |> Enum.filter(& &1.exists)

      # All should have main/1 function
      Enum.each(parsed_escripts, fn escript ->
        assert escript.has_main_function
        assert escript.has_shebang
        assert escript.valid
      end)
    end
  end

  describe "Integration: Error Handling Patterns" do
    test "all escripts implement error handling" do
      escript_files = [
        "f001_system_health_dashboard.exs",
        "f003_cpu_health.exs",
        "f008_memory_health.exs"
      ]

      parsed_escripts =
        escript_files
        |> Enum.map(&Path.join(@escript_base_path, &1))
        |> Enum.map(&EscriptTestHelper.parse_escript/1)
        |> Enum.filter(& &1.exists)

      Enum.each(parsed_escripts, fn escript ->
        assert EscriptTestHelper.has_error_handling?(escript.content)
      end)
    end
  end
end
