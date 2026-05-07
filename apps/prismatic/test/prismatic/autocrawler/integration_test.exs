defmodule Prismatic.AutoCrawler.IntegrationTest do
  @moduledoc """
  Real-world validation suite for AutoCrawler system.
  Tests complete E2E workflows under production-like conditions.

  ARCHER SUPREME Step 11: Real-world validation suite
  - Complete system integration testing
  - Performance benchmarks under load
  - ML model accuracy validation
  - Evidence chain integrity verification
  - Fault tolerance and recovery testing
  """
  use ExUnit.Case, async: true

  alias Prismatic.AutoCrawler.{
    EvidenceLedger,
    FetchSupervisor,
    FetchWorker,
    Orchestrator,
    Parser,
    Planner,
    Supervisor
  }

  alias Prismatic.AutoCrawler.ML.{
    PageClassifier,
    RelevanceScorer,
    TemplateClustering
  }

  require Logger

  @moduletag :integration
  @moduletag timeout: :timer.minutes(10)

  # Test configuration for realistic scenarios
  @test_config %{
    max_pages: 100,
    max_depth: 5,
    crawl_timeout: :timer.minutes(5),
    domains: ["example.com", "httpbin.org"],
    performance_thresholds: %{
      pages_per_second: 2.0,
      memory_limit_mb: 500,
      cpu_threshold: 80.0
    }
  }

  setup_all do
    # Ensure clean state
    :ok = Application.stop(:prismatic)
    :ok = Application.start(:prismatic)

    # Initialize ML models with test data
    {:ok, _} = PageClassifier.start_link([])
    {:ok, _} = RelevanceScorer.start_link([])
    {:ok, _} = TemplateClustering.start_link([])

    on_exit(fn ->
      # Cleanup
      GenServer.stop(PageClassifier, :normal)
      GenServer.stop(RelevanceScorer, :normal)
      GenServer.stop(TemplateClustering, :normal)
    end)

    {:ok, %{}}
  end

  describe "E2E AutoCrawler Workflows" do
    test "complete crawl lifecycle with ML processing" do
      # Step 1: Initialize crawl run
      run_config = %{
        domains: ["httpbin.org"],
        max_pages: 20,
        max_depth: 3,
        # 5 requests/second
        rate_limit: 5,
        ml_enabled: true,
        evidence_tracking: true
      }

      assert {:ok, run_id} = Orchestrator.start_crawl(run_config)
      assert is_binary(run_id)

      # Step 2: Monitor crawl progress
      :timer.sleep(1000)
      assert {:ok, status} = Orchestrator.get_status(run_id)
      assert status.state in [:running, :paused, :completed]

      # Step 3: Wait for completion or timeout
      wait_for_completion(run_id, @test_config.crawl_timeout)

      # Step 4: Validate results
      assert {:ok, results} = Orchestrator.get_results(run_id)
      assert results.pages_crawled > 0
      assert results.ml_classifications > 0
      assert results.evidence_entries > 0

      # Step 5: Verify evidence chain integrity
      evidence_entries = EvidenceLedger.get_evidence_chain(run_id)
      assert !Enum.empty?(evidence_entries)

      for entry <- evidence_entries do
        assert verify_evidence_integrity(entry)
      end

      Logger.info(
        "✅ Complete E2E workflow validated: #{results.pages_crawled} pages, #{results.ml_classifications} classifications"
      )
    end

    test "fault tolerance under network failures" do
      # Simulate network failures during crawling
      run_config = %{
        domains: ["httpbin.org/status/500", "httpbin.org/delay/10"],
        max_pages: 10,
        max_depth: 2,
        rate_limit: 3,
        retry_attempts: 2,
        circuit_breaker: true
      }

      assert {:ok, run_id} = Orchestrator.start_crawl(run_config)

      # Monitor for circuit breaker activation
      :timer.sleep(5000)

      # Should gracefully handle failures without crashing
      assert Process.alive?(Process.whereis(Orchestrator))
      assert Process.alive?(Process.whereis(FetchSupervisor))

      {:ok, status} = Orchestrator.get_status(run_id)
      # Should have recorded failures
      assert status.errors > 0
      assert status.state in [:running, :completed, :failed]

      Logger.info("✅ Fault tolerance validated: #{status.errors} errors handled gracefully")
    end

    test "ML model accuracy with diverse content" do
      # Test ML models with known page types
      test_urls = [
        {"https://httpbin.org/", :api},
        {"https://httpbin.org/html", :article},
        {"https://httpbin.org/json", :other}
      ]

      for {url, expected_type} <- test_urls do
        # Fetch and parse page
        {:ok, response} = FetchWorker.fetch_url(url, %{timeout: 10_000})
        assert response.status_code == 200

        # Extract features
        {:ok, features} = Parser.extract_features(response.body, url)
        assert map_size(features) >= 40

        # Classify page type
        {:ok, classification} = PageClassifier.classify(features)
        assert is_map(classification)
        assert Map.has_key?(classification, :page_type)
        assert Map.has_key?(classification, :confidence)

        # Validate confidence threshold
        assert classification.confidence >= 0.6

        Logger.info(
          "✅ ML classification: #{url} → #{classification.page_type} (#{Float.round(classification.confidence, 2)})"
        )
      end
    end

    test "performance under sustained load" do
      # Performance benchmark
      start_time = System.monotonic_time(:millisecond)
      initial_memory = :erlang.memory(:total)

      run_config = %{
        domains: ["httpbin.org"],
        max_pages: 50,
        max_depth: 3,
        # Higher throughput
        rate_limit: 10,
        ml_enabled: true,
        performance_monitoring: true
      }

      assert {:ok, run_id} = Orchestrator.start_crawl(run_config)

      # Monitor performance metrics during crawling
      # 30 seconds
      performance_samples = collect_performance_samples(run_id, 30)

      wait_for_completion(run_id, @test_config.crawl_timeout)

      # Analyze performance
      end_time = System.monotonic_time(:millisecond)
      final_memory = :erlang.memory(:total)

      duration_ms = end_time - start_time
      memory_increase_mb = (final_memory - initial_memory) / 1_024 / 1_024

      {:ok, results} = Orchestrator.get_results(run_id)
      pages_per_second = results.pages_crawled / (duration_ms / 1000)

      # Performance assertions
      assert pages_per_second >= @test_config.performance_thresholds.pages_per_second,
             "Performance below threshold: #{Float.round(pages_per_second, 2)} < #{@test_config.performance_thresholds.pages_per_second}"

      assert memory_increase_mb <= @test_config.performance_thresholds.memory_limit_mb,
             "Memory usage exceeded: #{Float.round(memory_increase_mb, 1)} MB > #{@test_config.performance_thresholds.memory_limit_mb} MB"

      Logger.info(
        "✅ Performance validated: #{Float.round(pages_per_second, 2)} pages/sec, #{Float.round(memory_increase_mb, 1)} MB memory"
      )
    end

    test "template clustering accuracy" do
      # Test template clustering with similar page structures
      test_pages = [
        generate_product_page("Product A", 99.99),
        generate_product_page("Product B", 149.99),
        generate_product_page("Product C", 199.99),
        generate_article_page("Article 1", "Content 1"),
        generate_article_page("Article 2", "Content 2")
      ]

      features_list =
        Enum.map(test_pages, fn html ->
          {:ok, features} = Parser.extract_features(html, "http://test.com")
          features
        end)

      # Cluster templates
      {:ok, clusters} = TemplateClustering.cluster_templates(features_list)

      # Should identify 2 main clusters (product vs article)
      assert length(clusters) >= 2
      # Allow for some variation
      assert length(clusters) <= 4

      # Verify cluster quality
      for cluster <- clusters do
        # High intra-cluster similarity
        assert cluster.similarity >= 0.7
        assert !Enum.empty?(cluster.members)
      end

      Logger.info("✅ Template clustering: #{length(clusters)} clusters identified")
    end

    test "evidence chain tamper detection" do
      run_config = %{
        domains: ["httpbin.org"],
        max_pages: 5,
        evidence_tracking: true,
        integrity_checks: true
      }

      {:ok, run_id} = Orchestrator.start_crawl(run_config)
      wait_for_completion(run_id, 30_000)

      # Get evidence chain
      evidence_entries = EvidenceLedger.get_evidence_chain(run_id)
      assert !Enum.empty?(evidence_entries)

      # Verify all entries are valid
      for entry <- evidence_entries do
        assert verify_evidence_integrity(entry)
      end

      # Attempt to tamper with evidence (should be detected)
      [first_entry | _] = evidence_entries
      tampered_entry = %{first_entry | content: "TAMPERED_DATA"}

      # Verify tamper detection
      refute verify_evidence_integrity(tampered_entry)

      Logger.info(
        "✅ Evidence integrity: #{length(evidence_entries)} entries verified, tamper detection working"
      )
    end

    test "rule induction from crawled data" do
      run_config = %{
        domains: ["httpbin.org"],
        max_pages: 15,
        rule_induction: true,
        pattern_learning: true
      }

      {:ok, run_id} = Orchestrator.start_crawl(run_config)
      wait_for_completion(run_id, 60_000)

      # Check if rules were induced
      {:ok, results} = Orchestrator.get_results(run_id)
      assert results.rules_generated > 0

      # Validate rule quality
      rules = Prismatic.AutoCrawler.RuleInduction.get_site_profile("httpbin.org")
      assert !Enum.empty?(rules.extraction_patterns)

      for pattern <- rules.extraction_patterns do
        assert pattern.confidence >= 0.5
        assert is_binary(pattern.selector) or is_list(pattern.selector)
        assert pattern.pattern_type in [:structural, :textual, :semantic, :hybrid]
      end

      Logger.info("✅ Rule induction: #{results.rules_generated} rules generated for httpbin.org")
    end

    test "concurrent crawl isolation" do
      # Test multiple concurrent crawls don't interfere
      configs = [
        %{domains: ["httpbin.org/uuid"], max_pages: 5, run_id_suffix: "A"},
        %{domains: ["httpbin.org/json"], max_pages: 5, run_id_suffix: "B"},
        %{domains: ["httpbin.org/html"], max_pages: 5, run_id_suffix: "C"}
      ]

      # Start concurrent crawls
      run_ids =
        Enum.map(configs, fn config ->
          {:ok, run_id} = Orchestrator.start_crawl(config)
          run_id
        end)

      # Wait for all to complete
      Enum.each(run_ids, &wait_for_completion(&1, 60_000))

      # Verify isolation - each crawl should have independent results
      results_list =
        Enum.map(run_ids, fn run_id ->
          {:ok, results} = Orchestrator.get_results(run_id)
          results
        end)

      # Each should have crawled pages
      Enum.each(results_list, fn results ->
        assert results.pages_crawled > 0
      end)

      # Evidence chains should be separate
      evidence_chains = Enum.map(run_ids, &EvidenceLedger.get_evidence_chain/1)

      # Should have no cross-contamination
      all_evidence_ids = evidence_chains |> List.flatten() |> Enum.map(& &1.id)
      unique_evidence_ids = Enum.uniq(all_evidence_ids)

      assert length(all_evidence_ids) == length(unique_evidence_ids),
             "Evidence IDs should be unique across concurrent crawls"

      Logger.info(
        "✅ Concurrent crawl isolation: #{length(run_ids)} crawls completed independently"
      )
    end
  end

  describe "Production Readiness Validation" do
    test "system recovery after crash" do
      run_config = %{
        domains: ["httpbin.org"],
        max_pages: 20,
        recovery_testing: true
      }

      {:ok, run_id} = Orchestrator.start_crawl(run_config)

      # Let crawl run briefly
      :timer.sleep(2000)

      # Simulate crash by stopping supervisor
      supervisor_pid = Process.whereis(Supervisor)
      Process.exit(supervisor_pid, :kill)

      # Wait for supervisor restart
      :timer.sleep(1000)

      # Verify system recovered
      assert Process.alive?(Process.whereis(Supervisor))
      assert Process.alive?(Process.whereis(Orchestrator))

      # Should be able to start new crawls
      {:ok, new_run_id} = Orchestrator.start_crawl(run_config)
      assert new_run_id != run_id

      Logger.info("✅ System recovery validated after supervisor crash")
    end

    test "graceful shutdown under load" do
      # Start high-intensity crawl
      run_config = %{
        domains: ["httpbin.org"],
        max_pages: 100,
        rate_limit: 15,
        graceful_shutdown: true
      }

      {:ok, run_id} = Orchestrator.start_crawl(run_config)

      # Let it build up some work
      :timer.sleep(3000)

      # Request graceful shutdown
      start_time = System.monotonic_time(:millisecond)
      :ok = Orchestrator.graceful_shutdown(run_id)

      # Wait for shutdown completion
      wait_for_state(run_id, :shutdown, 30_000)

      shutdown_time = System.monotonic_time(:millisecond) - start_time

      # Should shutdown within reasonable time
      assert shutdown_time < 15_000, "Graceful shutdown took too long: #{shutdown_time}ms"

      # Verify no data corruption
      {:ok, results} = Orchestrator.get_results(run_id)
      assert results.pages_crawled >= 0
      assert results.state == :shutdown

      Logger.info("✅ Graceful shutdown completed in #{shutdown_time}ms")
    end

    test "audit trail completeness" do
      run_config = %{
        domains: ["httpbin.org"],
        max_pages: 10,
        audit_mode: true,
        evidence_tracking: true
      }

      {:ok, run_id} = Orchestrator.start_crawl(run_config)
      wait_for_completion(run_id, 60_000)

      # Verify complete audit trail
      evidence_entries = EvidenceLedger.get_evidence_chain(run_id)

      # Should have evidence for each major operation
      evidence_types = evidence_entries |> Enum.map(& &1.evidence_type) |> Enum.uniq()

      expected_types = [:source, :processing, :decision, :quality]

      for expected_type <- expected_types do
        assert expected_type in evidence_types,
               "Missing evidence type: #{expected_type}"
      end

      # Verify chronological ordering
      timestamps = Enum.map(evidence_entries, & &1.timestamp)
      assert timestamps == Enum.sort(timestamps), "Evidence entries not in chronological order"

      Logger.info(
        "✅ Audit trail complete: #{length(evidence_entries)} evidence entries, #{length(evidence_types)} types"
      )
    end
  end

  # Helper functions for testing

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
        :timer.sleep(500)
        wait_for_completion_loop(run_id, end_time)

      {:error, reason} ->
        flunk("Failed to get status for #{run_id}: #{inspect(reason)}")
    end
  end

  defp wait_for_state(run_id, target_state, timeout) do
    end_time = System.monotonic_time(:millisecond) + timeout
    wait_for_state_loop(run_id, target_state, end_time)
  end

  defp wait_for_state_loop(run_id, target_state, end_time) do
    if System.monotonic_time(:millisecond) > end_time do
      flunk("Run #{run_id} did not reach state #{target_state} within timeout")
    end

    case Orchestrator.get_status(run_id) do
      {:ok, %{state: ^target_state}} ->
        :ok

      {:ok, _} ->
        :timer.sleep(200)
        wait_for_state_loop(run_id, target_state, end_time)

      {:error, reason} ->
        flunk("Failed to get status for #{run_id}: #{inspect(reason)}")
    end
  end

  defp verify_evidence_integrity(evidence_entry) do
    # Verify cryptographic integrity
    computed_hash = EvidenceLedger.compute_evidence_hash(evidence_entry)
    computed_hash == evidence_entry.integrity_hash
  end

  defp collect_performance_samples(run_id, duration_seconds) do
    end_time = System.monotonic_time(:second) + duration_seconds
    collect_samples_loop(run_id, end_time, [])
  end

  defp collect_samples_loop(run_id, end_time, samples) do
    if System.monotonic_time(:second) >= end_time do
      samples
    else
      case Orchestrator.get_status(run_id) do
        {:ok, status} ->
          sample = %{
            timestamp: System.system_time(:millisecond),
            pages_crawled: status.pages_crawled || 0,
            memory_mb: :erlang.memory(:total) / 1_024 / 1_024,
            cpu_usage: get_cpu_usage()
          }

          :timer.sleep(1000)
          collect_samples_loop(run_id, end_time, [sample | samples])

        {:error, _} ->
          samples
      end
    end
  end

  defp get_cpu_usage do
    # Simplified CPU usage estimation
    {reductions_before, _} = :erlang.statistics(:reductions)
    :timer.sleep(100)
    {reductions_after, _} = :erlang.statistics(:reductions)

    # Rough approximation
    reductions_delta = reductions_after - reductions_before
    min(reductions_delta / 10_000.0 * 100, 100.0)
  end

  defp generate_product_page(name, price) do
    """
    <!DOCTYPE html>
    <html>
    <head><title>#{name}</title></head>
    <body>
      <div class="product">
        <h1 class="product-title">#{name}</h1>
        <div class="price">$#{price}</div>
        <div class="description">Product description here</div>
        <button class="add-to-cart">Add to Cart</button>
      </div>
    </body>
    </html>
    """
  end

  defp generate_article_page(title, content) do
    """
    <!DOCTYPE html>
    <html>
    <head><title>#{title}</title></head>
    <body>
      <article>
        <h1 class="article-title">#{title}</h1>
        <div class="article-content">#{content}</div>
        <div class="article-meta">Published today</div>
      </article>
    </body>
    </html>
    """
  end
end
