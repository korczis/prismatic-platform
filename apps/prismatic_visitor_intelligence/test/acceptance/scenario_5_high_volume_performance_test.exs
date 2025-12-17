defmodule PrismaticVisitorIntelligence.Acceptance.Scenario5HighVolumePerformanceTest do
  @moduledoc """
  Acceptance Test Scenario 5: High-Volume Performance

  Tests system performance under load:
  - 100+ concurrent visitors across 10 customers
  - Real-time dashboard updates without lag
  - API responses < 500ms under load
  - Pipeline processes all events
  - No memory leaks or performance degradation
  """

  use PrismaticVisitorIntelligence.AcceptanceCase
  

  alias PrismaticVisitorIntelligence.{
    API,
    Pipeline,
    Metrics,
    Dashboard,
    PerformanceMonitor
  }

  @tag :acceptance
  @tag :e2e
  @tag :performance
  @tag :load_test
  @tag timeout: 120_000  # 2 minutes for load test
  test "System handles 100+ concurrent visitors efficiently", %{session: session} do
    # Step 1: Create 10 test customers
    customers = for i <- 1..10 do
      create_test_customer("Customer #{i}")
    end

    # Step 2: Start performance monitoring
    {:ok, monitor} = PerformanceMonitor.start_link()
    PerformanceMonitor.start_recording(monitor)

    # Record initial memory
    initial_memory = :erlang.memory(:total)

    # Step 3: Generate 100+ concurrent visitors (10-15 per customer)
    visitor_tasks = for customer <- customers, _i <- 1..Enum.random(10..15) do
      Task.async(fn ->
        generate_realistic_visitor(customer)
      end)
    end

    # Total visitors
    total_visitors = length(visitor_tasks)
    IO.puts("Generating #{total_visitors} concurrent visitors...")

    # Step 4: While visitors are being generated, test dashboard responsiveness
    dashboard_customer = List.first(customers)

    # Measure dashboard initial load time
    {dashboard_load_time, _} = measure_performance(fn ->
      session
      |> visit("/dashboard/visitors?customer_id=#{dashboard_customer.id}")
      |> assert_has(Query.css("[data-test='dashboard-loaded']"))
    end)

    assert dashboard_load_time < 2000, "Dashboard load time #{dashboard_load_time}ms exceeds 2000ms"

    # Step 5: Test API performance under load (concurrent API calls)
    api_tasks = for customer <- customers, _i <- 1..5 do
      Task.async(fn ->
        measure_performance(fn ->
          API.get_visitors(customer.api_key)
        end)
      end)
    end

    # Step 6: Wait for all visitors to complete
    visitor_results = Task.await_many(visitor_tasks, 60_000)

    # Verify all visitors were created successfully
    assert Enum.all?(visitor_results, &match?({:ok, _}, &1))

    # Step 7: Collect API performance metrics
    api_times = Task.await_many(api_tasks, 10_000)
    |> Enum.map(fn {time_ms, _result} -> time_ms end)

    # Calculate performance statistics
    avg_api_time = calculate_average(api_times)
    p95_api_time = calculate_percentile(api_times, 95)
    p99_api_time = calculate_percentile(api_times, 99)
    max_api_time = Enum.max(api_times)

    # Assert API performance SLAs
    assert avg_api_time < 200, "Average API time #{avg_api_time}ms exceeds 200ms"
    assert p95_api_time < 500, "P95 API time #{p95_api_time}ms exceeds 500ms"
    assert p99_api_time < 1000, "P99 API time #{p99_api_time}ms exceeds 1000ms"
    assert max_api_time < 2000, "Max API time #{max_api_time}ms exceeds 2000ms"

    # Step 8: Test dashboard real-time updates
    # Navigate to dashboard and verify it shows all visitors
    session
    |> visit("/dashboard/visitors?customer_id=#{dashboard_customer.id}")

    expected_count = visitor_results
    |> Enum.count(fn {:ok, visitor} -> visitor.customer_id == dashboard_customer.id end)

    session
    |> assert_has(Query.css("[data-test='visitor-count']", text: "#{expected_count}"))

    # Measure dashboard update latency
    new_visitor_task = Task.async(fn ->
      generate_realistic_visitor(dashboard_customer)
    end)

    start_time = System.monotonic_time(:millisecond)

    # Wait for dashboard to update
    session
    |> assert_has(
      Query.css("[data-test='visitor-count']", text: "#{expected_count + 1}"),
      timeout: 5000
    )

    update_latency = System.monotonic_time(:millisecond) - start_time
    Task.await(new_visitor_task)

    assert update_latency < 1000, "Dashboard update latency #{update_latency}ms exceeds 1000ms"

    # Step 9: Verify pipeline processed all events
    Process.sleep(5000)  # Allow pipeline to complete

    pipeline_stats = Pipeline.get_statistics()
    assert pipeline_stats.events_processed >= total_visitors * 3  # At least 3 events per visitor
    assert pipeline_stats.events_failed == 0
    assert pipeline_stats.avg_processing_time < 100  # milliseconds

    # Step 10: Check for memory leaks
    :erlang.garbage_collect()
    Process.sleep(1000)

    final_memory = :erlang.memory(:total)
    memory_growth = (final_memory - initial_memory) / initial_memory * 100

    assert memory_growth < 50, "Memory grew by #{Float.round(memory_growth, 2)}%, potential memory leak"

    # Step 11: Stop monitoring and get performance report
    report = PerformanceMonitor.stop_recording(monitor)

    # Verify no performance degradation
    assert report.cpu_usage_avg < 80
    assert report.memory_usage_avg < 80
    assert report.io_wait_avg < 10
    assert report.errors_count == 0

    IO.puts("\nPerformance Test Results:")
    IO.puts("  Total Visitors: #{total_visitors}")
    IO.puts("  API Response Times:")
    IO.puts("    Average: #{avg_api_time}ms")
    IO.puts("    P95: #{p95_api_time}ms")
    IO.puts("    P99: #{p99_api_time}ms")
    IO.puts("    Max: #{max_api_time}ms")
    IO.puts("  Dashboard Update Latency: #{update_latency}ms")
    IO.puts("  Memory Growth: #{Float.round(memory_growth, 2)}%")
    IO.puts("  Pipeline Events Processed: #{pipeline_stats.events_processed}")
  end

  @tag :stress_test
  @tag timeout: 180_000  # 3 minutes
  test "System maintains performance during sustained load", %{session: session} do
    # Create test customers
    customers = for i <- 1..5 do
      create_test_customer("Stress Customer #{i}")
    end

    # Monitor performance over time
    performance_samples = []

    # Run sustained load for 2 minutes
    end_time = System.monotonic_time(:second) + 120

    sample_task = Task.async(fn ->
      collect_performance_samples(customers, end_time)
    end)

    # Generate continuous traffic
    traffic_task = Task.async(fn ->
      generate_continuous_traffic(customers, end_time)
    end)

    # Monitor dashboard during load
    dashboard_customer = List.first(customers)
    session
    |> visit("/dashboard/visitors?customer_id=#{dashboard_customer.id}")

    # Periodically check dashboard responsiveness
    for _i <- 1..10 do
      Process.sleep(10_000)  # Every 10 seconds

      {refresh_time, _} = measure_performance(fn ->
        session
        |> click(Query.button("Refresh"))
        |> assert_has(Query.css("[data-test='last-updated']"))
      end)

      assert refresh_time < 1000, "Dashboard refresh exceeded 1000ms during sustained load"
    end

    # Wait for tasks to complete
    samples = Task.await(sample_task, 150_000)
    Task.await(traffic_task, 150_000)

    # Analyze performance degradation
    first_quarter = Enum.take(samples, div(length(samples), 4))
    last_quarter = Enum.take(samples, -div(length(samples), 4))

    avg_first = calculate_average(Enum.map(first_quarter, & &1.response_time))
    avg_last = calculate_average(Enum.map(last_quarter, & &1.response_time))

    degradation = (avg_last - avg_first) / avg_first * 100

    assert degradation < 20, "Performance degraded by #{Float.round(degradation, 2)}% over time"

    # Verify no errors occurred
    error_count = Enum.count(samples, & &1.error != nil)
    assert error_count == 0, "#{error_count} errors occurred during sustained load"
  end

  @tag :burst_traffic
  test "System handles traffic bursts gracefully", %{session: session} do
    customer = create_test_customer("Burst Customer")

    # Normal traffic baseline
    baseline_task = Task.async(fn ->
      for _i <- 1..10 do
        generate_realistic_visitor(customer)
        Process.sleep(1000)
      end
    end)

    Process.sleep(5000)

    # Measure baseline performance
    {baseline_time, _} = measure_performance(fn ->
      API.get_visitors(customer.api_key)
    end)

    # Generate sudden burst (50 visitors in 2 seconds)
    burst_tasks = for _i <- 1..50 do
      Task.async(fn ->
        generate_realistic_visitor(customer)
      end)
    end

    # Measure performance during burst
    burst_measurements = for _i <- 1..10 do
      Process.sleep(200)
      {time, _} = measure_performance(fn ->
        API.get_visitors(customer.api_key)
      end)
      time
    end

    Task.await_many(burst_tasks, 10_000)
    Task.await(baseline_task)

    # API should degrade gracefully, not fail
    max_burst_time = Enum.max(burst_measurements)
    assert max_burst_time < baseline_time * 5, "Performance degraded more than 5x during burst"

    # System should recover quickly
    Process.sleep(5000)

    {recovery_time, _} = measure_performance(fn ->
      API.get_visitors(customer.api_key)
    end)

    assert recovery_time < baseline_time * 1.5, "System didn't recover after burst"
  end

  @tag :pipeline_throughput
  test "Pipeline maintains throughput under load", %{session: session} do
    customers = for i <- 1..3 do
      create_test_customer("Pipeline Customer #{i}")
    end

    # Clear pipeline metrics
    Pipeline.reset_metrics()

    # Generate high event volume
    event_count = 1000
    events = for customer <- customers, _i <- 1..div(event_count, 3) do
      %{
        customer_id: customer.id,
        visitor_id: UUID.uuid4(),
        event_type: Enum.random([:page_view, :click, :form_submit]),
        timestamp: DateTime.utc_now()
      }
    end

    # Send events to pipeline
    start_time = System.monotonic_time(:millisecond)

    event_tasks = Enum.chunk_every(events, 100)
    |> Enum.map(fn chunk ->
      Task.async(fn ->
        Enum.each(chunk, &Pipeline.process_event/1)
      end)
    end)

    Task.await_many(event_tasks, 30_000)

    # Wait for pipeline to process
    Process.sleep(5000)

    end_time = System.monotonic_time(:millisecond)
    total_time = end_time - start_time

    # Get pipeline metrics
    metrics = Pipeline.get_metrics()

    throughput = metrics.events_processed / (total_time / 1000)  # events per second

    assert metrics.events_processed >= event_count * 0.99, "Pipeline dropped events"
    assert throughput > 100, "Pipeline throughput #{Float.round(throughput, 2)} events/s below 100/s"
    assert metrics.avg_latency < 50, "Pipeline latency #{metrics.avg_latency}ms exceeds 50ms"
    assert metrics.error_rate < 0.01, "Pipeline error rate #{metrics.error_rate} exceeds 1%"

    IO.puts("\nPipeline Performance:")
    IO.puts("  Events Processed: #{metrics.events_processed}/#{event_count}")
    IO.puts("  Throughput: #{Float.round(throughput, 2)} events/second")
    IO.puts("  Average Latency: #{metrics.avg_latency}ms")
    IO.puts("  Error Rate: #{Float.round(metrics.error_rate * 100, 2)}%")
  end

  # Helper functions

  defp create_test_customer(name) do
    {:ok, customer} = PrismaticVisitorIntelligence.Customers.create(%{
      name: name,
      plan: "enterprise"
    })

    {:ok, api_key} = API.generate_key(customer.id)
    Map.put(customer, :api_key, api_key)
  end

  defp generate_realistic_visitor(customer) do
    domains = ["salesforce.com", "microsoft.com", "google.com", "apple.com", "amazon.com"]
    pages = ["/", "/products", "/pricing", "/about", "/contact", "/demo", "/features"]

    visitor = %{
      customer_id: customer.id,
      visitor_id: UUID.uuid4(),
      domain: Enum.random(domains),
      session_start: DateTime.utc_now()
    }

    # Generate random page views
    num_pages = Enum.random(1..7)
    for _i <- 1..num_pages do
      Pipeline.track_page_view(%{
        customer_id: customer.id,
        visitor_id: visitor.visitor_id,
        page: Enum.random(pages),
        timestamp: DateTime.utc_now()
      })
      Process.sleep(Enum.random(100..500))
    end

    {:ok, visitor}
  end

  defp calculate_average(numbers) do
    if length(numbers) > 0 do
      Enum.sum(numbers) / length(numbers)
    else
      0
    end
  end

  defp calculate_percentile(numbers, percentile) do
    sorted = Enum.sort(numbers)
    index = round(length(sorted) * percentile / 100)
    Enum.at(sorted, min(index, length(sorted) - 1))
  end

  defp collect_performance_samples(customers, end_time) do
    samples = []

    while System.monotonic_time(:second) < end_time do
      customer = Enum.random(customers)

      {time, result} = measure_performance(fn ->
        API.get_visitors(customer.api_key)
      end)

      sample = %{
        timestamp: DateTime.utc_now(),
        response_time: time,
        error: case result do
          {:ok, _} -> nil
          {:error, error} -> error
        end
      }

      samples = [sample | samples]
      Process.sleep(1000)
    end

    Enum.reverse(samples)
  end

  defp generate_continuous_traffic(customers, end_time) do
    while System.monotonic_time(:second) < end_time do
      customer = Enum.random(customers)

      Task.async(fn ->
        generate_realistic_visitor(customer)
      end)

      Process.sleep(Enum.random(500..1500))
    end
  end
end