defmodule Prismatic.AutoCrawler.PerformanceTest do
  @moduledoc """
  Performance benchmarks for AutoCrawler system.

  ARCHER SUPREME Step 11: Performance validation
  - Throughput benchmarks under various loads
  - Memory usage profiling
  - ML inference performance
  - Concurrent crawl scalability
  - Resource cleanup validation
  """
  use ExUnit.Case, async: false

  alias Prismatic.AutoCrawler.ML.{PageClassifier, RelevanceScorer, TemplateClustering}
  alias Prismatic.AutoCrawler.{Orchestrator, Parser}

  require Logger

  @moduletag :performance
  @moduletag timeout: :timer.minutes(15)

  # Performance test configurations
  @performance_configs %{
    light_load: %{
      max_pages: 25,
      concurrent_crawls: 2,
      rate_limit: 5,
      # pages/second
      expected_throughput: 3.0
    },
    medium_load: %{
      max_pages: 100,
      concurrent_crawls: 5,
      rate_limit: 10,
      expected_throughput: 8.0
    },
    heavy_load: %{
      max_pages: 200,
      concurrent_crawls: 10,
      rate_limit: 15,
      expected_throughput: 12.0
    }
  }

  # Resource limits
  @memory_limits %{
    # MB
    light_load: 200,
    # MB
    medium_load: 400,
    # MB
    heavy_load: 800
  }

  setup_all do
    # Start performance monitoring
    :telemetry.attach_many(
      "autocrawler-performance",
      [
        [:autocrawler, :fetch, :complete],
        [:autocrawler, :parse, :complete],
        [:autocrawler, :ml, :classify],
        [:autocrawler, :memory, :sample]
      ],
      &handle_telemetry_event/4,
      %{test_pid: self()}
    )

    on_exit(fn ->
      :telemetry.detach("autocrawler-performance")
    end)

    {:ok, %{}}
  end

  describe "Throughput Benchmarks" do
    test "light load performance" do
      config = @performance_configs.light_load
      memory_limit = @memory_limits.light_load

      results = run_performance_benchmark("light_load", config, memory_limit)

      assert results.average_throughput >= config.expected_throughput * 0.8,
             "Throughput below 80% of expected: #{Float.round(results.average_throughput, 2)} < #{config.expected_throughput * 0.8}"

      assert results.peak_memory_mb <= memory_limit,
             "Memory usage exceeded limit: #{Float.round(results.peak_memory_mb, 1)} MB > #{memory_limit} MB"

      Logger.info(
        "✅ Light load: #{Float.round(results.average_throughput, 2)} pages/sec, #{Float.round(results.peak_memory_mb, 1)} MB peak"
      )
    end

    test "medium load performance" do
      config = @performance_configs.medium_load
      memory_limit = @memory_limits.medium_load

      results = run_performance_benchmark("medium_load", config, memory_limit)

      assert results.average_throughput >= config.expected_throughput * 0.8,
             "Throughput below 80% of expected: #{Float.round(results.average_throughput, 2)} < #{config.expected_throughput * 0.8}"

      assert results.peak_memory_mb <= memory_limit,
             "Memory usage exceeded limit: #{Float.round(results.peak_memory_mb, 1)} MB > #{memory_limit} MB"

      Logger.info(
        "✅ Medium load: #{Float.round(results.average_throughput, 2)} pages/sec, #{Float.round(results.peak_memory_mb, 1)} MB peak"
      )
    end

    test "heavy load performance" do
      config = @performance_configs.heavy_load
      memory_limit = @memory_limits.heavy_load

      results = run_performance_benchmark("heavy_load", config, memory_limit)

      # More lenient for heavy load
      assert results.average_throughput >= config.expected_throughput * 0.6,
             "Throughput below 60% of expected: #{Float.round(results.average_throughput, 2)} < #{config.expected_throughput * 0.6}"

      assert results.peak_memory_mb <= memory_limit,
             "Memory usage exceeded limit: #{Float.round(results.peak_memory_mb, 1)} MB > #{memory_limit} MB"

      Logger.info(
        "✅ Heavy load: #{Float.round(results.average_throughput, 2)} pages/sec, #{Float.round(results.peak_memory_mb, 1)} MB peak"
      )
    end
  end

  describe "ML Performance Benchmarks" do
    test "page classifier inference speed" do
      # Generate test features
      test_features = generate_test_features(1000)

      start_time = System.monotonic_time(:microsecond)

      # Batch classify
      results =
        Enum.map(test_features, fn features ->
          {:ok, classification} = PageClassifier.classify(features)
          classification
        end)

      end_time = System.monotonic_time(:microsecond)
      duration_ms = (end_time - start_time) / 1000

      # Performance metrics
      classifications_per_second = length(results) / (duration_ms / 1000)
      avg_latency_ms = duration_ms / length(results)

      # Assertions
      assert classifications_per_second >= 500,
             "Classification speed too slow: #{Float.round(classifications_per_second, 1)} < 500 classifications/sec"

      assert avg_latency_ms <= 10,
             "Average latency too high: #{Float.round(avg_latency_ms, 2)} ms > 10 ms"

      # Verify accuracy
      valid_results = Enum.count(results, fn r -> r.confidence >= 0.6 end)
      accuracy_rate = valid_results / length(results)

      assert accuracy_rate >= 0.8,
             "Classification accuracy too low: #{Float.round(accuracy_rate * 100, 1)}% < 80%"

      Logger.info(
        "✅ Page classifier: #{Float.round(classifications_per_second, 1)} ops/sec, #{Float.round(avg_latency_ms, 2)}ms avg latency"
      )
    end

    test "relevance scorer performance" do
      # Generate test data with query context
      test_data = generate_relevance_test_data(500)

      start_time = System.monotonic_time(:microsecond)

      # Score relevance
      results =
        Enum.map(test_data, fn {features, query} ->
          {:ok, score} = RelevanceScorer.score_relevance(features, query)
          score
        end)

      end_time = System.monotonic_time(:microsecond)
      duration_ms = (end_time - start_time) / 1000

      # Performance metrics
      scores_per_second = length(results) / (duration_ms / 1000)
      avg_latency_ms = duration_ms / length(results)

      assert scores_per_second >= 300,
             "Scoring speed too slow: #{Float.round(scores_per_second, 1)} < 300 scores/sec"

      assert avg_latency_ms <= 15,
             "Average latency too high: #{Float.round(avg_latency_ms, 2)} ms > 15 ms"

      Logger.info(
        "✅ Relevance scorer: #{Float.round(scores_per_second, 1)} ops/sec, #{Float.round(avg_latency_ms, 2)}ms avg latency"
      )
    end

    test "template clustering batch performance" do
      # Generate varied template features
      template_batches = [
        generate_template_batch("product", 50),
        generate_template_batch("article", 50),
        generate_template_batch("search", 50)
      ]

      results =
        Enum.map(template_batches, fn batch ->
          start_time = System.monotonic_time(:microsecond)
          {:ok, clusters} = TemplateClustering.cluster_templates(batch)
          end_time = System.monotonic_time(:microsecond)

          duration_ms = (end_time - start_time) / 1000
          throughput = length(batch) / (duration_ms / 1000)

          %{
            batch_size: length(batch),
            clusters_found: length(clusters),
            duration_ms: duration_ms,
            throughput: throughput
          }
        end)

      # Verify performance across batch sizes
      for result <- results do
        assert result.throughput >= 20,
               "Clustering throughput too low: #{Float.round(result.throughput, 1)} < 20 templates/sec"

        assert result.duration_ms <= 5000,
               "Clustering duration too high: #{Float.round(result.duration_ms, 1)} ms > 5000 ms"

        assert result.clusters_found >= 1,
               "No clusters found for batch of #{result.batch_size}"
      end

      avg_throughput = Enum.map(results, & &1.throughput) |> (Enum.sum() / length(results))

      Logger.info(
        "✅ Template clustering: #{Float.round(avg_throughput, 1)} templates/sec average"
      )
    end
  end

  describe "Memory and Resource Management" do
    test "memory stability under sustained load" do
      # Start memory monitoring
      memory_samples = start_memory_monitoring()

      # Run sustained crawling
      configs =
        Enum.map(1..3, fn i ->
          %{
            domains: ["httpbin.org"],
            max_pages: 30,
            rate_limit: 8,
            run_id_suffix: "mem_test_#{i}"
          }
        end)

      # Start multiple crawls
      run_ids =
        Enum.map(configs, fn config ->
          {:ok, run_id} = Orchestrator.start_crawl(config)
          run_id
        end)

      # Let them run for a while
      :timer.sleep(30_000)

      # Wait for completion
      Enum.each(run_ids, &wait_for_completion(&1, 120_000))

      # Stop monitoring and analyze
      final_samples = stop_memory_monitoring(memory_samples)

      # Memory growth analysis
      initial_memory = List.first(final_samples).memory_mb
      peak_memory = Enum.map(final_samples, & &1.memory_mb) |> Enum.max()
      final_memory = List.last(final_samples).memory_mb

      memory_growth = final_memory - initial_memory
      memory_peak_ratio = peak_memory / initial_memory

      # Assertions
      assert memory_growth <= 100,
             "Excessive memory growth: #{Float.round(memory_growth, 1)} MB"

      assert memory_peak_ratio <= 3.0,
             "Memory peak too high: #{Float.round(memory_peak_ratio, 2)}x initial"

      # Verify memory cleanup after crawls
      # Allow garbage collection
      :timer.sleep(5000)
      :erlang.garbage_collect()

      cleanup_memory = :erlang.memory(:total) / 1_024 / 1_024
      cleanup_growth = cleanup_memory - initial_memory

      assert cleanup_growth <= 50,
             "Poor memory cleanup: #{Float.round(cleanup_growth, 1)} MB remaining"

      Logger.info(
        "✅ Memory stability: #{Float.round(memory_growth, 1)} MB growth, #{Float.round(memory_peak_ratio, 2)}x peak ratio"
      )
    end

    test "resource cleanup after errors" do
      # Track initial resources
      initial_processes = length(Process.list())
      initial_memory = :erlang.memory(:total)

      # Create crawls with intentional failures
      configs =
        Enum.map(1..5, fn i ->
          %{
            domains: ["httpbin.org/status/500", "invalid-domain-#{i}.example"],
            max_pages: 10,
            rate_limit: 5,
            # Short timeout to force failures
            timeout: 5000
          }
        end)

      # Start crawls (expect failures)
      run_ids =
        Enum.map(configs, fn config ->
          {:ok, run_id} = Orchestrator.start_crawl(config)
          run_id
        end)

      # Wait for all to complete/fail
      Enum.each(run_ids, fn run_id ->
        wait_for_completion_or_failure(run_id, 60_000)
      end)

      # Allow cleanup time
      :timer.sleep(5000)
      :erlang.garbage_collect()

      # Check resource cleanup
      final_processes = length(Process.list())
      final_memory = :erlang.memory(:total)

      process_growth = final_processes - initial_processes
      memory_growth_mb = (final_memory - initial_memory) / 1_024 / 1_024

      # Should have cleaned up properly
      assert process_growth <= 10,
             "Too many processes leaked: #{process_growth}"

      assert memory_growth_mb <= 30,
             "Memory not cleaned up: #{Float.round(memory_growth_mb, 1)} MB"

      Logger.info(
        "✅ Resource cleanup: #{process_growth} process growth, #{Float.round(memory_growth_mb, 1)} MB memory growth"
      )
    end

    test "concurrent crawl resource isolation" do
      # Start resource monitoring
      initial_state = capture_resource_state()

      # Start multiple concurrent crawls with different configurations
      crawl_configs = [
        %{domains: ["httpbin.org/uuid"], max_pages: 20, rate_limit: 5},
        %{domains: ["httpbin.org/json"], max_pages: 15, rate_limit: 8},
        %{domains: ["httpbin.org/html"], max_pages: 25, rate_limit: 6},
        %{domains: ["httpbin.org/xml"], max_pages: 18, rate_limit: 7}
      ]

      run_ids =
        Enum.map(crawl_configs, fn config ->
          {:ok, run_id} = Orchestrator.start_crawl(config)
          run_id
        end)

      # Monitor resource usage during concurrent execution
      resource_samples = []

      # Sample resources every 2 seconds for 30 seconds
      resource_samples =
        Enum.reduce(1..15, [], fn _, acc ->
          sample = capture_resource_state()
          :timer.sleep(2000)
          [sample | acc]
        end)

      # Wait for all crawls to complete
      Enum.each(run_ids, &wait_for_completion(&1, 90_000))

      # Analyze resource isolation
      final_state = capture_resource_state()

      # Verify no resource contention issues
      max_memory_sample = Enum.map(resource_samples, & &1.memory_mb) |> Enum.max()
      # Expected + overhead
      memory_efficiency = max_memory_sample / (initial_state.memory_mb + 300)

      assert memory_efficiency <= 2.0,
             "Poor memory efficiency with concurrent crawls: #{Float.round(memory_efficiency, 2)}x"

      # Verify process count stayed reasonable
      max_processes = Enum.map(resource_samples, & &1.process_count) |> Enum.max()
      process_efficiency = max_processes / initial_state.process_count

      assert process_efficiency <= 2.5,
             "Excessive process creation: #{Float.round(process_efficiency, 2)}x initial"

      Logger.info(
        "✅ Concurrent isolation: #{Float.round(memory_efficiency, 2)}x memory, #{Float.round(process_efficiency, 2)}x processes"
      )
    end
  end

  describe "Scalability Benchmarks" do
    test "horizontal scaling simulation" do
      # Simulate scaling from 1 to 8 concurrent crawlers
      scaling_results =
        Enum.map([1, 2, 4, 8], fn concurrency ->
          run_scaling_test(concurrency)
        end)

      # Analyze scaling efficiency
      base_throughput = List.first(scaling_results).throughput

      for {result, concurrency} <- Enum.zip(scaling_results, [1, 2, 4, 8]) do
        scaling_factor = result.throughput / base_throughput
        efficiency = scaling_factor / concurrency

        # Should scale reasonably well
        if concurrency <= 4 do
          assert efficiency >= 0.7,
                 "Poor scaling efficiency at #{concurrency}x: #{Float.round(efficiency * 100, 1)}%"
        else
          # More lenient for higher concurrency
          assert efficiency >= 0.5,
                 "Poor scaling efficiency at #{concurrency}x: #{Float.round(efficiency * 100, 1)}%"
        end

        Logger.info(
          "✅ #{concurrency}x concurrency: #{Float.round(result.throughput, 1)} pages/sec, #{Float.round(efficiency * 100, 1)}% efficiency"
        )
      end
    end

    test "queue pressure handling" do
      # Create high queue pressure with burst requests
      queue_config = %{
        domains: ["httpbin.org"],
        max_pages: 150,
        rate_limit: 20,
        burst_mode: true
      }

      start_time = System.monotonic_time(:millisecond)
      {:ok, run_id} = Orchestrator.start_crawl(queue_config)

      # Monitor queue depth during execution
      queue_samples = []

      # Sample queue depth every second for 20 seconds
      queue_samples =
        Enum.reduce(1..20, [], fn _, acc ->
          {:ok, status} = Orchestrator.get_status(run_id)

          sample = %{
            timestamp: System.monotonic_time(:millisecond),
            queue_depth: status.queue_depth || 0,
            pages_crawled: status.pages_crawled || 0
          }

          :timer.sleep(1000)
          [sample | acc]
        end)

      wait_for_completion(run_id, 120_000)
      end_time = System.monotonic_time(:millisecond)

      # Analyze queue behavior
      max_queue_depth = Enum.map(queue_samples, & &1.queue_depth) |> Enum.max()

      avg_queue_depth =
        Enum.map(queue_samples, & &1.queue_depth) |> (Enum.sum() / length(queue_samples))

      duration_sec = (end_time - start_time) / 1000
      {:ok, final_results} = Orchestrator.get_results(run_id)
      final_throughput = final_results.pages_crawled / duration_sec

      # Queue should remain manageable
      assert max_queue_depth <= 200,
             "Queue depth too high: #{max_queue_depth}"

      assert avg_queue_depth <= 50,
             "Average queue depth too high: #{Float.round(avg_queue_depth, 1)}"

      # Should still maintain reasonable throughput
      assert final_throughput >= 10,
             "Throughput degraded under pressure: #{Float.round(final_throughput, 1)} pages/sec"

      Logger.info(
        "✅ Queue pressure: max #{max_queue_depth}, avg #{Float.round(avg_queue_depth, 1)}, throughput #{Float.round(final_throughput, 1)} pages/sec"
      )
    end
  end

  # Helper functions

  defp run_performance_benchmark(test_name, config, memory_limit) do
    Logger.info("🔥 Starting performance benchmark: #{test_name}")

    start_time = System.monotonic_time(:millisecond)
    initial_memory = :erlang.memory(:total) / 1_024 / 1_024

    # Start concurrent crawls
    run_ids =
      Enum.map(1..config.concurrent_crawls, fn i ->
        crawl_config = %{
          domains: ["httpbin.org"],
          max_pages: div(config.max_pages, config.concurrent_crawls),
          rate_limit: config.rate_limit,
          run_id_suffix: "perf_#{test_name}_#{i}"
        }

        {:ok, run_id} = Orchestrator.start_crawl(crawl_config)
        run_id
      end)

    # Monitor memory during execution
    memory_samples = start_memory_monitoring()

    # Wait for all crawls to complete
    Enum.each(run_ids, &wait_for_completion(&1, 300_000))

    end_time = System.monotonic_time(:millisecond)
    final_memory_samples = stop_memory_monitoring(memory_samples)

    # Calculate metrics
    duration_sec = (end_time - start_time) / 1000

    total_pages =
      Enum.reduce(run_ids, 0, fn run_id, acc ->
        {:ok, results} = Orchestrator.get_results(run_id)
        acc + results.pages_crawled
      end)

    average_throughput = total_pages / duration_sec
    peak_memory_mb = Enum.map(final_memory_samples, & &1.memory_mb) |> Enum.max()

    %{
      test_name: test_name,
      duration_sec: duration_sec,
      total_pages: total_pages,
      average_throughput: average_throughput,
      peak_memory_mb: peak_memory_mb,
      memory_growth_mb: peak_memory_mb - initial_memory
    }
  end

  defp run_scaling_test(concurrency) do
    config = %{
      domains: ["httpbin.org"],
      # Per crawler
      max_pages: 20,
      rate_limit: 8,
      concurrent_crawls: concurrency
    }

    start_time = System.monotonic_time(:millisecond)

    run_ids =
      Enum.map(1..concurrency, fn i ->
        crawl_config = %{
          domains: config.domains,
          max_pages: config.max_pages,
          rate_limit: config.rate_limit,
          run_id_suffix: "scale_#{concurrency}_#{i}"
        }

        {:ok, run_id} = Orchestrator.start_crawl(crawl_config)
        run_id
      end)

    Enum.each(run_ids, &wait_for_completion(&1, 120_000))

    end_time = System.monotonic_time(:millisecond)
    duration_sec = (end_time - start_time) / 1000

    total_pages =
      Enum.reduce(run_ids, 0, fn run_id, acc ->
        {:ok, results} = Orchestrator.get_results(run_id)
        acc + results.pages_crawled
      end)

    %{
      concurrency: concurrency,
      duration_sec: duration_sec,
      total_pages: total_pages,
      throughput: total_pages / duration_sec
    }
  end

  defp wait_for_completion(run_id, timeout) do
    end_time = System.monotonic_time(:millisecond) + timeout
    wait_for_completion_loop(run_id, end_time)
  end

  defp wait_for_completion_loop(run_id, end_time) do
    if System.monotonic_time(:millisecond) > end_time do
      flunk("Crawl #{run_id} did not complete within timeout")
    end

    case Orchestrator.get_status(run_id) do
      {:ok, %{state: :completed}} ->
        :ok

      {:ok, %{state: :failed}} ->
        flunk("Crawl #{run_id} failed")

      {:ok, %{state: :shutdown}} ->
        :ok

      {:ok, _} ->
        :timer.sleep(1000)
        wait_for_completion_loop(run_id, end_time)

      {:error, reason} ->
        flunk("Failed to get status for #{run_id}: #{inspect(reason)}")
    end
  end

  defp wait_for_completion_or_failure(run_id, timeout) do
    end_time = System.monotonic_time(:millisecond) + timeout
    wait_for_completion_or_failure_loop(run_id, end_time)
  end

  defp wait_for_completion_or_failure_loop(run_id, end_time) do
    if System.monotonic_time(:millisecond) > end_time do
      flunk("Crawl #{run_id} did not complete or fail within timeout")
    end

    case Orchestrator.get_status(run_id) do
      {:ok, %{state: state}} when state in [:completed, :failed, :shutdown] ->
        :ok

      {:ok, _} ->
        :timer.sleep(1000)
        wait_for_completion_or_failure_loop(run_id, end_time)

      # Treat errors as completion for this test
      {:error, _} ->
        :ok
    end
  end

  defp start_memory_monitoring do
    Agent.start_link(fn -> [] end, name: :memory_monitor)

    # Start sampling task
    Task.start_link(fn -> memory_sampling_loop() end)

    :memory_monitor
  end

  defp memory_sampling_loop do
    sample = %{
      timestamp: System.system_time(:millisecond),
      memory_mb: :erlang.memory(:total) / 1_024 / 1_024,
      process_count: length(Process.list())
    }

    Agent.update(:memory_monitor, fn samples -> [sample | samples] end)

    :timer.sleep(1000)
    memory_sampling_loop()
  end

  defp stop_memory_monitoring(_monitor_ref) do
    samples = Agent.get(:memory_monitor, & &1)
    Agent.stop(:memory_monitor)
    Enum.reverse(samples)
  end

  defp capture_resource_state do
    %{
      timestamp: System.system_time(:millisecond),
      memory_mb: :erlang.memory(:total) / 1_024 / 1_024,
      process_count: length(Process.list()),
      reductions: element(0, :erlang.statistics(:reductions))
    }
  end

  defp generate_test_features(count) do
    Enum.map(1..count, fn _ ->
      %{
        # DOM features (17)
        dom_depth: Enum.random(1..20),
        total_elements: Enum.random(10..500),
        text_elements: Enum.random(5..200),
        link_elements: Enum.random(0..50),
        image_elements: Enum.random(0..30),
        form_elements: Enum.random(0..5),
        script_elements: Enum.random(0..20),
        style_elements: Enum.random(0..10),
        meta_elements: Enum.random(0..15),
        heading_elements: Enum.random(0..20),
        list_elements: Enum.random(0..10),
        table_elements: Enum.random(0..5),
        semantic_score: :rand.uniform(),
        structural_complexity: :rand.uniform(),
        content_density: :rand.uniform(),
        navigation_signals: :rand.uniform(),
        interactive_elements: Enum.random(0..20),

        # Text features (15)
        total_text_length: Enum.random(100..5000),
        word_count: Enum.random(20..800),
        sentence_count: Enum.random(5..100),
        paragraph_count: Enum.random(2..30),
        avg_word_length: 4 + :rand.uniform() * 4,
        reading_level: 6 + :rand.uniform() * 12,
        title_length: Enum.random(10..100),
        headings_ratio: :rand.uniform(),
        text_link_ratio: :rand.uniform(),
        uppercase_ratio: :rand.uniform() * 0.3,
        punctuation_density: :rand.uniform() * 0.2,
        content_coherence: :rand.uniform(),
        language_confidence: 0.5 + :rand.uniform() * 0.5,
        keyword_density: :rand.uniform() * 0.1,
        content_freshness: :rand.uniform(),

        # Response features (11)
        response_time: Enum.random(100..3000),
        content_length: Enum.random(1000..50_000),
        compression_ratio: 0.3 + :rand.uniform() * 0.4,
        cache_headers: Enum.random(0..5),
        security_headers: Enum.random(0..8),
        redirect_count: Enum.random(0..3),
        tls_version: "1.3",
        cdn_detected: Enum.random([true, false]),
        mobile_optimized: Enum.random([true, false]),
        accessibility_score: :rand.uniform(),
        performance_score: :rand.uniform()
      }
    end)
  end

  defp generate_relevance_test_data(count) do
    queries = [
      "product information",
      "technical documentation",
      "news article",
      "user manual",
      "research paper"
    ]

    Enum.map(1..count, fn _ ->
      features = hd(generate_test_features(1))
      query = Enum.random(queries)
      {features, query}
    end)
  end

  defp generate_template_batch(template_type, count) do
    base_features =
      case template_type do
        "product" ->
          %{
            dom_depth: 8 + Enum.random(-2..2),
            form_elements: 1 + Enum.random(0..2),
            image_elements: 5 + Enum.random(-2..5),
            semantic_score: 0.7 + :rand.uniform() * 0.2
          }

        "article" ->
          %{
            dom_depth: 6 + Enum.random(-2..3),
            heading_elements: 3 + Enum.random(-1..3),
            paragraph_count: 8 + Enum.random(-3..5),
            content_coherence: 0.8 + :rand.uniform() * 0.15
          }

        "search" ->
          %{
            form_elements: 1 + Enum.random(0..1),
            link_elements: 15 + Enum.random(-5..10),
            structural_complexity: 0.6 + :rand.uniform() * 0.3,
            interactive_elements: 8 + Enum.random(-3..5)
          }
      end

    Enum.map(1..count, fn _ ->
      generated = hd(generate_test_features(1))
      Map.merge(generated, base_features)
    end)
  end

  defp handle_telemetry_event(event, measurements, metadata, config) do
    # Log performance events
    case event do
      [:autocrawler, :fetch, :complete] ->
        if measurements.duration > 5000 do
          Logger.warning("Slow fetch: #{measurements.duration}ms for #{metadata.url}")
        end

      [:autocrawler, :memory, :sample] ->
        if measurements.memory_mb > 1000 do
          Logger.warning("High memory usage: #{Float.round(measurements.memory_mb, 1)} MB")
        end

      _ ->
        :ok
    end

    send(config.test_pid, {:telemetry_event, event, measurements, metadata})
  end
end
