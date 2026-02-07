defmodule AppAiDrift.Epistemic.StorageBenchmark do
  @moduledoc """
  Performance benchmarking module for epistemic engine storage.

  Provides utilities to measure and validate storage performance characteristics
  including write throughput, query latency, and storage efficiency.

  ⚠️ DETERMINISM NOTICE: This module INTENTIONALLY uses DateTime.utc_now() and
  wall-clock time for performance testing purposes. It is NOT part of the canonical
  epistemic engine decision logic and does NOT affect deterministic replay.

  This module is for BENCHMARKING ONLY - never used in production epistemic state
  transitions.
  """

  alias AppAiDrift.Repo
  alias AppAiDrift.Epistemic.{State, BifurcationWindow, Evidence, PersistenceWindow}
  import Ecto.Query

  @doc """
  Runs a comprehensive storage benchmark suite.
  """
  def run_benchmark(opts \\ []) do
    tenant_id = Keyword.get(opts, :tenant_id, "benchmark-tenant")
    system_id = Keyword.get(opts, :system_id, "benchmark-system")
    iterations = Keyword.get(opts, :iterations, 1000)

    IO.puts("\n=== Epistemic Engine Storage Benchmark ===\n")

    results = %{
      state_writes: benchmark_state_writes(tenant_id, system_id, iterations),
      evidence_batch: benchmark_evidence_batch(tenant_id, system_id, iterations * 10),
      bifurcation_ops: benchmark_bifurcation_operations(tenant_id, system_id, iterations / 10),
      query_performance: benchmark_queries(tenant_id, system_id),
      storage_size: estimate_storage_size(iterations)
    }

    print_results(results)
    cleanup_benchmark_data(tenant_id)

    results
  end

  @doc """
  Benchmarks epistemic state write performance.
  """
  def benchmark_state_writes(tenant_id, system_id, count) do
    IO.puts("Benchmarking state writes (#{count} iterations)...")

    start_time = System.monotonic_time(:millisecond)

    states =
      Enum.map(1..count, fn i ->
        %{
          tenant_id: tenant_id,
          system_id: system_id,
          state_id: "state-#{i}",
          previous_state_id: if(i > 1, do: "state-#{i - 1}", else: nil),
          state_type: Enum.random(~w(nominal degraded bifurcating recovering stable)),
          confidence: :rand.uniform(),
          uncertainty: :rand.uniform(),
          entropy: :rand.uniform() * 10,
          coherence: :rand.uniform(),
          state_vector: generate_state_vector(128),
          state_dimensions: 128,
          evidence_count: :rand.uniform(100),
          contradiction_count: :rand.uniform(10),
          signal_strength: :rand.uniform(),
          observed_at: DateTime.utc_now(),
          transition_duration_ms: :rand.uniform(1000),
          metadata: %{iteration: i},
          feature_snapshot: %{
            "feature_1" => :rand.uniform(),
            "feature_2" => :rand.uniform()
          }
        }
      end)

    # Insert in batches for realistic performance
    batch_size = 100

    states
    |> Enum.chunk_every(batch_size)
    |> Enum.each(fn batch ->
      Repo.insert_all(State, batch)
    end)

    end_time = System.monotonic_time(:millisecond)
    duration_ms = end_time - start_time

    %{
      total_writes: count,
      duration_ms: duration_ms,
      writes_per_second: count * 1000 / duration_ms,
      avg_latency_ms: duration_ms / count
    }
  end

  @doc """
  Benchmarks evidence batch insertion.
  """
  def benchmark_evidence_batch(tenant_id, system_id, count) do
    IO.puts("Benchmarking evidence batch insertion (#{count} items)...")

    start_time = System.monotonic_time(:millisecond)

    evidence_items =
      Enum.map(1..count, fn i ->
        %{
          state_id: "state-#{rem(i, 100) + 1}",
          system_id: system_id,
          tenant_id: tenant_id,
          evidence_type: Enum.random(~w(metric threshold pattern anomaly rule)),
          evidence_source: "benchmark-source-#{rem(i, 10)}",
          evidence_key: "key-#{i}",
          evidence_value: %{
            "metric" => :rand.uniform() * 100,
            "threshold_crossed" => :rand.uniform() > 0.5
          },
          rule_triggered: if(:rand.uniform() > 0.5, do: "rule-#{rem(i, 5)}", else: nil),
          threshold_value: if(:rand.uniform() > 0.5, do: :rand.uniform() * 100, else: nil),
          actual_value: if(:rand.uniform() > 0.5, do: :rand.uniform() * 100, else: nil),
          weight: 0.5 + :rand.uniform() * 0.5,
          confidence: :rand.uniform(),
          contradicts: [],
          observed_at: DateTime.utc_now(),
          valid_until:
            if(:rand.uniform() > 0.5, do: DateTime.add(DateTime.utc_now(), 3600), else: nil)
        }
      end)

    # Batch insert
    batch_size = 500

    evidence_items
    |> Enum.chunk_every(batch_size)
    |> Enum.each(fn batch ->
      Repo.insert_all(Evidence, batch)
    end)

    end_time = System.monotonic_time(:millisecond)
    duration_ms = end_time - start_time

    %{
      total_items: count,
      duration_ms: duration_ms,
      items_per_second: count * 1000 / duration_ms,
      avg_batch_latency_ms: duration_ms * batch_size / count
    }
  end

  @doc """
  Benchmarks bifurcation window operations.
  """
  def benchmark_bifurcation_operations(tenant_id, system_id, count) do
    IO.puts("Benchmarking bifurcation operations (#{count} windows)...")

    # Create windows
    create_start = System.monotonic_time(:millisecond)

    window_ids =
      Enum.map(1..count, fn i ->
        window_id = "window-#{i}"

        attrs = %{
          system_id: system_id,
          tenant_id: tenant_id,
          window_id: window_id,
          start_state_id: "state-#{i}",
          started_at: DateTime.utc_now(),
          bifurcation_type: Enum.random(~w(divergent oscillating chaotic unstable)),
          branch_count: 2 + :rand.uniform(3),
          max_divergence: :rand.uniform(),
          status: "open"
        }

        {:ok, _} = Repo.insert(BifurcationWindow.changeset(%BifurcationWindow{}, attrs))
        window_id
      end)

    create_end = System.monotonic_time(:millisecond)
    create_duration = create_end - create_start

    # Update windows (simulate closing)
    update_start = System.monotonic_time(:millisecond)

    window_ids
    # Close half the windows
    |> Enum.take(div(count, 2))
    |> Enum.each(fn window_id ->
      window = Repo.get_by!(BifurcationWindow, window_id: window_id, tenant_id: tenant_id)

      attrs = %{
        end_state_id: "state-final",
        ended_at: DateTime.utc_now(),
        status: "closed",
        resolution_type: "convergence",
        resolution_confidence: :rand.uniform()
      }

      window
      |> BifurcationWindow.changeset(attrs)
      |> Repo.update!()
    end)

    update_end = System.monotonic_time(:millisecond)
    update_duration = update_end - update_start

    %{
      total_windows: count,
      create_duration_ms: create_duration,
      update_duration_ms: update_duration,
      creates_per_second: count * 1000 / create_duration,
      updates_per_second: count / 2 * 1000 / update_duration
    }
  end

  @doc """
  Benchmarks various query patterns.
  """
  def benchmark_queries(tenant_id, system_id) do
    IO.puts("Benchmarking query performance...")

    queries = [
      {"Latest states",
       fn ->
         State
         |> where([s], s.tenant_id == ^tenant_id and s.system_id == ^system_id)
         |> order_by([s], desc: s.observed_at)
         |> limit(100)
         |> Repo.all()
       end},
      {"Active bifurcations",
       fn ->
         BifurcationWindow
         |> where([b], b.tenant_id == ^tenant_id and b.status == "open")
         |> preload(:start_state)
         |> Repo.all()
       end},
      {"Evidence for state",
       fn ->
         Evidence
         |> where([e], e.state_id == "state-1" and e.tenant_id == ^tenant_id)
         |> Repo.all()
       end},
      {"State transitions",
       fn ->
         State
         |> where([s], s.tenant_id == ^tenant_id and not is_nil(s.previous_state_id))
         |> select([s], {s.state_id, s.previous_state_id, s.transition_duration_ms})
         |> limit(1000)
         |> Repo.all()
       end},
      {"Critical states",
       fn ->
         State
         |> where([s], s.tenant_id == ^tenant_id and s.confidence < 0.3)
         |> or_where([s], s.uncertainty > 0.8)
         |> or_where([s], s.state_type == "critical")
         |> Repo.all()
       end}
    ]

    Enum.map(queries, fn {name, query_fn} ->
      start_time = System.monotonic_time(:microsecond)
      result = query_fn.()
      end_time = System.monotonic_time(:microsecond)

      {name,
       %{
         duration_us: end_time - start_time,
         duration_ms: (end_time - start_time) / 1000,
         result_count: length(result)
       }}
    end)
    |> Map.new()
  end

  @doc """
  Estimates storage size for given data volume.
  """
  def estimate_storage_size(state_count) do
    # Rough estimates based on schema
    # bytes per state (including state vector)
    state_size = 2048
    # bytes per evidence
    evidence_size = 512
    # bytes per bifurcation window
    window_size = 1024
    # bytes per persistence window (with buffer)
    persistence_size = 5120

    evidence_per_state = 10
    windows_per_100_states = 1
    # Fixed number
    persistence_windows = 100

    %{
      states: %{
        count: state_count,
        size_bytes: state_count * state_size,
        size_mb: state_count * state_size / 1_048_576
      },
      evidence: %{
        count: state_count * evidence_per_state,
        size_bytes: state_count * evidence_per_state * evidence_size,
        size_mb: state_count * evidence_per_state * evidence_size / 1_048_576
      },
      windows: %{
        count: div(state_count, 100) * windows_per_100_states,
        size_bytes: div(state_count, 100) * windows_per_100_states * window_size,
        size_mb: div(state_count, 100) * windows_per_100_states * window_size / 1_048_576
      },
      persistence: %{
        count: persistence_windows,
        size_bytes: persistence_windows * persistence_size,
        size_mb: persistence_windows * persistence_size / 1_048_576
      },
      total_mb:
        (state_count * state_size +
           state_count * evidence_per_state * evidence_size +
           div(state_count, 100) * windows_per_100_states * window_size +
           persistence_windows * persistence_size) / 1_048_576
    }
  end

  defp generate_state_vector(dimensions) do
    Enum.map(1..dimensions, fn _ -> :rand.uniform() end)
  end

  defp print_results(results) do
    IO.puts("\n=== Benchmark Results ===\n")

    IO.puts("State Writes:")
    IO.puts("  Writes/second: #{Float.round(results.state_writes.writes_per_second, 2)}")
    IO.puts("  Avg latency: #{Float.round(results.state_writes.avg_latency_ms, 3)}ms")

    IO.puts("\nEvidence Batch:")
    IO.puts("  Items/second: #{Float.round(results.evidence_batch.items_per_second, 2)}")
    IO.puts("  Batch latency: #{Float.round(results.evidence_batch.avg_batch_latency_ms, 2)}ms")

    IO.puts("\nBifurcation Operations:")
    IO.puts("  Creates/second: #{Float.round(results.bifurcation_ops.creates_per_second, 2)}")
    IO.puts("  Updates/second: #{Float.round(results.bifurcation_ops.updates_per_second, 2)}")

    IO.puts("\nQuery Performance:")

    Enum.each(results.query_performance, fn {name, metrics} ->
      IO.puts(
        "  #{name}: #{Float.round(metrics.duration_ms, 2)}ms (#{metrics.result_count} results)"
      )
    end)

    IO.puts("\nStorage Estimates:")

    IO.puts(
      "  States: #{results.storage_size.states.count} records, #{Float.round(results.storage_size.states.size_mb, 2)}MB"
    )

    IO.puts(
      "  Evidence: #{results.storage_size.evidence.count} records, #{Float.round(results.storage_size.evidence.size_mb, 2)}MB"
    )

    IO.puts(
      "  Windows: #{results.storage_size.windows.count} records, #{Float.round(results.storage_size.windows.size_mb, 2)}MB"
    )

    IO.puts("  Total: #{Float.round(results.storage_size.total_mb, 2)}MB")

    IO.puts("\n=== End Benchmark ===\n")
  end

  defp cleanup_benchmark_data(tenant_id) do
    IO.puts("Cleaning up benchmark data...")

    # Delete in order due to foreign key constraints
    Repo.delete_all(from(e in Evidence, where: e.tenant_id == ^tenant_id))
    Repo.delete_all(from(b in BifurcationWindow, where: b.tenant_id == ^tenant_id))
    Repo.delete_all(from(s in State, where: s.tenant_id == ^tenant_id))
    Repo.delete_all(from(p in PersistenceWindow, where: p.tenant_id == ^tenant_id))

    IO.puts("Cleanup complete.")
  end
end
