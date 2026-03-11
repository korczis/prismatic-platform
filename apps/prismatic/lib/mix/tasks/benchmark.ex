defmodule Mix.Tasks.Benchmark do
  @moduledoc """
  Quick performance benchmarking for common operations.

  Runs micro-benchmarks on critical platform operations to identify
  performance bottlenecks and track performance over time.

  ## Usage

      mix benchmark              # Run all benchmarks
      mix benchmark --quick      # Quick benchmarks only (< 5s)
      mix benchmark --category storage  # Specific category
      mix benchmark --json       # JSON output
      mix benchmark --save       # Save results to file

  ## Categories

  - **storage**: ETS, database operations
  - **json**: Encoding/decoding
  - **crypto**: Hashing, encryption
  - **string**: String operations
  - **concurrency**: Task, GenServer patterns

  ## Output

  Results include operations per second, mean time, and percentiles.
  """

  use Mix.Task

  @shortdoc "Quick performance benchmarking"

  @switches [
    quick: :boolean,
    category: :string,
    json: :boolean,
    save: :boolean,
    iterations: :integer,
    verbose: :boolean
  ]

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches)

    # Ensure application is started for some benchmarks
    Mix.Task.run("app.start", ["--no-start"])

    unless Map.get(opts, :json) do
      IO.puts("")
      IO.puts("\e[1;35m⚡ PERFORMANCE BENCHMARKS\e[0m")
      IO.puts("\e[90m━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\e[0m")
      IO.puts("")
    end

    benchmarks = select_benchmarks(opts)
    iterations = Map.get(opts, :iterations, 10_000)

    results =
      benchmarks
      |> Enum.map(fn {name, category, fun} ->
        unless Map.get(opts, :json) do
          IO.write("  Running #{name}...")
        end

        result = run_benchmark(name, category, fun, iterations)

        unless Map.get(opts, :json) do
          IO.puts(" \e[32m#{format_ops(result.ops_per_second)}\e[0m")
        end

        result
      end)

    output = %{
      results: results,
      summary: summarize_results(results),
      iterations: iterations,
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    }

    if Map.get(opts, :json) do
      IO.puts(Jason.encode!(output, pretty: true))
    else
      output_summary(output)
    end

    if Map.get(opts, :save) do
      save_results(output)
    end
  end

  defp select_benchmarks(opts) do
    all_benchmarks = [
      # Storage benchmarks
      {"ets_write", :storage, fn -> ets_write_benchmark() end},
      {"ets_read", :storage, fn -> ets_read_benchmark() end},
      {"ets_delete", :storage, fn -> ets_delete_benchmark() end},
      {"map_put", :storage, fn -> map_put_benchmark() end},
      {"map_get", :storage, fn -> map_get_benchmark() end},

      # JSON benchmarks
      {"json_encode_small", :json, fn -> json_encode_small() end},
      {"json_encode_large", :json, fn -> json_encode_large() end},
      {"json_decode_small", :json, fn -> json_decode_small() end},
      {"json_decode_large", :json, fn -> json_decode_large() end},

      # Crypto benchmarks
      {"md5_hash", :crypto, fn -> md5_hash_benchmark() end},
      {"sha256_hash", :crypto, fn -> sha256_hash_benchmark() end},
      {"uuid_generate", :crypto, fn -> uuid_generate_benchmark() end},

      # String benchmarks
      {"string_concat", :string, fn -> string_concat_benchmark() end},
      {"string_split", :string, fn -> string_split_benchmark() end},
      {"regex_match", :string, fn -> regex_match_benchmark() end},

      # Concurrency benchmarks
      {"spawn_process", :concurrency, fn -> spawn_process_benchmark() end},
      {"task_async", :concurrency, fn -> task_async_benchmark() end},
      {"send_message", :concurrency, fn -> send_message_benchmark() end}
    ]

    filtered =
      case Map.get(opts, :category) do
        nil -> all_benchmarks
        cat -> Enum.filter(all_benchmarks, fn {_, c, _} -> to_string(c) == cat end)
      end

    if Map.get(opts, :quick) do
      # Quick benchmarks - only fast ones
      Enum.filter(filtered, fn {name, _, _} ->
        name in ~w(ets_read map_get json_encode_small md5_hash string_concat)
      end)
    else
      filtered
    end
  end

  defp run_benchmark(name, category, fun, iterations) do
    # Warm up
    Enum.each(1..100, fn _ -> fun.() end)

    # Measure
    times =
      Enum.map(1..iterations, fn _ ->
        start = System.monotonic_time(:nanosecond)
        fun.()
        System.monotonic_time(:nanosecond) - start
      end)

    sorted = Enum.sort(times)
    sum = Enum.sum(times)
    count = length(times)

    %{
      name: name,
      category: category,
      iterations: iterations,
      total_ns: sum,
      mean_ns: div(sum, count),
      min_ns: List.first(sorted),
      max_ns: List.last(sorted),
      p50_ns: percentile(sorted, 0.50),
      p95_ns: percentile(sorted, 0.95),
      p99_ns: percentile(sorted, 0.99),
      ops_per_second: div(count * 1_000_000_000, sum)
    }
  end

  defp percentile(sorted_list, p) do
    index = trunc(length(sorted_list) * p)
    Enum.at(sorted_list, index, 0)
  end

  # Storage benchmarks
  defp ets_write_benchmark do
    table = :ets.new(:bench, [:set, :public])
    key = :rand.uniform(1_000_000)
    :ets.insert(table, {key, %{data: "test"}})
    :ets.delete(table)
  end

  defp ets_read_benchmark do
    table = :persistent_term.get(:bench_ets_table, nil) || setup_ets_read_table()
    :ets.lookup(table, :rand.uniform(1000))
  end

  defp setup_ets_read_table do
    table = :ets.new(:bench_read, [:set, :public, :named_table])
    Enum.each(1..1000, fn i -> :ets.insert(table, {i, %{data: "test #{i}"}}) end)
    :persistent_term.put(:bench_ets_table, table)
    table
  end

  defp ets_delete_benchmark do
    table = :ets.new(:bench_del, [:set, :public])
    :ets.insert(table, {1, "test"})
    :ets.delete(table, 1)
    :ets.delete(table)
  end

  defp map_put_benchmark do
    map = %{a: 1, b: 2, c: 3}
    Map.put(map, :d, 4)
  end

  defp map_get_benchmark do
    map = %{a: 1, b: 2, c: 3, d: 4, e: 5}
    Map.get(map, :c)
  end

  # JSON benchmarks
  defp json_encode_small do
    Jason.encode!(%{id: 1, name: "test", active: true})
  end

  defp json_encode_large do
    data = %{
      users: Enum.map(1..10, fn i -> %{id: i, name: "User #{i}", email: "user#{i}@test.com"} end),
      metadata: %{version: "1.0", timestamp: "2025-01-01T00:00:00Z"}
    }

    Jason.encode!(data)
  end

  defp json_decode_small do
    Jason.decode!(~s({"id":1,"name":"test","active":true}))
  end

  defp json_decode_large do
    json = ~s({"users":[{"id":1,"name":"User 1"},{"id":2,"name":"User 2"}],"count":2})
    Jason.decode!(json)
  end

  # Crypto benchmarks
  defp md5_hash_benchmark do
    :crypto.hash(:md5, "test data for hashing")
  end

  defp sha256_hash_benchmark do
    :crypto.hash(:sha256, "test data for hashing")
  end

  defp uuid_generate_benchmark do
    UUID.uuid4()
  rescue
    _ -> :crypto.strong_rand_bytes(16) |> Base.encode16()
  end

  # String benchmarks
  defp string_concat_benchmark do
    "Hello" <> " " <> "World" <> "!"
  end

  defp string_split_benchmark do
    String.split("one,two,three,four,five", ",")
  end

  defp regex_match_benchmark do
    Regex.match?(~r/\d+/, "test123abc")
  end

  # Concurrency benchmarks
  defp spawn_process_benchmark do
    pid = spawn(fn -> :ok end)
    Process.alive?(pid)
  end

  defp task_async_benchmark do
    task = Task.async(fn -> :ok end)
    Task.await(task, 5000)
  end

  defp send_message_benchmark do
    self_pid = self()
    send(self_pid, :test_message)

    receive do
      :test_message -> :ok
    after
      0 -> :timeout
    end
  end

  defp summarize_results(results) do
    by_category =
      results
      |> Enum.group_by(& &1.category)
      |> Enum.map(fn {cat, items} ->
        avg_ops = div(Enum.sum(Enum.map(items, & &1.ops_per_second)), length(items))
        {cat, %{count: length(items), avg_ops_per_second: avg_ops}}
      end)
      |> Map.new()

    total_ops = Enum.sum(Enum.map(results, & &1.ops_per_second))

    %{
      total_benchmarks: length(results),
      by_category: by_category,
      total_ops_per_second: total_ops,
      fastest: Enum.max_by(results, & &1.ops_per_second),
      slowest: Enum.min_by(results, & &1.ops_per_second)
    }
  end

  defp output_summary(output) do
    IO.puts("")
    IO.puts("\e[90m━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\e[0m")
    IO.puts("\e[1m📊 SUMMARY\e[0m")
    IO.puts("")

    IO.puts("  Total benchmarks: #{output.summary.total_benchmarks}")

    IO.puts(
      "  Fastest: \e[32m#{output.summary.fastest.name}\e[0m (#{format_ops(output.summary.fastest.ops_per_second)})"
    )

    IO.puts(
      "  Slowest: \e[33m#{output.summary.slowest.name}\e[0m (#{format_ops(output.summary.slowest.ops_per_second)})"
    )

    IO.puts("")

    IO.puts("\e[1mBy Category:\e[0m")

    Enum.each(output.summary.by_category, fn {cat, stats} ->
      IO.puts(
        "  #{String.pad_trailing(to_string(cat), 15)} #{stats.count} tests, avg #{format_ops(stats.avg_ops_per_second)}"
      )
    end)

    IO.puts("")
  end

  defp format_ops(ops) when ops >= 1_000_000, do: "#{Float.round(ops / 1_000_000, 2)}M ops/s"
  defp format_ops(ops) when ops >= 1_000, do: "#{Float.round(ops / 1_000, 1)}K ops/s"
  defp format_ops(ops), do: "#{ops} ops/s"

  defp save_results(output) do
    dir = Path.join([File.cwd!(), ".claude", "reports", "benchmarks"])
    File.mkdir_p!(dir)

    date = Date.utc_today() |> Date.to_iso8601()
    filename = Path.join(dir, "benchmark-#{date}.json")

    File.write!(filename, Jason.encode!(output, pretty: true))
    IO.puts("  \e[32m✓\e[0m Results saved to #{filename}")
  end
end
