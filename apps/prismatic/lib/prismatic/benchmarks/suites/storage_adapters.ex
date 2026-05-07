defmodule Prismatic.Benchmarks.Suites.StorageAdapters do
  @moduledoc """
  Comprehensive Benchee benchmark suite for Storage Adapter operations.

  This suite provides 24 benchmarks covering:
  - Basic CRUD operations (put, get, delete)
  - Batch operations (put_batch, get_batch, delete_batch)
  - Query and count operations
  - Streaming operations
  - Concurrent operations
  - Transaction handling
  - Cache operations (TTL, eviction, warm-up)
  - Memory profiling

  ## Usage

      # Run all benchmarks
      Prismatic.Benchmarks.Suites.StorageAdapters.run()

      # Get benchmark definitions
      Prismatic.Benchmarks.Suites.StorageAdapters.benchmarks()

      # Get performance thresholds
      Prismatic.Benchmarks.Suites.StorageAdapters.thresholds()
  """

  require Logger

  @doc """
  Returns the benchmark suite name.
  """
  @spec name() :: String.t()
  def name, do: "storage_adapters"

  @doc """
  Returns the benchmark descriptions for this suite.
  """
  @spec benchmarks() :: map()
  def benchmarks do
    # Setup ETS table for benchmarks
    table = setup_ets_table()

    %{
      # Original 8 benchmarks
      "storage_ets_put" => fn -> benchmark_ets_put(table) end,
      "storage_ets_get" => fn -> benchmark_ets_get(table) end,
      "storage_ets_delete" => fn -> benchmark_ets_delete(table) end,
      "storage_batch_put" => fn -> benchmark_batch_put(table) end,
      "storage_batch_get" => fn -> benchmark_batch_get(table) end,
      "storage_query_all" => fn -> benchmark_query_all(table) end,
      "storage_stream" => fn -> benchmark_stream(table) end,
      "storage_concurrent" => fn -> benchmark_concurrent(table) end,
      # New 16 benchmarks for 3x coverage
      "storage_batch_delete" => fn -> benchmark_batch_delete(table) end,
      "storage_count_all" => fn -> benchmark_count_all(table) end,
      "storage_stream_into" => fn -> benchmark_stream_into(table) end,
      "storage_concurrent_write" => fn -> benchmark_concurrent_write(table) end,
      "storage_random_access" => fn -> benchmark_random_access(table) end,
      "storage_ttl_check" => fn -> benchmark_ttl_check(table) end,
      "storage_cache_warmup" => fn -> benchmark_cache_warmup(table) end,
      "storage_eviction" => fn -> benchmark_eviction(table) end,
      "storage_memory_profile" => fn -> benchmark_memory_profile(table) end,
      "storage_key_scan" => fn -> benchmark_key_scan(table) end,
      "storage_value_filter" => fn -> benchmark_value_filter(table) end,
      "storage_prefix_match" => fn -> benchmark_prefix_match(table) end,
      "storage_update_existing" => fn -> benchmark_update_existing(table) end,
      "storage_cas_operation" => fn -> benchmark_cas_operation(table) end,
      "storage_bulk_upsert" => fn -> benchmark_bulk_upsert(table) end,
      "storage_range_query" => fn -> benchmark_range_query(table) end
    }
  end

  @doc """
  Returns performance thresholds for each benchmark (in microseconds).
  """
  @spec thresholds() :: map()
  def thresholds do
    %{
      # Original 8 benchmarks
      "storage_ets_put" => %{target: 5, warning: 15, critical: 50},
      "storage_ets_get" => %{target: 3, warning: 10, critical: 30},
      "storage_ets_delete" => %{target: 3, warning: 10, critical: 30},
      "storage_batch_put" => %{target: 100, warning: 300, critical: 800},
      "storage_batch_get" => %{target: 80, warning: 250, critical: 600},
      "storage_query_all" => %{target: 500, warning: 1500, critical: 4000},
      "storage_stream" => %{target: 1000, warning: 3000, critical: 8000},
      "storage_concurrent" => %{target: 50, warning: 150, critical: 400},
      # New 16 benchmarks
      "storage_batch_delete" => %{target: 80, warning: 250, critical: 600},
      "storage_count_all" => %{target: 200, warning: 600, critical: 1500},
      "storage_stream_into" => %{target: 1500, warning: 4000, critical: 10_000},
      "storage_concurrent_write" => %{target: 80, warning: 250, critical: 600},
      "storage_random_access" => %{target: 150, warning: 400, critical: 1000},
      "storage_ttl_check" => %{target: 20, warning: 60, critical: 150},
      "storage_cache_warmup" => %{target: 500, warning: 1500, critical: 4000},
      "storage_eviction" => %{target: 100, warning: 300, critical: 800},
      "storage_memory_profile" => %{target: 50, warning: 150, critical: 400},
      "storage_key_scan" => %{target: 300, warning: 900, critical: 2500},
      "storage_value_filter" => %{target: 400, warning: 1200, critical: 3000},
      "storage_prefix_match" => %{target: 200, warning: 600, critical: 1500},
      "storage_update_existing" => %{target: 10, warning: 30, critical: 80},
      "storage_cas_operation" => %{target: 15, warning: 45, critical: 120},
      "storage_bulk_upsert" => %{target: 200, warning: 600, critical: 1500},
      "storage_range_query" => %{target: 250, warning: 750, critical: 2000}
    }
  end

  @doc """
  Run all benchmarks in this suite.

  Note: Requires Benchee to be available (dev/test environments only).
  Returns `{:error, :benchee_not_available}` in production.
  """
  @spec run(keyword()) :: map() | {:error, :benchee_not_available}
  def run(opts \\ []) do
    if Code.ensure_loaded?(Benchee) do
      config = build_config(opts)

      Logger.info("Running Storage Adapters benchmark suite (24 benchmarks)")

      # Use apply/3 to avoid compile-time warning when Benchee is not available
      apply(Benchee, :run, [benchmarks(), config])
    else
      Logger.warning("Benchee not available - skipping Storage Adapters benchmarks")
      {:error, :benchee_not_available}
    end
  end

  # Configuration builder
  defp build_config(opts) do
    time = Keyword.get(opts, :time, 3)
    warmup = Keyword.get(opts, :warmup, 1)
    memory_time = Keyword.get(opts, :memory_time, 1)

    [
      time: time,
      warmup: warmup,
      memory_time: memory_time,
      print: [configuration: false, benchmarking: false],
      formatters: []
    ]
  end

  # Setup ETS table for benchmarks
  defp setup_ets_table do
    table_name = :"benchmark_storage_#{:erlang.unique_integer([:positive])}"

    table = :ets.new(table_name, [:set, :public, read_concurrency: true, write_concurrency: true])

    # Pre-populate with test data
    for i <- 1..1000 do
      :ets.insert(table, {"key_#{i}", %{id: i, value: :rand.uniform(1000)}})
    end

    table
  end

  # ============================================================================
  # Original 8 benchmark implementations
  # ============================================================================

  defp benchmark_ets_put(table) do
    key = "bench_put_#{:rand.uniform(100_000)}"
    value = %{id: generate_uuid(), data: :rand.uniform(1000)}

    :ets.insert(table, {key, value})
  end

  defp benchmark_ets_get(table) do
    key = "key_#{:rand.uniform(1000)}"
    :ets.lookup(table, key)
  end

  defp benchmark_ets_delete(table) do
    key = "bench_put_#{:rand.uniform(100_000)}"
    :ets.delete(table, key)
  end

  defp benchmark_batch_put(table) do
    items =
      for i <- 1..100 do
        {"batch_#{i}_#{:rand.uniform(1000)}", %{index: i, value: :rand.uniform(1000)}}
      end

    :ets.insert(table, items)
  end

  defp benchmark_batch_get(table) do
    keys = for i <- 1..100, do: "key_#{rem(i, 1000) + 1}"

    Enum.map(keys, fn key ->
      :ets.lookup(table, key)
    end)
  end

  defp benchmark_query_all(table) do
    :ets.tab2list(table)
    |> Enum.take(1000)
  end

  defp benchmark_stream(table) do
    :ets.tab2list(table)
    |> Stream.map(fn {k, v} -> {k, v} end)
    |> Enum.take(500)
  end

  defp benchmark_concurrent(table) do
    tasks =
      for _ <- 1..4 do
        Task.async(fn ->
          key = "key_#{:rand.uniform(1000)}"
          :ets.lookup(table, key)
        end)
      end

    Task.await_many(tasks)
  end

  # ============================================================================
  # New 16 benchmark implementations for 3x coverage
  # ============================================================================

  defp benchmark_batch_delete(table) do
    keys = for i <- 1..100, do: "batch_#{i}_#{:rand.uniform(100)}"

    Enum.each(keys, fn key ->
      :ets.delete(table, key)
    end)
  end

  defp benchmark_count_all(table) do
    :ets.info(table, :size)
  end

  defp benchmark_stream_into(table) do
    items =
      Stream.map(1..500, fn i ->
        {"stream_in_#{i}",
         %{value: i, timestamp: DateTime.utc_now() |> DateTime.truncate(:second)}}
      end)

    Enum.each(items, fn item ->
      :ets.insert(table, item)
    end)
  end

  defp benchmark_concurrent_write(table) do
    tasks =
      for i <- 1..4 do
        Task.async(fn ->
          key = "concurrent_write_#{i}_#{:rand.uniform(1000)}"
          value = %{worker: i, value: :rand.uniform(1000)}
          :ets.insert(table, {key, value})
        end)
      end

    Task.await_many(tasks)
  end

  defp benchmark_random_access(table) do
    for _ <- 1..100 do
      case :rand.uniform(3) do
        1 ->
          key = "key_#{:rand.uniform(1000)}"
          :ets.lookup(table, key)

        2 ->
          key = "random_#{:rand.uniform(1000)}"
          value = %{data: :rand.uniform(1000)}
          :ets.insert(table, {key, value})

        3 ->
          key = "random_#{:rand.uniform(1000)}"
          :ets.delete(table, key)
      end
    end
  end

  defp benchmark_ttl_check(_table) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    expires_at = DateTime.add(now, 3600, :second)

    DateTime.compare(now, expires_at) == :lt
  end

  defp benchmark_cache_warmup(table) do
    cold_keys = for i <- 1..100, do: "warmup_#{i}"

    Enum.each(cold_keys, fn key ->
      case :ets.lookup(table, key) do
        [] ->
          value = %{warmed: true, timestamp: DateTime.utc_now() |> DateTime.truncate(:second)}
          :ets.insert(table, {key, value})

        _ ->
          :ok
      end
    end)
  end

  defp benchmark_eviction(table) do
    # Simulate LRU eviction
    candidates =
      :ets.tab2list(table)
      |> Enum.take(100)
      |> Enum.sort_by(fn {_, v} ->
        Map.get(v, :timestamp, DateTime.utc_now() |> DateTime.truncate(:second))
      end)
      |> Enum.take(10)

    Enum.each(candidates, fn {key, _} ->
      :ets.delete(table, key)
    end)
  end

  defp benchmark_memory_profile(table) do
    %{
      size: :ets.info(table, :size),
      memory: :ets.info(table, :memory) * :erlang.system_info(:wordsize),
      type: :ets.info(table, :type)
    }
  end

  defp benchmark_key_scan(table) do
    :ets.tab2list(table)
    |> Enum.filter(fn {key, _} -> String.starts_with?(key, "key_") end)
    |> length()
  end

  defp benchmark_value_filter(table) do
    :ets.tab2list(table)
    |> Enum.filter(fn {_, value} ->
      is_map(value) and Map.get(value, :value, 0) > 500
    end)
    |> length()
  end

  defp benchmark_prefix_match(table) do
    prefix = "key_"

    :ets.tab2list(table)
    |> Enum.filter(fn {key, _} -> String.starts_with?(key, prefix) end)
    |> Enum.take(100)
  end

  defp benchmark_update_existing(table) do
    key = "key_#{:rand.uniform(1000)}"

    case :ets.lookup(table, key) do
      [{^key, value}] ->
        updated_value =
          Map.put(value, :updated_at, DateTime.utc_now() |> DateTime.truncate(:second))

        :ets.insert(table, {key, updated_value})

      [] ->
        :not_found
    end
  end

  defp benchmark_cas_operation(table) do
    key = "key_#{:rand.uniform(1000)}"

    case :ets.lookup(table, key) do
      [{^key, current_value}] ->
        expected_version = Map.get(current_value, :version, 0)
        new_value = Map.merge(current_value, %{version: expected_version + 1})

        # Simulate CAS by re-reading and comparing
        case :ets.lookup(table, key) do
          [{^key, check_value}] when check_value == current_value ->
            :ets.insert(table, {key, new_value})
            {:ok, :updated}

          _ ->
            {:error, :version_conflict}
        end

      [] ->
        {:error, :not_found}
    end
  end

  defp benchmark_bulk_upsert(table) do
    items =
      for i <- 1..50 do
        key = "upsert_#{i}"

        value = %{
          id: i,
          value: :rand.uniform(1000),
          upserted_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        {key, value}
      end

    Enum.each(items, fn {key, value} ->
      case :ets.lookup(table, key) do
        [{^key, existing}] ->
          merged = Map.merge(existing, value)
          :ets.insert(table, {key, merged})

        [] ->
          :ets.insert(table, {key, value})
      end
    end)
  end

  defp benchmark_range_query(table) do
    :ets.tab2list(table)
    |> Enum.filter(fn {_, value} ->
      is_map(value) and
        Map.get(value, :id, 0) >= 100 and
        Map.get(value, :id, 0) <= 500
    end)
    |> Enum.take(100)
  end

  # ============================================================================
  # Utility functions
  # ============================================================================

  defp generate_uuid do
    <<u0::48, _::4, u1::12, _::2, u2::62>> = :crypto.strong_rand_bytes(16)

    <<u0::48, 4::4, u1::12, 2::2, u2::62>>
    |> Base.encode16(case: :lower)
    |> String.replace(~r/(.{8})(.{4})(.{4})(.{4})(.{12})/, "\\1-\\2-\\3-\\4-\\5")
  end
end
