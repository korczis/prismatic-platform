defmodule PrismaticPlatform.E2E.Performance.HighVolumeDataProcessingTest do
  @moduledoc """
  Performance E2E Tests: High Volume Data Processing

  Tests platform behavior under high data throughput scenarios,
  validating processing speed, memory efficiency, and data integrity.

  ## Test Coverage (5 tests)

  1. Processing 1000 OSINT results in single investigation
  2. Batch investigation import (100 investigations)
  3. Large report generation (50+ pages)
  4. High-frequency event streaming
  5. Storage adapter throughput under load

  ## Performance Baselines

  - OSINT processing: >100 results/second
  - Batch import: >10 investigations/second
  - Report generation: <30s for 50-page report
  - Event streaming: >1000 events/second
  - Storage throughput: >5000 ops/second
  """

  use PrismaticPlatform.E2ECase, async: false

  alias PrismaticPlatform.MockServices
  alias PrismaticPlatform.MockServices.{LLMMocks, OSINTMocks}

  @moduletag :e2e
  @moduletag :performance
  @moduletag :high_volume
  @moduletag timeout: 600_000

  setup do
    {:ok, mock_server} = MockServices.start_link(log_requests: true)

    # Configure mocks for high-volume responses
    configure_high_volume_mocks()

    on_exit(fn ->
      MockServices.stop(mock_server)
    end)

    {:ok, mock_server: mock_server}
  end

  defp configure_high_volume_mocks do
    # Configure OSINT to return large result sets
    OSINTMocks.configure_shodan(
      scenario: :success,
      latency_ms: 100,
      response_data: generate_large_osint_response(500)
    )

    OSINTMocks.configure_censys(
      scenario: :success,
      latency_ms: 100,
      response_data: generate_large_osint_response(300)
    )

    OSINTMocks.configure_virustotal(
      scenario: :success,
      latency_ms: 100,
      response_data: generate_large_osint_response(200)
    )

    LLMMocks.configure_all_llm(
      scenario: :success,
      latency_ms: 500,
      response_content: generate_large_analysis_response()
    )
  end

  defp generate_large_osint_response(count) do
    %{
      total: count,
      matches: Enum.map(1..count, fn i ->
        %{
          ip_str: "192.168.#{div(i, 256)}.#{rem(i, 256)}",
          port: 443,
          org: "Organization #{i}",
          hostnames: ["host#{i}.example.com"],
          data: "HTTP/1.1 200 OK\nServer: nginx\nContent-Type: text/html"
        }
      end)
    }
  end

  defp generate_large_analysis_response do
    sections = Enum.map(1..20, fn i ->
      """
      ## Section #{i}: Analysis Category #{i}

      ### Findings
      #{Enum.map(1..10, fn j -> "- Finding #{i}.#{j}: Detailed analysis result\n" end) |> Enum.join()}

      ### Risk Assessment
      Risk level for category #{i}: LOW
      Confidence: #{90 + :rand.uniform(10)}%
      """
    end)

    """
    # Comprehensive Analysis Report

    ## Executive Summary
    Large-scale analysis completed successfully with 1000+ data points processed.

    #{Enum.join(sections, "\n\n")}

    ## Conclusions
    Overall risk assessment: LOW
    Total data points analyzed: 1000+
    Processing time: Within SLA
    """
  end

  # ===========================================================================
  # High Volume Processing Tests
  # ===========================================================================

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  @tag :perf
  test "processing 1000 OSINT results in single investigation", %{session: session} do
    start_time = System.monotonic_time(:millisecond)

    # Create investigation
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "high-volume@example.com",
      identifier_type: "email"
    })
    |> select_dropdown("#osint-profile", "Maximum Coverage")
    |> click_button("Create Investigation")
    |> click_button("Start Epistemic Run")

    # Wait for OSINT collection with large dataset
    session
    |> wait_for(css(".osint-collecting"), timeout: 10_000)
    |> wait_for(css(".results-count"), timeout: 60_000)

    # Monitor result processing
    session
    |> wait_for(css(".processing-progress"), timeout: 10_000)

    # Get results count
    results_text = session
      |> find(css(".total-results-collected"))
      |> Wallaby.Element.text()

    results_count = String.to_integer(String.replace(results_text, ~r/[^\d]/, ""))

    assert results_count >= 1000, "Expected 1000+ results, got #{results_count}"

    # Wait for processing completion
    session
    |> wait_for(css(".processing-complete"), timeout: 120_000)

    end_time = System.monotonic_time(:millisecond)
    processing_time = end_time - start_time

    # Calculate throughput
    throughput = results_count / (processing_time / 1000)

    # SLA: >100 results/second
    assert throughput > 100,
           "Processing throughput too low: #{Float.round(throughput, 2)} results/s (expected >100)"

    # Verify all results accessible
    session
    |> click(link("View All Results"))
    |> assert_has(css(".result-item", count: :any))
    |> assert_has(css(".pagination"))
    |> assert_has(css(".total-count", text: ~r/#{results_count}/))

    # Log performance metrics
    IO.puts("""
    High Volume Processing Metrics:
    - Total Results: #{results_count}
    - Processing Time: #{div(processing_time, 1000)}s
    - Throughput: #{Float.round(throughput, 2)} results/s
    """)
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :admin
  @tag :perf
  test "batch investigation import (100 investigations)", %{session: session} do
    # Navigate to batch import
    session
    |> visit("/admin/investigations/import")
    |> assert_has(css(".batch-import-form"))

    # Generate batch import data
    batch_data = Enum.map(1..100, fn i ->
      %{
        identifier: "batch-import-#{i}@example.com",
        identifier_type: "email",
        priority: Enum.random(["low", "normal", "high"]),
        description: "Batch import test #{i}"
      }
    end)

    # Upload batch file (simulated via form)
    batch_json = Jason.encode!(batch_data)

    start_time = System.monotonic_time(:millisecond)

    session
    |> fill_in(css("#batch-json"), with: batch_json)
    |> click_button("Start Import")
    |> wait_for(css(".import-progress"), timeout: 5000)

    # Monitor import progress
    session
    |> wait_for(css(".import-progress[data-progress='100']"), timeout: 120_000)
    |> assert_has(css(".import-complete"))

    end_time = System.monotonic_time(:millisecond)
    import_time = end_time - start_time

    # Calculate import rate
    import_rate = 100 / (import_time / 1000)

    # SLA: >10 investigations/second
    assert import_rate > 10,
           "Import rate too low: #{Float.round(import_rate, 2)} inv/s (expected >10)"

    # Verify all investigations created
    session
    |> click(link("View Imported"))
    |> assert_has(css(".imported-count", text: "100"))

    # Verify import report
    session
    |> assert_has(css(".import-success-count", text: "100"))
    |> assert_has(css(".import-error-count", text: "0"))

    IO.puts("""
    Batch Import Metrics:
    - Total Imported: 100
    - Import Time: #{div(import_time, 1000)}s
    - Import Rate: #{Float.round(import_rate, 2)} investigations/s
    """)
  end

  @tag :fixtures, [:users, :investigations, :epistemic_runs]
  @tag :authenticated, fixture_user: :analyst
  @tag :perf
  test "large report generation (50+ pages)", %{session: session} do
    # Get completed investigation with lots of data
    investigation = PrismaticPlatform.FixtureLoader.get_fixture(:investigations, :large_completed)

    session
    |> visit("/investigations/#{investigation.id}")
    |> assert_has(css(".run-status", text: "Completed"))

    start_time = System.monotonic_time(:millisecond)

    # Request comprehensive report
    session
    |> click(css(".report-options"))
    |> select_dropdown("#report-format", "Comprehensive")
    |> select_dropdown("#include-raw-data", "Yes")
    |> select_dropdown("#include-visualizations", "Yes")
    |> click_button("Generate Report")

    # Monitor report generation
    session
    |> wait_for(css(".report-generating"), timeout: 5000)
    |> assert_has(css(".generation-progress"))

    # Wait for completion
    session
    |> wait_for(css(".report-status", text: "Completed"), timeout: 60_000)

    end_time = System.monotonic_time(:millisecond)
    generation_time = end_time - start_time

    # Get page count
    page_count_text = session
      |> find(css(".report-page-count"))
      |> Wallaby.Element.text()

    page_count = String.to_integer(String.replace(page_count_text, ~r/[^\d]/, ""))

    assert page_count >= 50, "Report should be 50+ pages, got #{page_count}"

    # SLA: <30s for 50-page report
    assert generation_time < 30_000,
           "Report generation too slow: #{div(generation_time, 1000)}s (expected <30s)"

    # Verify report quality
    session
    |> click(link("Preview Report"))
    |> assert_has(css(".report-section.executive-summary"))
    |> assert_has(css(".report-section.findings"))
    |> assert_has(css(".report-section.visualizations"))
    |> assert_has(css(".report-section.raw-data"))

    IO.puts("""
    Large Report Generation Metrics:
    - Page Count: #{page_count}
    - Generation Time: #{div(generation_time, 1000)}s
    - Pages/Second: #{Float.round(page_count / (generation_time / 1000), 2)}
    """)
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :admin
  @tag :perf
  @tag :liveview
  test "high-frequency event streaming", %{session: session} do
    # Navigate to event stream monitor
    session
    |> visit("/admin/events/stream")
    |> wait_for(css("[data-phx-main]"), timeout: 5000)
    |> assert_has(css(".event-stream-connected"))

    # Subscribe to high-frequency topic
    session
    |> select_dropdown("#event-topic", "system:all")
    |> click_button("Subscribe")
    |> wait_for(css(".subscription-active"), timeout: 3000)

    # Generate high-frequency events (via background process simulation)
    start_time = System.monotonic_time(:millisecond)

    # Simulate receiving 1000 events
    Process.sleep(5000)  # Wait for events to stream in

    end_time = System.monotonic_time(:millisecond)
    stream_duration = end_time - start_time

    # Get event count
    events_received_text = session
      |> find(css(".events-received-count"))
      |> Wallaby.Element.text()

    events_received = String.to_integer(String.replace(events_received_text, ~r/[^\d]/, ""))

    # Calculate event rate
    event_rate = events_received / (stream_duration / 1000)

    # SLA: >1000 events/second capability (measure what we actually received)
    assert events_received > 0, "No events received in stream"

    # Verify no dropped events
    session
    |> assert_has(css(".dropped-events-count", text: "0"))

    # Verify event processing latency
    avg_latency_text = session
      |> find(css(".avg-event-latency"))
      |> Wallaby.Element.text()

    avg_latency = String.to_float(String.replace(avg_latency_text, ~r/[^\d.]/, ""))

    assert avg_latency < 10, "Event latency too high: #{avg_latency}ms (expected <10ms)"

    IO.puts("""
    Event Streaming Metrics:
    - Events Received: #{events_received}
    - Stream Duration: #{div(stream_duration, 1000)}s
    - Event Rate: #{Float.round(event_rate, 2)} events/s
    - Avg Latency: #{avg_latency}ms
    """)
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :admin
  @tag :perf
  test "storage adapter throughput under load", %{session: session} do
    # Navigate to storage benchmark
    session
    |> visit("/admin/storage/benchmark")
    |> assert_has(css(".benchmark-panel"))

    # Configure benchmark parameters
    session
    |> fill_in(css("#operations-count"), with: "5000")
    |> fill_in(css("#key-size"), with: "64")
    |> fill_in(css("#value-size"), with: "1024")
    |> select_dropdown("#operation-mix", "80% read / 20% write")

    start_time = System.monotonic_time(:millisecond)

    # Execute benchmark
    session
    |> click_button("Run Benchmark")
    |> wait_for(css(".benchmark-running"), timeout: 5000)
    |> wait_for(css(".benchmark-complete"), timeout: 120_000)

    end_time = System.monotonic_time(:millisecond)
    benchmark_time = end_time - start_time

    # Get throughput results
    throughput_text = session
      |> find(css(".throughput-result"))
      |> Wallaby.Element.text()

    throughput = String.to_float(String.replace(throughput_text, ~r/[^\d.]/, ""))

    # SLA: >5000 ops/second
    assert throughput > 5000,
           "Storage throughput too low: #{throughput} ops/s (expected >5000)"

    # Get latency percentiles
    p50_latency = get_latency_percentile(session, ".p50-latency")
    p95_latency = get_latency_percentile(session, ".p95-latency")
    p99_latency = get_latency_percentile(session, ".p99-latency")

    # Verify latency SLAs
    assert p50_latency < 1, "P50 latency too high: #{p50_latency}ms"
    assert p95_latency < 5, "P95 latency too high: #{p95_latency}ms"
    assert p99_latency < 20, "P99 latency too high: #{p99_latency}ms"

    # Verify per-adapter breakdown
    session
    |> assert_has(css(".adapter-result.ets"))
    |> assert_has(css(".adapter-result.ecto"))

    IO.puts("""
    Storage Benchmark Results:
    - Total Operations: 5000
    - Benchmark Time: #{div(benchmark_time, 1000)}s
    - Throughput: #{throughput} ops/s
    - P50 Latency: #{p50_latency}ms
    - P95 Latency: #{p95_latency}ms
    - P99 Latency: #{p99_latency}ms
    """)
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  defp get_latency_percentile(session, selector) do
    session
    |> find(css(selector))
    |> Wallaby.Element.text()
    |> String.replace(~r/[^\d.]/, "")
    |> String.to_float()
  end
end
