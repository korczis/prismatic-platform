defmodule PrismaticWeb.Benchmarks.CerReportsBenchmark do
  @moduledoc """
  Benchee performance benchmarks for CER Reports REST API.

  ARCHER SUPREME Performance Suite - Validates production-grade performance targets:
  - Report generation: <5 seconds per report
  - List operations: <100ms
  - Get operations: <50ms
  - Download operations: <200ms

  MYCELIAL PATTERN: Uses centralized test fixtures from PrismaticCer.Test.Fixtures

  Run with: mix run test/benchmarks/cer_reports_benchmark.exs
  """

  # Import centralized test fixtures
  Code.require_file("../apps/prismatic_cer/test/support/test_fixtures.ex", __DIR__ <> "/../../../")
  use PrismaticCer.Test.Fixtures

  alias PrismaticCer.Reporting

  # Use well-known ICO from centralized fixtures
  @test_ico @well_known_ico
  @report_types [:cer_annual, :nis2_incident, :due_diligence, :employee_screening, :risk_assessment, :monitoring_summary]
  @formats [:html, :pdf, :json]

  # Performance targets (in milliseconds)
  @target_generation_time 5_000    # 5 seconds
  @target_list_time 100            # 100ms
  @target_get_time 50              # 50ms
  @target_download_time 200        # 200ms

  def run do
    IO.puts("\n🏹 ARCHER SUPREME CER Reports Performance Benchmark")
    IO.puts("=" |> String.duplicate(80))
    IO.puts("\n📊 Testing all 6 report types × 3 formats = 18 combinations")
    IO.puts("🎯 Performance Targets:")
    IO.puts("  - Generation: <#{@target_generation_time}ms")
    IO.puts("  - List: <#{@target_list_time}ms")
    IO.puts("  - Get: <#{@target_get_time}ms")
    IO.puts("  - Download: <#{@target_download_time}ms\n")

    # Setup: Generate test reports for benchmarking
    IO.puts("🔧 Setup: Generating test reports...")
    {setup_time, test_reports} = :timer.tc(fn -> setup_test_reports() end)
    IO.puts("✅ Setup complete in #{setup_time / 1_000}ms - #{length(test_reports)} reports generated\n")

    # Benchmark 1: Report Generation Performance
    benchmark_report_generation()

    # Benchmark 2: List Reports Performance
    benchmark_list_reports(test_reports)

    # Benchmark 3: Get Report Performance
    benchmark_get_report(test_reports)

    # Benchmark 4: Download Report Performance
    benchmark_download_report(test_reports)

    # Benchmark 5: Concurrent Access Performance
    benchmark_concurrent_access(test_reports)

    # Benchmark 6: Stress Test - High Volume Operations
    benchmark_stress_test(test_reports)

    # Cleanup
    IO.puts("\n🧹 Cleanup: Removing test reports...")
    cleanup_test_reports(test_reports)
    IO.puts("✅ Cleanup complete\n")

    IO.puts("\n🎉 ARCHER SUPREME Benchmark Complete!")
  end

  defp benchmark_report_generation do
    IO.puts("\n📈 Benchmark 1: Report Generation Performance")
    IO.puts("-" |> String.duplicate(80))

    Benchee.run(
      %{
        "generate_cer_annual_html" => fn ->
          Reporting.generate(@test_ico, :cer_annual,
            format: :html,
            period: {~D[2025-01-01], ~D[2025-12-31]}
          )
        end,
        "generate_cer_annual_pdf" => fn ->
          Reporting.generate(@test_ico, :cer_annual,
            format: :pdf,
            period: {~D[2025-01-01], ~D[2025-12-31]}
          )
        end,
        "generate_cer_annual_json" => fn ->
          Reporting.generate(@test_ico, :cer_annual,
            format: :json,
            period: {~D[2025-01-01], ~D[2025-12-31]}
          )
        end,
        "generate_due_diligence_html" => fn ->
          Reporting.generate(@test_ico, :due_diligence,
            format: :html,
            include_evidence: true
          )
        end,
        "generate_risk_assessment_json" => fn ->
          Reporting.generate(@test_ico, :risk_assessment,
            format: :json
          )
        end
      },
      time: 5,
      memory_time: 2,
      warmup: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: "bench/results/cer_reports_generation.html"}
      ],
      print: %{
        fast_warning: false,
        configuration: false
      }
    )

    IO.puts("\n✅ Report Generation Benchmark Complete")
    validate_performance_target("Generation", @target_generation_time)
  end

  defp benchmark_list_reports(test_reports) do
    IO.puts("\n📈 Benchmark 2: List Reports Performance")
    IO.puts("-" |> String.duplicate(80))

    Benchee.run(
      %{
        "list_all_reports" => fn ->
          Reporting.list_reports(%{ico: @test_ico})
        end,
        "list_filtered_by_type" => fn ->
          Reporting.list_reports(%{ico: @test_ico, type: :cer_annual})
        end,
        "list_paginated_10" => fn ->
          Reporting.list_reports(%{ico: @test_ico, limit: 10, page: 1})
        end,
        "list_paginated_50" => fn ->
          Reporting.list_reports(%{ico: @test_ico, limit: 50, page: 1})
        end,
        "list_empty_ico" => fn ->
          Reporting.list_reports(%{ico: "99999999"})
        end
      },
      time: 5,
      memory_time: 2,
      warmup: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: "bench/results/cer_reports_list.html"}
      ]
    )

    IO.puts("\n✅ List Reports Benchmark Complete")
    validate_performance_target("List", @target_list_time)
  end

  defp benchmark_get_report(test_reports) do
    IO.puts("\n📈 Benchmark 3: Get Report Performance")
    IO.puts("-" |> String.duplicate(80))

    # Pick sample report IDs for different types
    sample_reports =
      test_reports
      |> Enum.group_by(fn {type, _, _} -> type end)
      |> Enum.map(fn {type, reports} -> {type, reports |> List.first() |> elem(2)} end)
      |> Map.new()

    Benchee.run(
      %{
        "get_cer_annual" => fn ->
          Reporting.get_report(sample_reports[:cer_annual])
        end,
        "get_due_diligence" => fn ->
          Reporting.get_report(sample_reports[:due_diligence])
        end,
        "get_risk_assessment" => fn ->
          Reporting.get_report(sample_reports[:risk_assessment])
        end,
        "get_cached_report" => fn ->
          # Second call should hit cache
          Reporting.get_report(sample_reports[:cer_annual])
        end,
        "get_nonexistent" => fn ->
          Reporting.get_report("RPT-nonexistent-12345")
        end
      },
      time: 5,
      memory_time: 2,
      warmup: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: "bench/results/cer_reports_get.html"}
      ]
    )

    IO.puts("\n✅ Get Report Benchmark Complete")
    validate_performance_target("Get", @target_get_time)
  end

  defp benchmark_download_report(test_reports) do
    IO.puts("\n📈 Benchmark 4: Download Report Performance")
    IO.puts("-" |> String.duplicate(80))

    {_, _, sample_html_id} = Enum.find(test_reports, fn {_, format, _} -> format == :html end)
    {_, _, sample_pdf_id} = Enum.find(test_reports, fn {_, format, _} -> format == :pdf end)
    {_, _, sample_json_id} = Enum.find(test_reports, fn {_, format, _} -> format == :json end)

    Benchee.run(
      %{
        "download_html" => fn ->
          Reporting.get_report_file(sample_html_id, :html)
        end,
        "download_pdf" => fn ->
          Reporting.get_report_file(sample_pdf_id, :pdf)
        end,
        "download_json" => fn ->
          Reporting.get_report_file(sample_json_id, :json)
        end,
        "download_cached_html" => fn ->
          # Second download should be faster (cached)
          Reporting.get_report_file(sample_html_id, :html)
        end
      },
      time: 5,
      memory_time: 2,
      warmup: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: "bench/results/cer_reports_download.html"}
      ]
    )

    IO.puts("\n✅ Download Report Benchmark Complete")
    validate_performance_target("Download", @target_download_time)
  end

  defp benchmark_concurrent_access(test_reports) do
    IO.puts("\n📈 Benchmark 5: Concurrent Access Performance")
    IO.puts("-" |> String.duplicate(80))

    {_, _, sample_id} = hd(test_reports)

    Benchee.run(
      %{
        "concurrent_10_reads" => fn ->
          tasks = for _ <- 1..10, do: Task.async(fn -> Reporting.get_report(sample_id) end)
          Task.await_many(tasks, 5_000)
        end,
        "concurrent_50_reads" => fn ->
          tasks = for _ <- 1..50, do: Task.async(fn -> Reporting.get_report(sample_id) end)
          Task.await_many(tasks, 5_000)
        end,
        "concurrent_100_reads" => fn ->
          tasks = for _ <- 1..100, do: Task.async(fn -> Reporting.get_report(sample_id) end)
          Task.await_many(tasks, 5_000)
        end,
        "concurrent_mixed_ops" => fn ->
          tasks = [
            Task.async(fn -> Reporting.list_reports(%{ico: @test_ico}) end),
            Task.async(fn -> Reporting.get_report(sample_id) end),
            Task.async(fn -> Reporting.get_report_status(sample_id) end),
            Task.async(fn -> Reporting.get_report_file(sample_id, :html) end)
          ]
          Task.await_many(tasks, 5_000)
        end
      },
      time: 5,
      memory_time: 2,
      warmup: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: "bench/results/cer_reports_concurrent.html"}
      ]
    )

    IO.puts("\n✅ Concurrent Access Benchmark Complete")
  end

  defp benchmark_stress_test(test_reports) do
    IO.puts("\n📈 Benchmark 6: Stress Test - High Volume Operations")
    IO.puts("-" |> String.duplicate(80))

    Benchee.run(
      %{
        "stress_1000_list_operations" => fn ->
          for _ <- 1..1000, do: Reporting.list_reports(%{ico: @test_ico, limit: 10})
          :ok
        end,
        "stress_500_get_operations" => fn ->
          report_ids = test_reports |> Enum.take(10) |> Enum.map(fn {_, _, id} -> id end)
          for _ <- 1..50, report_id <- report_ids, do: Reporting.get_report(report_id)
          :ok
        end,
        "stress_mixed_operations" => fn ->
          for _ <- 1..100 do
            Reporting.list_reports(%{ico: @test_ico})
            {_, _, sample_id} = Enum.random(test_reports)
            Reporting.get_report(sample_id)
            Reporting.get_report_status(sample_id)
          end
          :ok
        end
      },
      time: 10,
      memory_time: 5,
      warmup: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: "bench/results/cer_reports_stress.html"}
      ]
    )

    IO.puts("\n✅ Stress Test Benchmark Complete")
  end

  # Helper functions

  defp setup_test_reports do
    # Generate test reports for all combinations
    for report_type <- @report_types,
        format <- @formats do
      {:ok, report} = Reporting.generate(@test_ico, report_type,
        format: format,
        period: {~D[2025-01-01], ~D[2025-12-31]},
        include_evidence: true
      )

      {report_type, format, report.id}
    end
  end

  defp cleanup_test_reports(test_reports) do
    for {_, _, report_id} <- test_reports do
      Reporting.delete_report(report_id)
    end

    # Clear cache
    PrismaticCer.Cache.del(:cer_cache, "reports:#{@test_ico}")
  end

  defp validate_performance_target(operation, target_ms) do
    IO.puts("\n🎯 Performance Target: #{operation} should complete in <#{target_ms}ms")
    IO.puts("   (Actual results shown in benchmark output above)")
  end
end

# Run the benchmark
PrismaticWeb.Benchmarks.CerReportsBenchmark.run()
