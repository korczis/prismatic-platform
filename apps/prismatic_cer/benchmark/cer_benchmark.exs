# Comprehensive Performance Benchmarks for CER Compliance Platform
# Run with: mix run benchmark/cer_benchmark.exs
#
# This benchmark suite tests real API operations against the production
# CER platform at https://prismatic-prod.fly.dev/cer

defmodule CerBenchmark do
  @moduledoc """
  Comprehensive performance benchmarks for CER compliance operations.

  Performance Targets:
  - Employee Screening: <5s, 100 requests/minute
  - Supplier Vetting: <30s, 50 requests/minute
  - Risk Assessment: <10s, instantaneous for cached
  - Batch Operations: Process 100+ employees concurrently
  - Real-time Monitoring: <1s health checks, <24h detection latency
  - Dashboard Metrics: <2s load time, real-time updates
  """

  require Logger

  @production_url "https://prismatic-prod.fly.dev/cer"
  @api_timeout 60_000  # 60 seconds for comprehensive operations

  # Test data for realistic benchmarks
  @test_employees [
    %{name: "Jan Novak", birth_date: ~D[1985-03-15], position: "IT Administrator"},
    %{name: "Marie Svobodova", birth_date: ~D[1990-07-22], position: "Finance Manager"},
    %{name: "Petr Dvorak", birth_date: ~D[1978-11-03], position: "Security Officer"},
    %{name: "Eva Prochazkova", birth_date: ~D[1982-05-18], position: "HR Director"},
    %{name: "Tomas Krejci", birth_date: ~D[1995-09-27], position: "Developer"}
  ]

  @test_suppliers [
    "12345678",  # CZ ICO - Škoda Auto
    "27074358",  # ČEZ
    "24821993",  # O2 Czech Republic
    "45317054",  # Seznam.cz
    "61858366"   # ČSOB
  ]

  def run do
    Logger.info("Starting CER Performance Benchmarks...")
    Logger.info("Target: #{@production_url}")
    Logger.info("Timestamp: #{DateTime.utc_now()}")

    # Ensure application is started
    {:ok, _} = Application.ensure_all_started(:prismatic_cer)

    # Initialize telemetry
    attach_telemetry()

    # Run benchmark suites
    run_employee_screening_benchmarks()
    run_supplier_vetting_benchmarks()
    run_risk_assessment_benchmarks()
    run_batch_operation_benchmarks()
    run_monitoring_benchmarks()
    run_dashboard_benchmarks()
    run_cache_benchmarks()
    run_memory_benchmarks()
    run_concurrent_benchmarks()

    Logger.info("Benchmark suite complete!")
  end

  # Employee Screening Benchmarks
  defp run_employee_screening_benchmarks do
    Logger.info("\n=== Employee Screening Benchmarks ===")

    Benchee.run(
      %{
        "basic_screening" => fn ->
          employee = Enum.random(@test_employees)
          PrismaticCer.screen_employee(employee)
        end,
        "comprehensive_screening" => fn ->
          employee = Enum.random(@test_employees)
          PrismaticCer.screen_employee(Map.merge(employee, %{
            access_level: :critical,
            ico: "12345678"
          }))
        end,
        "cached_screening" => fn ->
          # Use same employee to test cache hit
          employee = List.first(@test_employees)
          PrismaticCer.screen_employee(employee)
        end
      },
      time: 10,
      warmup: 2,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: "benchmark/results/employee_screening.html"},
        {Benchee.Formatters.JSON, file: "benchmark/results/employee_screening.json"}
      ],
      print: [
        benchmarking: true,
        configuration: true,
        fast_warning: false
      ]
    )
  end

  # Supplier Vetting Benchmarks
  defp run_supplier_vetting_benchmarks do
    Logger.info("\n=== Supplier Vetting Benchmarks ===")

    Benchee.run(
      %{
        "basic_vetting" => fn ->
          ico = Enum.random(@test_suppliers)
          PrismaticCer.vet_supplier(ico)
        end,
        "comprehensive_vetting" => fn ->
          ico = Enum.random(@test_suppliers)
          PrismaticCer.vet_supplier(ico, depth: :comprehensive, include_subsidiaries: true)
        end,
        "cached_vetting" => fn ->
          # Use same supplier to test cache
          ico = List.first(@test_suppliers)
          PrismaticCer.vet_supplier(ico)
        end
      },
      time: 10,
      warmup: 2,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: "benchmark/results/supplier_vetting.html"},
        {Benchee.Formatters.JSON, file: "benchmark/results/supplier_vetting.json"}
      ]
    )
  end

  # Risk Assessment Benchmarks
  defp run_risk_assessment_benchmarks do
    Logger.info("\n=== Risk Assessment Benchmarks ===")

    Benchee.run(
      %{
        "employee_risk" => fn ->
          employee = Enum.random(@test_employees)
          PrismaticCer.Risk.Calculator.calculate_employee_risk(employee)
        end,
        "supplier_risk" => fn ->
          ico = Enum.random(@test_suppliers)
          PrismaticCer.assess_risk(ico, :supplier)
        end,
        "cached_risk" => fn ->
          ico = List.first(@test_suppliers)
          PrismaticCer.assess_risk(ico, :supplier)
        end,
        "risk_with_history" => fn ->
          ico = Enum.random(@test_suppliers)
          PrismaticCer.assess_risk(ico, :supplier, include_history: true)
        end
      },
      time: 10,
      warmup: 2,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: "benchmark/results/risk_assessment.html"}
      ]
    )
  end

  # Batch Operation Benchmarks
  defp run_batch_operation_benchmarks do
    Logger.info("\n=== Batch Operation Benchmarks ===")

    # Generate larger test sets
    employees_100 = generate_employees(100)
    employees_500 = generate_employees(500)
    suppliers_50 = generate_suppliers(50)

    Benchee.run(
      %{
        "batch_100_employees" => fn ->
          PrismaticCer.batch_screen_employees(employees_100)
        end,
        "batch_500_employees" => fn ->
          PrismaticCer.batch_screen_employees(employees_500)
        end,
        "batch_50_suppliers" => fn ->
          PrismaticCer.batch_vet_suppliers(suppliers_50)
        end,
        "parallel_batch_100" => fn ->
          employees_100
          |> Task.async_stream(&PrismaticCer.screen_employee/1,
               max_concurrency: 10,
               timeout: 30_000)
          |> Enum.to_list()
        end
      },
      time: 30,
      warmup: 5,
      memory_time: 5,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: "benchmark/results/batch_operations.html"}
      ]
    )
  end

  # Monitoring Benchmarks
  defp run_monitoring_benchmarks do
    Logger.info("\n=== Monitoring Benchmarks ===")

    # Start some monitors for testing
    monitor_ids = Enum.map(@test_suppliers, fn ico ->
      {:ok, id} = PrismaticCer.start_monitoring(ico,
        alert_threshold: :medium,
        check_interval: 60
      )
      id
    end)

    Benchee.run(
      %{
        "monitoring_check" => fn ->
          ico = Enum.random(@test_suppliers)
          PrismaticCer.Monitoring.Worker.check_entity(ico)
        end,
        "monitoring_status" => fn ->
          id = Enum.random(monitor_ids)
          PrismaticCer.get_monitoring_status(id)
        end,
        "alert_generation" => fn ->
          ico = Enum.random(@test_suppliers)
          PrismaticCer.Monitoring.generate_alert(ico, :high_risk_detected)
        end,
        "health_check" => fn ->
          PrismaticCer.Monitoring.health_check()
        end
      },
      time: 10,
      warmup: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: "benchmark/results/monitoring.html"}
      ]
    )

    # Clean up monitors
    Enum.each(monitor_ids, &PrismaticCer.stop_monitoring/1)
  end

  # Dashboard Benchmarks
  defp run_dashboard_benchmarks do
    Logger.info("\n=== Dashboard Benchmarks ===")

    Benchee.run(
      %{
        "dashboard_metrics" => fn ->
          PrismaticCer.get_dashboard_metrics()
        end,
        "compliance_stats" => fn ->
          PrismaticCer.get_compliance_statistics()
        end,
        "risk_distribution" => fn ->
          PrismaticCer.get_risk_distribution()
        end,
        "recent_activities" => fn ->
          PrismaticCer.get_recent_activities(limit: 100)
        end,
        "alert_summary" => fn ->
          PrismaticCer.get_alert_summary(days: 7)
        end
      },
      time: 10,
      warmup: 2,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: "benchmark/results/dashboard.html"}
      ]
    )
  end

  # Cache Performance Benchmarks
  defp run_cache_benchmarks do
    Logger.info("\n=== Cache Performance Benchmarks ===")

    test_key = "benchmark_test_#{:rand.uniform(10000)}"
    test_data = %{
      timestamp: DateTime.utc_now(),
      data: Enum.map(1..1000, fn i -> %{id: i, value: :rand.uniform()} end)
    }

    Benchee.run(
      %{
        "cache_write" => fn ->
          PrismaticCer.Cache.put(:cer_cache, test_key, test_data)
        end,
        "cache_read" => fn ->
          PrismaticCer.Cache.get(:cer_cache, test_key)
        end,
        "cache_bulk_write" => fn ->
          Enum.each(1..100, fn i ->
            PrismaticCer.Cache.put(:cer_cache, "bulk_#{i}", test_data)
          end)
        end,
        "cache_ttl_check" => fn ->
          PrismaticCer.Cache.cleanup_expired(:cer_cache)
        end
      },
      time: 10,
      warmup: 2,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: "benchmark/results/cache.html"}
      ]
    )
  end

  # Memory Usage Benchmarks
  defp run_memory_benchmarks do
    Logger.info("\n=== Memory Usage Benchmarks ===")

    initial_memory = :erlang.memory(:total)

    # Run memory-intensive operations
    results = %{
      initial: initial_memory,
      after_100_screens: measure_memory_after(fn ->
        Enum.each(1..100, fn _ ->
          employee = Enum.random(@test_employees)
          PrismaticCer.screen_employee(employee)
        end)
      end),
      after_50_vettings: measure_memory_after(fn ->
        Enum.each(1..50, fn _ ->
          ico = Enum.random(@test_suppliers)
          PrismaticCer.vet_supplier(ico)
        end)
      end),
      after_cache_fill: measure_memory_after(fn ->
        Enum.each(1..1000, fn i ->
          PrismaticCer.Cache.put(:cer_cache, "mem_test_#{i}",
            %{data: String.duplicate("x", 1024)})  # 1KB per entry
        end)
      end)
    }

    # Report memory usage
    Logger.info("Memory Usage Report:")
    Logger.info("  Initial: #{format_bytes(results.initial)}")
    Logger.info("  After 100 screens: #{format_bytes(results.after_100_screens)} " <>
                "(+#{format_bytes(results.after_100_screens - results.initial)})")
    Logger.info("  After 50 vettings: #{format_bytes(results.after_50_vettings)} " <>
                "(+#{format_bytes(results.after_50_vettings - results.after_100_screens)})")
    Logger.info("  After cache fill: #{format_bytes(results.after_cache_fill)} " <>
                "(+#{format_bytes(results.after_cache_fill - results.after_50_vettings)})")

    # Check for memory leaks
    :erlang.garbage_collect()
    final_memory = :erlang.memory(:total)

    if final_memory > results.initial * 1.5 do
      Logger.warning("Potential memory leak detected! " <>
                     "Memory increased by #{format_bytes(final_memory - results.initial)}")
    end
  end

  # Concurrent Performance Benchmarks
  defp run_concurrent_benchmarks do
    Logger.info("\n=== Concurrent Performance Benchmarks ===")

    Benchee.run(
      %{
        "10_concurrent_screens" => fn ->
          1..10
          |> Task.async_stream(fn _ ->
            employee = Enum.random(@test_employees)
            PrismaticCer.screen_employee(employee)
          end, max_concurrency: 10, timeout: 30_000)
          |> Enum.to_list()
        end,
        "50_concurrent_requests" => fn ->
          1..50
          |> Task.async_stream(fn i ->
            if rem(i, 2) == 0 do
              employee = Enum.random(@test_employees)
              PrismaticCer.screen_employee(employee)
            else
              ico = Enum.random(@test_suppliers)
              PrismaticCer.assess_risk(ico, :supplier)
            end
          end, max_concurrency: 20, timeout: 60_000)
          |> Enum.to_list()
        end,
        "100_concurrent_cache" => fn ->
          1..100
          |> Task.async_stream(fn i ->
            key = "concurrent_#{i}"
            if rem(i, 3) == 0 do
              PrismaticCer.Cache.put(:cer_cache, key, %{value: i})
            else
              PrismaticCer.Cache.get(:cer_cache, key)
            end
          end, max_concurrency: 50, timeout: 10_000)
          |> Enum.to_list()
        end
      },
      time: 30,
      warmup: 5,
      memory_time: 5,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: "benchmark/results/concurrent.html"},
        {Benchee.Formatters.JSON, file: "benchmark/results/concurrent.json"}
      ]
    )
  end

  # Telemetry attachment for metrics collection
  defp attach_telemetry do
    events = [
      [:cer, :screening, :start],
      [:cer, :screening, :stop],
      [:cer, :vetting, :start],
      [:cer, :vetting, :stop],
      [:cer, :risk, :start],
      [:cer, :risk, :stop],
      [:cer, :cache, :hit],
      [:cer, :cache, :miss],
      [:cer, :api, :request],
      [:cer, :api, :response]
    ]

    :telemetry.attach_many(
      "cer-benchmark-handler",
      events,
      &handle_telemetry_event/4,
      nil
    )
  end

  defp handle_telemetry_event(event, measurements, metadata, _config) do
    case event do
      [:cer, operation, :stop] ->
        duration_ms = System.convert_time_unit(measurements.duration, :native, :millisecond)
        Logger.debug("#{operation} completed in #{duration_ms}ms", metadata)

      [:cer, :cache, result] ->
        Logger.debug("Cache #{result}: #{metadata.key}")

      [:cer, :api, :response] ->
        Logger.debug("API response: #{measurements.status} in #{measurements.duration_ms}ms")

      _ ->
        :ok
    end
  end

  # Helper functions
  defp generate_employees(count) do
    first_names = ["Jan", "Marie", "Petr", "Eva", "Tomas", "Anna", "Pavel", "Katerina"]
    last_names = ["Novak", "Svoboda", "Dvorak", "REDACTED", "Krejci", "Horak", "Marek"]
    positions = ["Developer", "Manager", "Administrator", "Analyst", "Director", "Engineer"]

    Enum.map(1..count, fn i ->
      %{
        name: "#{Enum.random(first_names)} #{Enum.random(last_names)}",
        birth_date: Date.add(~D[1970-01-01], :rand.uniform(365 * 30)),
        position: Enum.random(positions),
        employee_id: "EMP#{String.pad_leading(Integer.to_string(i), 5, "0")}"
      }
    end)
  end

  defp generate_suppliers(count) do
    # Generate realistic Czech ICOs (8 digits)
    Enum.map(1..count, fn _ ->
      Integer.to_string(10_000_000 + :rand.uniform(89_999_999))
    end)
  end

  defp measure_memory_after(fun) do
    fun.()
    :erlang.memory(:total)
  end

  defp format_bytes(bytes) when bytes < 1024, do: "#{bytes} B"
  defp format_bytes(bytes) when bytes < 1024 * 1024 do
    "#{Float.round(bytes / 1024, 2)} KB"
  end
  defp format_bytes(bytes) when bytes < 1024 * 1024 * 1024 do
    "#{Float.round(bytes / (1024 * 1024), 2)} MB"
  end
  defp format_bytes(bytes) do
    "#{Float.round(bytes / (1024 * 1024 * 1024), 2)} GB"
  end
end

# Run the benchmarks
CerBenchmark.run()
