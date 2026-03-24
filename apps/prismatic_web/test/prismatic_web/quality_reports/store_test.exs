defmodule PrismaticWeb.QualityReports.StoreTest do
  @moduledoc """
  Comprehensive tests for QualityReports.Store GenServer.

  Meta-testing: This test suite validates the system that stores and serves
  test results — the test infrastructure testing itself.
  """

  use ExUnit.Case, async: false

  alias PrismaticWeb.QualityReports.Store

  @test_table :quality_reports_tests
  @bench_table :quality_reports_benchmarks
  @coverage_table :quality_reports_coverage

  setup do
    # Ensure Store is running (started by application)
    case GenServer.whereis(Store) do
      nil ->
        {:ok, _pid} = Store.start_link([])
        :ok

      _pid ->
        # Clean ETS tables for test isolation
        try do
          :ets.delete_all_objects(@test_table)
          :ets.delete_all_objects(@bench_table)
          :ets.delete_all_objects(@coverage_table)
          :ets.delete_all_objects(:quality_reports_meta)
        rescue
          ArgumentError -> :ok
        end

        :ok
    end

    :ok
  end

  describe "store_test_results/2" do
    test "stores test results for an app" do
      Store.store_test_results(:prismatic, %{
        passed: 42,
        failed: 1,
        skipped: 2,
        total: 45,
        duration_ms: 5000,
        details: []
      })

      # Allow async cast to process
      Process.sleep(50)

      summary = Store.get_test_summary()
      assert summary.totals.total == 45
      assert summary.totals.passed == 42
      assert summary.totals.failed == 1
      assert summary.totals.skipped == 2
    end

    test "stores results for multiple apps" do
      Store.store_test_results(:prismatic, %{
        passed: 10,
        failed: 0,
        skipped: 0,
        total: 10,
        duration_ms: 1000,
        details: []
      })

      Store.store_test_results(:prismatic_web, %{
        passed: 20,
        failed: 2,
        skipped: 1,
        total: 23,
        duration_ms: 3000,
        details: []
      })

      Process.sleep(50)

      summary = Store.get_test_summary()
      assert summary.totals.total == 33
      assert summary.totals.passed == 30
      assert summary.totals.failed == 2
      assert length(summary.apps) == 2
    end

    test "accepts string app names" do
      Store.store_test_results("prismatic_web", %{
        passed: 5,
        failed: 0,
        skipped: 0,
        total: 5,
        duration_ms: 500,
        details: []
      })

      Process.sleep(50)

      summary = Store.get_test_summary()
      assert summary.totals.total == 5
    end

    test "updates meta with last_run timestamp" do
      Store.store_test_results(:prismatic, %{
        passed: 1,
        failed: 0,
        skipped: 0,
        total: 1,
        duration_ms: 100,
        details: []
      })

      Process.sleep(50)

      summary = Store.get_test_summary()
      assert summary.last_run != nil
      assert summary.run_count >= 1
    end
  end

  describe "store_benchmark_results/2" do
    test "stores benchmark results" do
      Store.store_benchmark_results("list_append", %{
        ips: 1_500_000.0,
        average_ms: 0.00067,
        median_ms: 0.00065,
        memory_kb: 1.2,
        samples: 1000,
        app: :prismatic
      })

      Process.sleep(50)

      benchmarks = Store.get_benchmark_summary()
      assert length(benchmarks) == 1
      assert hd(benchmarks).name == "list_append"
      assert hd(benchmarks).ips == 1_500_000.0
    end

    test "stores multiple benchmarks sorted by IPS desc" do
      Store.store_benchmark_results("slow_op", %{
        ips: 100.0,
        average_ms: 10.0,
        median_ms: 9.5,
        memory_kb: 512.0,
        samples: 50,
        app: :prismatic
      })

      Store.store_benchmark_results("fast_op", %{
        ips: 1_000_000.0,
        average_ms: 0.001,
        median_ms: 0.001,
        memory_kb: 0.5,
        samples: 10_000,
        app: :prismatic
      })

      Process.sleep(50)

      benchmarks = Store.get_benchmark_summary()
      assert length(benchmarks) == 2
      # Sorted by IPS desc - fast_op should be first
      assert hd(benchmarks).name == "fast_op"
    end
  end

  describe "store_coverage/2" do
    test "stores coverage data for an app" do
      Store.store_coverage(:prismatic, %{
        percentage: 85.5,
        lines_covered: 1710,
        lines_total: 2000,
        files_covered: 45,
        files_total: 50
      })

      Process.sleep(50)

      coverage = Store.get_coverage_summary()
      assert length(coverage) == 1
      assert hd(coverage).percentage == 85.5
      assert hd(coverage).app == :prismatic
    end

    test "stores coverage for multiple apps" do
      Store.store_coverage(:prismatic, %{
        percentage: 85.5,
        lines_covered: 1710,
        lines_total: 2000,
        files_covered: 45,
        files_total: 50
      })

      Store.store_coverage(:prismatic_web, %{
        percentage: 72.3,
        lines_covered: 3600,
        lines_total: 5000,
        files_covered: 100,
        files_total: 120
      })

      Process.sleep(50)

      coverage = Store.get_coverage_summary()
      assert length(coverage) == 2
    end
  end

  describe "get_overview/0" do
    test "returns unified overview with all data" do
      Store.store_test_results(:prismatic, %{
        passed: 10,
        failed: 0,
        skipped: 0,
        total: 10,
        duration_ms: 1000,
        details: []
      })

      Store.store_benchmark_results("bench_1", %{
        ips: 5000.0,
        average_ms: 0.2,
        median_ms: 0.18,
        memory_kb: 10.0,
        samples: 100,
        app: :prismatic
      })

      Store.store_coverage(:prismatic, %{
        percentage: 90.0,
        lines_covered: 900,
        lines_total: 1000,
        files_covered: 20,
        files_total: 22
      })

      Process.sleep(50)

      overview = Store.get_overview()
      assert overview.tests.totals.total == 10
      assert length(overview.benchmarks) == 1
      assert length(overview.coverage) == 1
      assert %DateTime{} = overview.generated_at
    end

    test "returns empty state when no data" do
      overview = Store.get_overview()
      assert overview.tests.totals.total == 0
      assert overview.benchmarks == []
      assert overview.coverage == []
    end
  end

  describe "get_test_summary/0" do
    test "returns empty summary when no data" do
      summary = Store.get_test_summary()
      assert summary.apps == []
      assert summary.totals.total == 0
      assert summary.totals.passed == 0
      assert summary.last_run == nil
    end

    test "aggregates totals correctly" do
      for i <- 1..3 do
        app = String.to_atom("app_#{i}")

        Store.store_test_results(app, %{
          passed: 10 * i,
          failed: i,
          skipped: 0,
          total: 10 * i + i,
          duration_ms: 1000 * i,
          details: []
        })
      end

      Process.sleep(50)

      summary = Store.get_test_summary()
      assert summary.totals.passed == 60
      assert summary.totals.failed == 6
      assert summary.totals.total == 66
      assert summary.totals.duration_ms == 6000
    end
  end

  describe "PubSub broadcasts" do
    test "broadcasts on test result storage" do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "quality_reports:tests")

      Store.store_test_results(:prismatic, %{
        passed: 1,
        failed: 0,
        skipped: 0,
        total: 1,
        duration_ms: 100,
        details: []
      })

      assert_receive {:test_results_updated, :prismatic, _results}, 1000
    end

    test "broadcasts on benchmark result storage" do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "quality_reports:benchmarks")

      Store.store_benchmark_results("test_bench", %{
        ips: 1000.0,
        average_ms: 1.0,
        median_ms: 0.9,
        memory_kb: 5.0,
        samples: 100,
        app: :prismatic
      })

      assert_receive {:benchmark_results_updated, "test_bench", _results}, 1000
    end

    test "broadcasts on coverage storage" do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "quality_reports:coverage")

      Store.store_coverage(:prismatic, %{
        percentage: 80.0,
        lines_covered: 800,
        lines_total: 1000,
        files_covered: 20,
        files_total: 25
      })

      assert_receive {:coverage_updated, :prismatic, _coverage}, 1000
    end
  end

  describe "ensure_started/0" do
    test "returns :ok when already running" do
      assert :ok == Store.ensure_started()
    end

    test "starts the store if not running" do
      # Store is already running from setup, so this just confirms idempotency
      assert :ok == Store.ensure_started()
      assert GenServer.whereis(Store) != nil
    end
  end

  describe "import_from_json/1" do
    test "returns error for non-existent file" do
      assert {:error, :enoent} = Store.import_from_json("/nonexistent/path.json")
    end

    test "returns error for invalid JSON" do
      path = Path.join(System.tmp_dir!(), "bad_coverage.json")
      File.write!(path, "not json")

      result = Store.import_from_json(path)
      assert {:error, {:json_decode, _}} = result

      File.rm!(path)
    end

    test "imports valid coveralls JSON" do
      path = Path.join(System.tmp_dir!(), "test_coveralls.json")

      data = %{
        "source_files" => [
          %{
            "name" => "apps/prismatic/lib/prismatic/example.ex",
            "coverage" => [1, 1, 0, nil, 1, 1, 0, 1],
            "source" => ""
          }
        ]
      }

      File.write!(path, Jason.encode!(data))

      assert :ok = Store.import_from_json(path)

      Process.sleep(50)
      coverage = Store.get_coverage_summary()
      assert length(coverage) >= 1

      File.rm!(path)
    end
  end
end
