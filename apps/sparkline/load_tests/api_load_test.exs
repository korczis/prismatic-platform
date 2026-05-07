defmodule Sparkline.LoadTests.ApiLoadTest do
  @moduledoc """
  Load testing for API endpoints.
  Simulates realistic traffic patterns and validates performance under load.

  Targets:
  - Lite Mode: 1000+ req/s sustained
  - Pro Mode: 100+ req/s sustained
  - Error rate: < 0.1%
  - P99 latency: < 200ms (lite), < 2000ms (pro)
  """

  use Task

  import Sparkline.Factory

  @base_url "http://localhost:4000"
  @duration_seconds 60
  @warmup_seconds 10

  def run(opts \\ []) do
    IO.puts("\n" <> IO.ANSI.cyan() <> "=== API Load Test Starting ===" <> IO.ANSI.reset())
    IO.puts("Duration: #{@duration_seconds}s, Warmup: #{@warmup_seconds}s")

    # Setup test data
    test_data = setup_load_test_data()

    # Define test scenarios
    scenarios = [
      %{
        name: "Lite Analysis Load",
        weight: 0.6,
        target_rps: 1000,
        fn: fn -> lite_analysis_request(test_data) end
      },
      %{
        name: "Pro Analysis Load",
        weight: 0.2,
        target_rps: 100,
        fn: fn -> pro_analysis_request(test_data) end
      },
      %{
        name: "Auth Flow Load",
        weight: 0.1,
        target_rps: 500,
        fn: fn -> auth_flow_request(test_data) end
      },
      %{
        name: "Mixed Workload",
        weight: 0.1,
        target_rps: 200,
        fn: fn -> mixed_workload_request(test_data) end
      }
    ]

    # Run warmup
    IO.puts("\n" <> IO.ANSI.yellow() <> "Warming up..." <> IO.ANSI.reset())
    warmup(scenarios, test_data)

    # Run load test
    IO.puts("\n" <> IO.ANSI.green() <> "Starting load test..." <> IO.ANSI.reset())
    results = run_load_test(scenarios, test_data, opts)

    # Analyze results
    analyze_results(results)

    # Generate report
    generate_report(results)
  end

  defp setup_load_test_data do
    # Create test users and API keys for load testing
    users = Enum.map(1..100, fn i ->
      insert(:user, email: "loadtest_#{i}@example.com")
    end)

    workspaces = Enum.map(users, fn user ->
      insert(:pro_workspace, owner: user, monthly_quota: 1_000_000)
    end)

    api_keys = Enum.map(workspaces, fn workspace ->
      insert(:api_key, workspace: workspace, rate_limit: 10_000).key
    end)

    %{
      api_keys: api_keys,
      users: users,
      workspaces: workspaces
    }
  end

  defp warmup(scenarios, test_data) do
    warmup_end = System.monotonic_time(:second) + @warmup_seconds

    while System.monotonic_time(:second) < warmup_end do
      scenario = weighted_random_scenario(scenarios)
      Task.start(fn -> scenario.fn.() end)
      Process.sleep(10)
    end
  end

  defp run_load_test(scenarios, test_data, opts) do
    start_time = System.monotonic_time(:millisecond)
    end_time = start_time + (@duration_seconds * 1000)

    # Metrics collection
    metrics = %{
      requests: :atomics.new(1, []),
      successes: :atomics.new(1, []),
      errors: :atomics.new(1, []),
      latencies: :queue.new()
    }

    # Start load generation tasks
    load_tasks = Enum.map(1..100, fn worker_id ->
      Task.async(fn ->
        generate_load(worker_id, scenarios, end_time, metrics)
      end)
    end)

    # Start metrics collector
    metrics_task = Task.async(fn ->
      collect_metrics(metrics, end_time)
    end)

    # Wait for completion
    Task.await_many(load_tasks, :infinity)
    metrics_data = Task.await(metrics_task, :infinity)

    %{
      duration: @duration_seconds,
      metrics: metrics_data,
      start_time: start_time,
      end_time: end_time
    }
  end

  defp generate_load(worker_id, scenarios, end_time, metrics) do
    while System.monotonic_time(:millisecond) < end_time do
      scenario = weighted_random_scenario(scenarios)

      start = System.monotonic_time(:microsecond)
      result = execute_request(scenario.fn)
      latency = System.monotonic_time(:microsecond) - start

      # Update metrics
      :atomics.add(metrics.requests, 1, 1)

      if result == :ok do
        :atomics.add(metrics.successes, 1, 1)
      else
        :atomics.add(metrics.errors, 1, 1)
      end

      # Add latency sample (sampling to avoid memory bloat)
      if :rand.uniform() < 0.01 do  # 1% sampling
        :queue.in({scenario.name, latency}, metrics.latencies)
      end

      # Dynamic sleep based on target RPS
      sleep_time = calculate_sleep_time(scenario.target_rps, 100)  # 100 workers
      if sleep_time > 0, do: Process.sleep(sleep_time)
    end
  end

  defp execute_request(request_fn) do
    try do
      case request_fn.() do
        {:ok, _response} -> :ok
        {:error, _reason} -> :error
      end
    rescue
      _ -> :error
    catch
      _, _ -> :error
    end
  end

  defp collect_metrics(metrics, end_time) do
    start_time = System.monotonic_time(:millisecond)
    interval_ms = 1000  # Collect every second

    time_series = []

    while System.monotonic_time(:millisecond) < end_time do
      Process.sleep(interval_ms)

      snapshot = %{
        timestamp: System.monotonic_time(:millisecond) - start_time,
        requests: :atomics.get(metrics.requests, 1),
        successes: :atomics.get(metrics.successes, 1),
        errors: :atomics.get(metrics.errors, 1)
      }

      time_series = [snapshot | time_series]
    end

    # Collect final latencies
    latencies = :queue.to_list(metrics.latencies)

    %{
      time_series: Enum.reverse(time_series),
      latencies: latencies,
      total_requests: :atomics.get(metrics.requests, 1),
      total_successes: :atomics.get(metrics.successes, 1),
      total_errors: :atomics.get(metrics.errors, 1)
    }
  end

  defp weighted_random_scenario(scenarios) do
    total_weight = Enum.sum(Enum.map(scenarios, & &1.weight))
    random = :rand.uniform() * total_weight

    Enum.reduce_while(scenarios, random, fn scenario, acc ->
      if acc <= scenario.weight do
        {:halt, scenario}
      else
        {:cont, acc - scenario.weight}
      end
    end)
  end

  defp calculate_sleep_time(target_rps, num_workers) do
    rps_per_worker = target_rps / num_workers
    ms_between_requests = 1000 / rps_per_worker
    round(ms_between_requests)
  end

  # Request implementations
  defp lite_analysis_request(test_data) do
    api_key = Enum.random(test_data.api_keys)

    body = Jason.encode!(%{
      "text" => generate_test_content(100),
      "mode" => "lite"
    })

    case HTTPoison.post(
      "#{@base_url}/api/v1/analyze",
      body,
      [
        {"x-api-key", api_key},
        {"content-type", "application/json"}
      ],
      timeout: 5000,
      recv_timeout: 5000
    ) do
      {:ok, %{status_code: code}} when code in 200..299 -> {:ok, :success}
      {:ok, %{status_code: 429}} -> {:ok, :rate_limited}
      {:ok, %{status_code: code}} -> {:error, {:http_error, code}}
      {:error, reason} -> {:error, reason}
    end
  end

  defp pro_analysis_request(test_data) do
    api_key = Enum.random(test_data.api_keys)

    body = Jason.encode!(%{
      "text" => generate_test_content(500),
      "mode" => "pro"
    })

    case HTTPoison.post(
      "#{@base_url}/api/v1/analyze",
      body,
      [
        {"x-api-key", api_key},
        {"content-type", "application/json"}
      ],
      timeout: 10_000,
      recv_timeout: 10_000
    ) do
      {:ok, %{status_code: code}} when code in 200..299 -> {:ok, :success}
      {:ok, %{status_code: 429}} -> {:ok, :rate_limited}
      {:ok, %{status_code: code}} -> {:error, {:http_error, code}}
      {:error, reason} -> {:error, reason}
    end
  end

  defp auth_flow_request(test_data) do
    user = Enum.random(test_data.users)

    body = Jason.encode!(%{
      "email" => user.email,
      "password" => "password123"
    })

    case HTTPoison.post(
      "#{@base_url}/api/v1/auth/login",
      body,
      [{"content-type", "application/json"}],
      timeout: 2000,
      recv_timeout: 2000
    ) do
      {:ok, %{status_code: 200, body: response_body}} ->
        case Jason.decode(response_body) do
          {:ok, %{"token" => token}} ->
            # Try to use the token
            HTTPoison.get(
              "#{@base_url}/api/v1/users/me",
              [{"authorization", "Bearer #{token}"}],
              timeout: 2000
            )
            {:ok, :success}
          _ ->
            {:error, :invalid_response}
        end
      {:ok, %{status_code: code}} ->
        {:error, {:http_error, code}}
      {:error, reason} ->
        {:error, reason}
    end
  end

  defp mixed_workload_request(test_data) do
    case :rand.uniform(4) do
      1 -> lite_analysis_request(test_data)
      2 -> pro_analysis_request(test_data)
      3 -> auth_flow_request(test_data)
      4 ->
        # Stats request
        workspace = Enum.random(test_data.workspaces)
        user = workspace.owner
        {:ok, token, _} = Sparkline.Auth.Guardian.encode_and_sign(user)

        HTTPoison.get(
          "#{@base_url}/api/v1/workspaces/#{workspace.id}/stats",
          [{"authorization", "Bearer #{token}"}],
          timeout: 2000
        )
    end
  end

  defp generate_test_content(word_count) do
    words = [
      "amazing", "product", "service", "quality", "experience",
      "recommend", "excellent", "value", "fast", "reliable",
      "professional", "satisfied", "impressed", "outstanding", "perfect"
    ]

    1..word_count
    |> Enum.map(fn _ -> Enum.random(words) end)
    |> Enum.join(" ")
  end

  defp analyze_results(results) do
    metrics = results.metrics

    IO.puts("\n" <> IO.ANSI.cyan() <> "=== Load Test Results ===" <> IO.ANSI.reset())

    # Calculate statistics
    total_requests = metrics.total_requests
    total_successes = metrics.total_successes
    total_errors = metrics.total_errors
    error_rate = if total_requests > 0, do: (total_errors / total_requests) * 100, else: 0
    rps = total_requests / results.duration

    IO.puts("\n" <> IO.ANSI.bright() <> "Overall Statistics:" <> IO.ANSI.reset())
    IO.puts("  Total Requests: #{total_requests}")
    IO.puts("  Successful: #{total_successes}")
    IO.puts("  Errors: #{total_errors}")
    IO.puts("  Error Rate: #{Float.round(error_rate, 2)}%")
    IO.puts("  Average RPS: #{Float.round(rps, 2)}")

    # Latency analysis
    if not Enum.empty?(metrics.latencies) do
      latencies_ms = Enum.map(metrics.latencies, fn {_name, lat} -> lat / 1000 end)
      sorted_latencies = Enum.sort(latencies_ms)

      p50 = percentile(sorted_latencies, 50)
      p95 = percentile(sorted_latencies, 95)
      p99 = percentile(sorted_latencies, 99)

      IO.puts("\n" <> IO.ANSI.bright() <> "Latency Percentiles (ms):" <> IO.ANSI.reset())
      IO.puts("  P50: #{Float.round(p50, 2)}")
      IO.puts("  P95: #{Float.round(p95, 2)}")
      IO.puts("  P99: #{Float.round(p99, 2)}")
    end

    # Performance targets check
    IO.puts("\n" <> IO.ANSI.bright() <> "Performance Targets:" <> IO.ANSI.reset())

    if rps >= 1000 do
      IO.puts(IO.ANSI.green() <> "  ✓ RPS target met (#{Float.round(rps, 0)} >= 1000)" <> IO.ANSI.reset())
    else
      IO.puts(IO.ANSI.red() <> "  ✗ RPS target not met (#{Float.round(rps, 0)} < 1000)" <> IO.ANSI.reset())
    end

    if error_rate < 0.1 do
      IO.puts(IO.ANSI.green() <> "  ✓ Error rate acceptable (#{Float.round(error_rate, 3)}% < 0.1%)" <> IO.ANSI.reset())
    else
      IO.puts(IO.ANSI.red() <> "  ✗ Error rate too high (#{Float.round(error_rate, 3)}% >= 0.1%)" <> IO.ANSI.reset())
    end

    IO.puts(IO.ANSI.cyan() <> "=========================" <> IO.ANSI.reset())
  end

  defp percentile(sorted_list, p) do
    index = round((p / 100) * length(sorted_list))
    Enum.at(sorted_list, max(0, index - 1), 0)
  end

  defp generate_report(results) do
    report_path = "load_tests/reports/api_load_test_#{timestamp()}.json"
    File.mkdir_p!("load_tests/reports")

    report = %{
      timestamp: DateTime.utc_now(),
      duration_seconds: results.duration,
      metrics: results.metrics,
      environment: %{
        base_url: @base_url,
        workers: 100
      }
    }

    File.write!(report_path, Jason.encode!(report, pretty: true))
    IO.puts("\nReport saved to: #{report_path}")
  end

  defp timestamp do
    DateTime.utc_now()
    |> DateTime.to_string()
    |> String.replace(~r/[^0-9]/, "")
    |> String.slice(0, 14)
  end
end

# Run if executed directly
if System.get_env("RUN_LOAD_TEST") == "true" do
  Sparkline.LoadTests.ApiLoadTest.run()
end
