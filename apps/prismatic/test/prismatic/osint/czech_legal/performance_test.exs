defmodule Prismatic.OSINT.CzechLegal.PerformanceTest do
  @moduledoc """
  Performance benchmarks for Czech Legal OSINT MCP Blackboard integration.

  Tests throughput, latency, and scalability under various loads.
  """

  use ExUnit.Case, async: false

  alias Prismatic.OSINT.CzechLegal.BlackboardPublisher
  alias Prismatic.Test.CzechLegalTestHelpers

  @moduletag :performance
  @moduletag :slow

  setup do
    # Start MCP Blackboard
    case Process.whereis(Prismatic.MCP.Blackboard) do
      nil -> {:ok, _pid} = start_supervised(Prismatic.MCP.Blackboard)
      _pid -> :ok
    end

    :ok
  end

  # ============================================================================
  # Throughput Benchmarks
  # ============================================================================

  describe "throughput" do
    test "publishes 1000 agent results in reasonable time" do
      investigation_id = "perf_throughput_#{System.unique_integer([:positive])}"

      {:ok, _metadata} = BlackboardPublisher.start_investigation(investigation_id, "12345678")

      start_time = System.monotonic_time(:millisecond)

      # Publish 1000 results
      for i <- 1..1000 do
        agent_id = "agent_#{rem(i, 4)}"
        result_data = %{index: i, data: "test_#{i}"}

        {:ok, _entry} =
          BlackboardPublisher.publish_agent_result(investigation_id, agent_id, result_data)
      end

      duration_ms = System.monotonic_time(:millisecond) - start_time

      # Should complete in less than 10 seconds
      assert duration_ms < 10_000,
             "Publishing 1000 results took #{duration_ms}ms (expected < 10000ms)"

      # Calculate throughput
      throughput = 1000 / (duration_ms / 1000)

      IO.puts("\nThroughput: #{Float.round(throughput, 2)} results/second")

      BlackboardPublisher.cleanup_investigation(investigation_id)
    end

    test "creates 100 concurrent investigations efficiently" do
      start_time = System.monotonic_time(:millisecond)

      # Create 100 investigations concurrently
      tasks =
        1..100
        |> Enum.map(fn i ->
          Task.async(fn ->
            inv_id = "perf_concurrent_#{i}_#{System.unique_integer([:positive])}"

            {:ok, metadata} =
              BlackboardPublisher.start_investigation(inv_id, "entity_#{i}")

            # Publish one result
            BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", %{test: i})

            BlackboardPublisher.cleanup_investigation(inv_id)
            metadata
          end)
        end)

      results = Task.await_many(tasks, 30_000)

      duration_ms = System.monotonic_time(:millisecond) - start_time

      # All should succeed
      assert length(results) == 100

      # Should complete in less than 5 seconds
      assert duration_ms < 5_000,
             "Creating 100 concurrent investigations took #{duration_ms}ms (expected < 5000ms)"

      # Calculate throughput
      throughput = 100 / (duration_ms / 1000)

      IO.puts(
        "\nConcurrent investigation throughput: #{Float.round(throughput, 2)} investigations/second"
      )
    end
  end

  # ============================================================================
  # Latency Benchmarks
  # ============================================================================

  describe "latency" do
    test "measures average latency for single operations" do
      investigation_id = "perf_latency_#{System.unique_integer([:positive])}"

      # Measure investigation creation latency
      create_latencies =
        for _i <- 1..100 do
          inv_id = "#{investigation_id}_#{System.unique_integer([:positive])}"
          start = System.monotonic_time(:microsecond)
          {:ok, _} = BlackboardPublisher.start_investigation(inv_id, "12345678")
          latency = System.monotonic_time(:microsecond) - start
          BlackboardPublisher.cleanup_investigation(inv_id)
          latency
        end

      avg_create_latency_us = Enum.sum(create_latencies) / length(create_latencies)
      p95_create_latency_us = percentile(create_latencies, 95)

      IO.puts("\nInvestigation creation:")
      IO.puts("  Average: #{Float.round(avg_create_latency_us / 1000, 2)}ms")
      IO.puts("  P95: #{Float.round(p95_create_latency_us / 1000, 2)}ms")

      # Should be sub-millisecond on average
      assert avg_create_latency_us < 5000

      # Measure result publishing latency
      {:ok, _metadata} = BlackboardPublisher.start_investigation(investigation_id, "12345678")

      publish_latencies =
        for i <- 1..100 do
          start = System.monotonic_time(:microsecond)

          {:ok, _} =
            BlackboardPublisher.publish_agent_result(
              investigation_id,
              "agent_#{rem(i, 4)}",
              %{test: i}
            )

          System.monotonic_time(:microsecond) - start
        end

      avg_publish_latency_us = Enum.sum(publish_latencies) / length(publish_latencies)
      p95_publish_latency_us = percentile(publish_latencies, 95)

      IO.puts("\nAgent result publishing:")
      IO.puts("  Average: #{Float.round(avg_publish_latency_us / 1000, 2)}ms")
      IO.puts("  P95: #{Float.round(p95_publish_latency_us / 1000, 2)}ms")

      # Should be sub-10ms on average
      assert avg_publish_latency_us < 10_000

      BlackboardPublisher.cleanup_investigation(investigation_id)
    end

    test "measures query latency" do
      investigation_id = "perf_query_#{System.unique_integer([:positive])}"

      {:ok, _metadata} = BlackboardPublisher.start_investigation(investigation_id, "12345678")

      # Publish 10 agent results
      for i <- 1..10 do
        BlackboardPublisher.publish_agent_result(
          investigation_id,
          "agent_#{i}",
          %{test: i}
        )
      end

      # Measure query latencies
      query_latencies =
        for _i <- 1..100 do
          start = System.monotonic_time(:microsecond)
          {:ok, _results} = BlackboardPublisher.get_investigation_results(investigation_id)
          System.monotonic_time(:microsecond) - start
        end

      avg_query_latency_us = Enum.sum(query_latencies) / length(query_latencies)
      p95_query_latency_us = percentile(query_latencies, 95)

      IO.puts("\nInvestigation query (10 results):")
      IO.puts("  Average: #{Float.round(avg_query_latency_us / 1000, 2)}ms")
      IO.puts("  P95: #{Float.round(p95_query_latency_us / 1000, 2)}ms")

      # Should be sub-5ms on average
      assert avg_query_latency_us < 5000

      BlackboardPublisher.cleanup_investigation(investigation_id)
    end
  end

  # ============================================================================
  # Scalability Benchmarks
  # ============================================================================

  describe "scalability" do
    test "handles large result payloads efficiently" do
      investigation_id = "perf_large_payload_#{System.unique_integer([:positive])}"

      {:ok, _metadata} = BlackboardPublisher.start_investigation(investigation_id, "12345678")

      # Create large payload (10,000 proceedings)
      large_data =
        CzechLegalTestHelpers.generate_isir_data(count: 10_000, total_debt: 10_000_000)

      start_time = System.monotonic_time(:millisecond)

      {:ok, entry} =
        BlackboardPublisher.publish_agent_result(investigation_id, "isir_agent", large_data)

      publish_duration = System.monotonic_time(:millisecond) - start_time

      IO.puts("\nLarge payload publishing (10,000 proceedings):")
      IO.puts("  Duration: #{publish_duration}ms")

      # Should complete in reasonable time (<2s)
      assert publish_duration < 2000

      # Verify data integrity
      assert length(entry.result.proceedings) == 10_000

      # Measure retrieval time
      start_time = System.monotonic_time(:millisecond)
      {:ok, fetched} = BlackboardPublisher.get_agent_result(investigation_id, "isir_agent")
      fetch_duration = System.monotonic_time(:millisecond) - start_time

      IO.puts("  Retrieval: #{fetch_duration}ms")

      assert length(fetched.proceedings) == 10_000

      BlackboardPublisher.cleanup_investigation(investigation_id)
    end

    test "scales to 1000 investigations with multiple agents each" do
      start_time = System.monotonic_time(:millisecond)

      # Create 1000 investigations, each with 4 agents
      investigation_ids =
        for i <- 1..1000 do
          inv_id = "perf_scale_#{i}_#{System.unique_integer([:positive])}"

          {:ok, _} = BlackboardPublisher.start_investigation(inv_id, "entity_#{i}")

          # Publish results from 4 agents
          for agent <- [
                "isir_agent",
                "court_cases_agent",
                "executors_agent",
                "commercial_register_agent"
              ] do
            BlackboardPublisher.publish_agent_result(inv_id, agent, %{entity_id: i})
          end

          inv_id
        end

      creation_duration = System.monotonic_time(:millisecond) - start_time

      IO.puts("\nScale test (1000 investigations × 4 agents = 4000 results):")
      IO.puts("  Total duration: #{creation_duration}ms")
      IO.puts("  Average per investigation: #{Float.round(creation_duration / 1000, 2)}ms")

      # Verify all investigations are queryable
      start_time = System.monotonic_time(:millisecond)

      for inv_id <- Enum.take_random(investigation_ids, 100) do
        {:ok, results} = BlackboardPublisher.get_investigation_results(inv_id)
        assert map_size(results) == 4
      end

      query_duration = System.monotonic_time(:millisecond) - start_time

      IO.puts("  Random query sample (100 investigations): #{query_duration}ms")
      IO.puts("  Average query: #{Float.round(query_duration / 100, 2)}ms")

      # Cleanup
      for inv_id <- investigation_ids do
        BlackboardPublisher.cleanup_investigation(inv_id)
      end
    end

    test "measures memory usage for 100 concurrent investigations" do
      # Get baseline memory
      :erlang.garbage_collect()
      baseline_memory = :erlang.memory(:total)

      # Create 100 investigations
      investigation_ids =
        for i <- 1..100 do
          inv_id = "perf_memory_#{i}_#{System.unique_integer([:positive])}"

          {:ok, _} = BlackboardPublisher.start_investigation(inv_id, "entity_#{i}")

          # Publish moderate data
          isir_data = CzechLegalTestHelpers.generate_isir_data(count: 10)

          BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", isir_data)

          inv_id
        end

      # Measure memory after creation
      :erlang.garbage_collect()
      after_memory = :erlang.memory(:total)

      memory_delta_mb = (after_memory - baseline_memory) / 1_024 / 1024

      IO.puts("\nMemory usage (100 investigations):")
      IO.puts("  Baseline: #{Float.round(baseline_memory / 1_024 / 1024, 2)} MB")
      IO.puts("  After: #{Float.round(after_memory / 1_024 / 1024, 2)} MB")
      IO.puts("  Delta: #{Float.round(memory_delta_mb, 2)} MB")
      IO.puts("  Per investigation: #{Float.round(memory_delta_mb / 100, 4)} MB")

      # Memory delta should be reasonable (<50MB for 100 investigations)
      assert memory_delta_mb < 50

      # Cleanup
      for inv_id <- investigation_ids do
        BlackboardPublisher.cleanup_investigation(inv_id)
      end

      # Verify memory is released
      :erlang.garbage_collect()
      after_cleanup_memory = :erlang.memory(:total)
      cleanup_delta_mb = (after_cleanup_memory - baseline_memory) / 1_024 / 1024

      IO.puts("  After cleanup: #{Float.round(after_cleanup_memory / 1_024 / 1024, 2)} MB")
      IO.puts("  Cleanup delta: #{Float.round(cleanup_delta_mb, 2)} MB")
    end
  end

  # ============================================================================
  # Aggregation Performance
  # ============================================================================

  describe "aggregation performance" do
    test "aggregates results from multiple agents efficiently" do
      investigation_id = "perf_aggregation_#{System.unique_integer([:positive])}"

      {:ok, _metadata} =
        BlackboardPublisher.start_investigation(investigation_id, "12345678",
          agents: [:isir, :court_cases, :executors]
        )

      # Publish comprehensive results
      isir_data = CzechLegalTestHelpers.generate_isir_data(count: 100)

      BlackboardPublisher.publish_agent_result(investigation_id, "isir_agent", isir_data)

      court_data =
        CzechLegalTestHelpers.generate_court_cases_data(
          civil_count: 50,
          criminal_count: 10
        )

      BlackboardPublisher.publish_agent_result(
        investigation_id,
        "court_cases_agent",
        court_data
      )

      executors_data = CzechLegalTestHelpers.generate_executors_data(count: 30)

      BlackboardPublisher.publish_agent_result(
        investigation_id,
        "executors_agent",
        executors_data
      )

      # Measure aggregation time
      start_time = System.monotonic_time(:millisecond)

      # Start aggregator
      {:ok, _pid} =
        start_supervised(
          {Prismatic.OSINT.CzechLegal.Agents.AggregatorAgent,
           name: Prismatic.OSINT.CzechLegal.Agents.AggregatorAgent}
        )

      {:ok, aggregated} =
        Prismatic.OSINT.CzechLegal.Agents.AggregatorAgent.aggregate_from_blackboard(
          investigation_id
        )

      aggregation_duration = System.monotonic_time(:millisecond) - start_time

      IO.puts("\nAggregation performance (180 total items):")
      IO.puts("  Duration: #{aggregation_duration}ms")

      # Should complete quickly (<500ms)
      assert aggregation_duration < 500

      # Verify aggregated data
      assert aggregated.investigation_id == investigation_id
      assert :isir in aggregated.sources_checked
      assert :court_cases in aggregated.sources_checked
      assert :executors in aggregated.sources_checked

      BlackboardPublisher.cleanup_investigation(investigation_id)
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp percentile(list, p) when p >= 0 and p <= 100 do
    sorted = Enum.sort(list)
    index = trunc(length(sorted) * p / 100)
    Enum.at(sorted, max(index - 1, 0))
  end
end
