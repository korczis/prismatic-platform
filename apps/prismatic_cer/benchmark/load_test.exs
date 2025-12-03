# Production Load Testing for CER Platform
# Simulates realistic production loads and stress scenarios

defmodule LoadTest do
  @moduledoc """
  Production load testing suite for CER compliance platform.

  Tests the platform under realistic production loads:
  - Normal load: 100 requests/minute
  - Peak load: 500 requests/minute
  - Stress test: 1000+ requests/minute
  - Sustained load: Continuous for 1 hour
  - Spike test: Sudden traffic increases
  """

  require Logger

  @production_url "https://prismatic-prod.fly.dev/cer"

  # Realistic load distribution (based on expected usage patterns)
  @operation_weights %{
    screen_employee: 0.35,      # 35% of traffic
    vet_supplier: 0.25,         # 25% of traffic
    assess_risk: 0.20,          # 20% of traffic
    dashboard_metrics: 0.10,    # 10% of traffic
    monitoring_check: 0.05,     # 5% of traffic
    generate_report: 0.05       # 5% of traffic
  }

  # Test profiles
  @load_profiles %{
    normal: %{
      duration_minutes: 10,
      requests_per_minute: 100,
      concurrent_users: 10,
      ramp_up_seconds: 30
    },
    peak: %{
      duration_minutes: 10,
      requests_per_minute: 500,
      concurrent_users: 50,
      ramp_up_seconds: 60
    },
    stress: %{
      duration_minutes: 5,
      requests_per_minute: 1000,
      concurrent_users: 100,
      ramp_up_seconds: 90
    },
    sustained: %{
      duration_minutes: 60,
      requests_per_minute: 200,
      concurrent_users: 20,
      ramp_up_seconds: 120
    },
    spike: %{
      duration_minutes: 15,
      requests_per_minute: [100, 100, 500, 500, 100, 100],  # Variable load
      concurrent_users: [10, 10, 50, 50, 10, 10],
      ramp_up_seconds: 10
    }
  }

  # Test data pools
  @employee_pool generate_test_employees(1000)
  @supplier_pool generate_test_suppliers(500)

  def run(profile \\ :normal) do
    Logger.info("""
    =====================================
    CER Platform Load Test
    =====================================
    Profile: #{profile}
    Target: #{@production_url}
    Start time: #{DateTime.utc_now()}
    =====================================
    """)

    # Initialize metrics collector
    metrics = initialize_metrics()

    # Ensure application is started
    {:ok, _} = Application.ensure_all_started(:prismatic_cer)

    # Run selected profile
    case profile do
      :all ->
        run_all_profiles(metrics)
      :normal ->
        run_load_test(@load_profiles.normal, metrics)
      :peak ->
        run_load_test(@load_profiles.peak, metrics)
      :stress ->
        run_load_test(@load_profiles.stress, metrics)
      :sustained ->
        run_load_test(@load_profiles.sustained, metrics)
      :spike ->
        run_spike_test(@load_profiles.spike, metrics)
      _ ->
        Logger.error("Unknown profile: #{profile}")
    end

    # Generate report
    generate_load_test_report(metrics)
  end

  # Run standard load test with constant rate
  defp run_load_test(profile, metrics) do
    Logger.info("Starting load test with profile: #{inspect(profile)}")

    # Ramp up phase
    ramp_up(profile.concurrent_users, profile.ramp_up_seconds)

    # Main test phase
    duration_ms = profile.duration_minutes * 60 * 1000
    interval_ms = 60_000 / profile.requests_per_minute
    end_time = System.monotonic_time(:millisecond) + duration_ms

    # Start concurrent user simulators
    user_pids = start_user_simulators(profile.concurrent_users, interval_ms, metrics)

    # Run test for specified duration
    monitor_test_progress(end_time, metrics)

    # Stop user simulators
    stop_user_simulators(user_pids)

    # Cool down
    Logger.info("Cool down phase...")
    Process.sleep(5000)
  end

  # Run spike test with variable load
  defp run_spike_test(profile, metrics) do
    Logger.info("Starting spike test...")

    phases = Enum.zip([
      profile.requests_per_minute,
      profile.concurrent_users
    ])

    Enum.each(phases, fn {rpm, users} ->
      Logger.info("Phase: #{rpm} requests/min with #{users} users")

      interval_ms = 60_000 / rpm
      duration_ms = profile.duration_minutes * 60_000 / length(phases)

      # Start user simulators for this phase
      user_pids = start_user_simulators(users, interval_ms, metrics)

      # Run phase
      Process.sleep(duration_ms)

      # Stop simulators before next phase
      stop_user_simulators(user_pids)
    end)
  end

  # Start concurrent user simulators
  defp start_user_simulators(count, interval_ms, metrics) do
    Enum.map(1..count, fn user_id ->
      spawn_link(fn ->
        simulate_user(user_id, interval_ms, metrics)
      end)
    end)
  end

  # Stop user simulators
  defp stop_user_simulators(pids) do
    Enum.each(pids, fn pid ->
      Process.exit(pid, :shutdown)
    end)
  end

  # Simulate a single user making requests
  defp simulate_user(user_id, interval_ms, metrics) do
    Process.flag(:trap_exit, true)

    user_loop(user_id, interval_ms, metrics)
  end

  defp user_loop(user_id, interval_ms, metrics) do
    receive do
      {:EXIT, _, :shutdown} ->
        :ok
    after
      interval_ms ->
        # Select operation based on weights
        operation = select_weighted_operation()

        # Execute operation and record metrics
        {duration, result} = :timer.tc(fn ->
          execute_operation(operation)
        end)

        # Record metrics
        record_metric(metrics, operation, duration, result)

        # Continue loop
        user_loop(user_id, interval_ms, metrics)
    end
  end

  # Select operation based on weights
  defp select_weighted_operation do
    rand = :rand.uniform()
    cumulative = 0

    Enum.find_value(@operation_weights, fn {op, weight} ->
      cumulative = cumulative + weight
      if rand <= cumulative, do: op
    end) || :screen_employee
  end

  # Execute a single operation
  defp execute_operation(operation) do
    case operation do
      :screen_employee ->
        employee = Enum.random(@employee_pool)
        PrismaticCer.screen_employee(employee)

      :vet_supplier ->
        supplier = Enum.random(@supplier_pool)
        PrismaticCer.vet_supplier(supplier)

      :assess_risk ->
        supplier = Enum.random(@supplier_pool)
        PrismaticCer.assess_risk(supplier, :supplier)

      :dashboard_metrics ->
        PrismaticCer.get_dashboard_metrics()

      :monitoring_check ->
        supplier = Enum.random(@supplier_pool)
        PrismaticCer.Monitoring.Worker.check_entity(supplier)

      :generate_report ->
        supplier = Enum.random(@supplier_pool)
        PrismaticCer.generate_report(supplier, :risk_assessment, format: :json)
    end
  end

  # Gradual ramp up
  defp ramp_up(target_users, ramp_seconds) do
    Logger.info("Ramping up to #{target_users} users over #{ramp_seconds} seconds...")

    steps = min(target_users, ramp_seconds)
    users_per_step = target_users / steps
    delay_per_step = ramp_seconds * 1000 / steps

    Enum.each(1..steps, fn step ->
      current_users = round(users_per_step * step)
      Logger.info("Ramp up: #{current_users}/#{target_users} users")
      Process.sleep(round(delay_per_step))
    end)
  end

  # Monitor test progress and collect metrics
  defp monitor_test_progress(end_time, metrics) do
    if System.monotonic_time(:millisecond) < end_time do
      # Log current metrics every 10 seconds
      if rem(System.monotonic_time(:millisecond), 10_000) < 100 do
        log_current_metrics(metrics)
      end

      Process.sleep(1000)
      monitor_test_progress(end_time, metrics)
    end
  end

  # Initialize metrics storage
  defp initialize_metrics do
    :ets.new(:load_test_metrics, [
      :named_table,
      :public,
      :set,
      read_concurrency: true,
      write_concurrency: true
    ])

    # Initialize counters
    :ets.insert(:load_test_metrics, [
      {:total_requests, 0},
      {:successful_requests, 0},
      {:failed_requests, 0},
      {:response_times, []},
      {:errors, []},
      {:start_time, DateTime.utc_now()}
    ])

    # Initialize per-operation metrics
    Enum.each(Map.keys(@operation_weights), fn op ->
      :ets.insert(:load_test_metrics, {op, %{
        count: 0,
        success: 0,
        failed: 0,
        total_time: 0,
        min_time: nil,
        max_time: 0
      }})
    end)

    :load_test_metrics
  end

  # Record a metric
  defp record_metric(metrics, operation, duration_us, result) do
    duration_ms = duration_us / 1000

    # Update total counters
    :ets.update_counter(metrics, :total_requests, 1)

    if match?({:ok, _}, result) do
      :ets.update_counter(metrics, :successful_requests, 1)
    else
      :ets.update_counter(metrics, :failed_requests, 1)

      # Record error
      [{_, errors}] = :ets.lookup(metrics, :errors)
      :ets.insert(metrics, {:errors, [{operation, result, DateTime.utc_now()} | errors]})
    end

    # Update response times
    [{_, times}] = :ets.lookup(metrics, :response_times)
    :ets.insert(metrics, {:response_times, [duration_ms | times]})

    # Update per-operation metrics
    [{_, op_stats}] = :ets.lookup(metrics, operation)
    updated_stats = %{
      op_stats |
      count: op_stats.count + 1,
      success: if(match?({:ok, _}, result), do: op_stats.success + 1, else: op_stats.success),
      failed: if(match?({:error, _}, result), do: op_stats.failed + 1, else: op_stats.failed),
      total_time: op_stats.total_time + duration_ms,
      min_time: min(op_stats.min_time || duration_ms, duration_ms),
      max_time: max(op_stats.max_time, duration_ms)
    }
    :ets.insert(metrics, {operation, updated_stats})
  end

  # Log current metrics
  defp log_current_metrics(metrics) do
    [{_, total}] = :ets.lookup(metrics, :total_requests)
    [{_, success}] = :ets.lookup(metrics, :successful_requests)
    [{_, failed}] = :ets.lookup(metrics, :failed_requests)

    success_rate = if total > 0, do: Float.round(success / total * 100, 1), else: 0

    Logger.info("""
    Current Metrics:
      Total requests: #{total}
      Successful: #{success}
      Failed: #{failed}
      Success rate: #{success_rate}%
    """)
  end

  # Generate comprehensive load test report
  defp generate_load_test_report(metrics) do
    Logger.info("\n=== Load Test Report ===\n")

    # Gather all metrics
    [{_, total}] = :ets.lookup(metrics, :total_requests)
    [{_, success}] = :ets.lookup(metrics, :successful_requests)
    [{_, failed}] = :ets.lookup(metrics, :failed_requests)
    [{_, response_times}] = :ets.lookup(metrics, :response_times)
    [{_, errors}] = :ets.lookup(metrics, :errors)
    [{_, start_time}] = :ets.lookup(metrics, :start_time)

    # Calculate statistics
    sorted_times = Enum.sort(response_times)
    count = length(sorted_times)

    if count > 0 do
      avg_time = Enum.sum(sorted_times) / count
      p50 = Enum.at(sorted_times, round(count * 0.50))
      p95 = Enum.at(sorted_times, round(count * 0.95))
      p99 = Enum.at(sorted_times, round(count * 0.99))
      min_time = List.first(sorted_times)
      max_time = List.last(sorted_times)

      duration = DateTime.diff(DateTime.utc_now(), start_time, :second)
      throughput = if duration > 0, do: Float.round(total / duration, 2), else: 0

      report = """
      =====================================
      Load Test Results
      =====================================
      Test Duration: #{duration} seconds
      Start Time: #{start_time}
      End Time: #{DateTime.utc_now()}

      Request Statistics:
      -------------------
      Total Requests: #{total}
      Successful: #{success} (#{Float.round(success / total * 100, 1)}%)
      Failed: #{failed} (#{Float.round(failed / total * 100, 1)}%)
      Throughput: #{throughput} req/sec

      Response Time (ms):
      ------------------
      Min: #{Float.round(min_time, 2)}
      Avg: #{Float.round(avg_time, 2)}
      P50: #{Float.round(p50 || 0, 2)}
      P95: #{Float.round(p95 || 0, 2)}
      P99: #{Float.round(p99 || 0, 2)}
      Max: #{Float.round(max_time, 2)}

      Per-Operation Breakdown:
      ------------------------
      """

      # Add per-operation stats
      operation_stats = Enum.map(Map.keys(@operation_weights), fn op ->
        [{_, stats}] = :ets.lookup(metrics, op)

        if stats.count > 0 do
          """
          #{op}:
            Requests: #{stats.count}
            Success Rate: #{Float.round(stats.success / stats.count * 100, 1)}%
            Avg Time: #{Float.round(stats.total_time / stats.count, 2)}ms
            Min Time: #{Float.round(stats.min_time || 0, 2)}ms
            Max Time: #{Float.round(stats.max_time, 2)}ms
          """
        else
          ""
        end
      end)
      |> Enum.join("\n")

      # Error analysis
      error_summary = if length(errors) > 0 do
        error_counts = Enum.reduce(errors, %{}, fn {op, {:error, reason}, _time}, acc ->
          key = {op, reason}
          Map.update(acc, key, 1, &(&1 + 1))
        end)

        """

        Error Analysis:
        --------------
        Total Errors: #{length(errors)}

        Error Types:
        """ <>
        Enum.map(error_counts, fn {{op, reason}, count} ->
          "  #{op} - #{reason}: #{count} occurrences"
        end)
        |> Enum.join("\n")
      else
        """

        Error Analysis:
        --------------
        No errors detected!
        """
      end

      # Compliance check
      compliance = """

      Compliance with Performance Targets:
      ------------------------------------
      """ <>
      check_compliance(avg_time, p99, throughput, Float.round(success / total * 100, 1))

      # Full report
      full_report = report <> operation_stats <> error_summary <> compliance

      # Save to file
      File.write!("benchmark/results/load_test_#{DateTime.to_unix(DateTime.utc_now())}.txt", full_report)

      Logger.info(full_report)
    else
      Logger.error("No data collected during load test!")
    end
  end

  # Check compliance with performance targets
  defp check_compliance(avg_time, p99, throughput, success_rate) do
    checks = [
      {"Employee Screening <5s", avg_time < 5000, avg_time},
      {"P99 Latency <15s", p99 < 15000, p99},
      {"Throughput >1 req/sec", throughput > 1.0, throughput},
      {"Success Rate >95%", success_rate > 95.0, success_rate}
    ]

    Enum.map(checks, fn {target, passed, actual} ->
      status = if passed, do: "✅ PASS", else: "❌ FAIL"
      "  #{status} - #{target} (actual: #{Float.round(actual, 2)})"
    end)
    |> Enum.join("\n")
  end

  # Run all load profiles
  defp run_all_profiles(metrics) do
    profiles = [:normal, :peak, :stress, :spike]

    Enum.each(profiles, fn profile ->
      Logger.info("\n\n>>> Running #{profile} profile <<<\n")
      run(profile)
      Process.sleep(30_000)  # Wait between profiles
    end)
  end

  # Test data generators
  defp generate_test_employees(count) do
    first_names = ~w[Jan Marie Petr Eva Tomas Anna Pavel Katerina Martin Lenka]
    last_names = ~w[Novak Svoboda Dvorak REDACTED Krejci Horak Marek Pospisil Jelinek Vesely]

    Enum.map(1..count, fn i ->
      %{
        name: "#{Enum.random(first_names)} #{Enum.random(last_names)}",
        birth_date: Date.add(~D[1960-01-01], :rand.uniform(365 * 40)),
        position: Enum.random(["Developer", "Manager", "Director", "Analyst", "Engineer"]),
        employee_id: "EMP#{String.pad_leading(Integer.to_string(i), 6, "0")}",
        access_level: Enum.random([:basic, :standard, :elevated, :critical]),
        ico: Integer.to_string(10_000_000 + :rand.uniform(89_999_999))
      }
    end)
  end

  defp generate_test_suppliers(count) do
    # Generate realistic Czech company ICOs
    Enum.map(1..count, fn _ ->
      Integer.to_string(10_000_000 + :rand.uniform(89_999_999))
    end)
  end
end

# Parse command line arguments
args = System.argv()

profile = case args do
  ["all"] -> :all
  ["normal"] -> :normal
  ["peak"] -> :peak
  ["stress"] -> :stress
  ["sustained"] -> :sustained
  ["spike"] -> :spike
  _ -> :normal
end

# Run load test
LoadTest.run(profile)