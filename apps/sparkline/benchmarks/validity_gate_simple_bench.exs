# ValidityGate Simple Performance Benchmarks
# Focus on deterministic and heuristic layers (no LLM)

IO.puts("=== VALIDITY GATE PERFORMANCE BENCHMARKS ===\n")

# Test cases organized by expected layer
deterministic_cases = [
  {"empty", ""},
  {"short", "abc"},
  {"keyboard_mash", "asdfasdfasdf"},
  {"repetitive", "aaaaaaaaaa"},
  {"user_case_1", "asfdasfasfasf"}
]

heuristic_cases = [
  {"nonsense", "blhbhlbkb xyzqwerty"},
  {"random", "xjkdfhqw ertyxcvb plmn"},
  {"user_case_2", "lknklndsgklfnsů\\d?"}
]

valid_cases = [
  {"simple", "What is the weather today?"},
  {"complex", "Analyze the performance metrics of our latest deployment and provide recommendations for optimization"},
  {"unicode", "こんにちは世界"},
  {"emoji", "Hello 👋 World 🌍"}
]

# Warmup
IO.puts("Warming up...")
for _ <- 1..100 do
  Sparkline.Analysis.ValidityGate.validate("test")
end

IO.puts("\n=== INDIVIDUAL CASE BENCHMARKS ===\n")

# Test each case individually
all_cases = [
  {"DETERMINISTIC INVALID", deterministic_cases},
  {"HEURISTIC INVALID", heuristic_cases},
  {"VALID CONTENT", valid_cases}
]

for {category, cases} <- all_cases do
  IO.puts("#{category}:")

  for {label, input} <- cases do
    # Run 1000 iterations and measure
    iterations = 1000

    {total_time, results} = :timer.tc(fn ->
      for _ <- 1..iterations do
        Sparkline.Analysis.ValidityGate.validate(input)
      end
    end)

    avg_time = total_time / iterations / 1000  # Convert to ms

    # Get one result to check validity
    result = Sparkline.Analysis.ValidityGate.validate(input)
    validity = case result do
      {:ok, :valid} -> "VALID"
      {:invalid, %{failure_code: code, layer: layer}} -> "INVALID (#{layer}/#{code})"
      _ -> "UNKNOWN"
    end

    IO.puts("  #{String.pad_trailing(label <> ":", 20)} #{Float.round(avg_time, 3)}ms avg | #{validity}")
  end
  IO.puts("")
end

# Throughput test
IO.puts("=== THROUGHPUT TEST ===\n")

test_inputs =
  Enum.map(deterministic_cases, fn {_, input} -> input end) ++
  Enum.map(heuristic_cases, fn {_, input} -> input end) ++
  Enum.map(valid_cases, fn {_, input} -> input end)

for requests <- [100, 500, 1000, 5000] do
  IO.puts("Testing #{requests} sequential requests...")

  {elapsed, _} = :timer.tc(fn ->
    for _ <- 1..requests do
      input = Enum.random(test_inputs)
      Sparkline.Analysis.ValidityGate.validate(input)
    end
  end)

  throughput = requests / (elapsed / 1_000_000)  # requests per second
  avg_latency = elapsed / requests / 1000  # ms per request

  IO.puts("  Time: #{Float.round(elapsed / 1000, 1)}ms")
  IO.puts("  Throughput: #{Float.round(throughput, 1)} req/s")
  IO.puts("  Avg Latency: #{Float.round(avg_latency, 3)}ms")
  IO.puts("")
end

# Concurrent throughput test
IO.puts("=== CONCURRENT THROUGHPUT TEST ===\n")

for concurrency <- [1, 5, 10, 20, 50] do
  IO.puts("Concurrency level: #{concurrency}")

  total_requests = 1000

  {elapsed, results} = :timer.tc(fn ->
    1..total_requests
    |> Task.async_stream(
      fn _i ->
        input = Enum.random(test_inputs)
        {time, result} = :timer.tc(fn ->
          Sparkline.Analysis.ValidityGate.validate(input)
        end)
        {time, result}
      end,
      max_concurrency: concurrency,
      timeout: 10_000
    )
    |> Enum.to_list()
  end)

  throughput = total_requests / (elapsed / 1_000_000)

  # Extract individual times
  times = results
    |> Enum.map(fn {:ok, {time, _}} -> time / 1000 end)  # Convert to ms
    |> Enum.sort()

  avg = Enum.sum(times) / length(times)
  p50 = Enum.at(times, round(length(times) * 0.50))
  p95 = Enum.at(times, round(length(times) * 0.95))
  p99 = Enum.at(times, round(length(times) * 0.99))

  IO.puts("  Throughput: #{Float.round(throughput, 1)} req/s")
  IO.puts("  Latency - Avg: #{Float.round(avg, 2)}ms, P50: #{Float.round(p50, 2)}ms, P95: #{Float.round(p95, 2)}ms, P99: #{Float.round(p99, 2)}ms")
  IO.puts("")
end

# Memory usage test
IO.puts("=== MEMORY USAGE TEST ===\n")

test_sizes = [
  {"tiny (10 chars)", String.duplicate("a", 10)},
  {"small (100 chars)", String.duplicate("test ", 20)},
  {"medium (1KB)", String.duplicate("test ", 200)},
  {"large (10KB)", String.duplicate("test ", 2000)},
  {"huge (100KB)", String.duplicate("test ", 20_000)}
]

for {label, input} <- test_sizes do
  :erlang.garbage_collect()
  before = :erlang.memory(:total)

  # Run 100 validations
  for _ <- 1..100 do
    Sparkline.Analysis.ValidityGate.validate(input)
  end

  after_mem = :erlang.memory(:total)
  diff = (after_mem - before) / 1024  # Convert to KB

  IO.puts("#{String.pad_trailing(label <> ":", 25)} #{Float.round(diff, 2)} KB for 100 validations")
end

IO.puts("\n=== PERFORMANCE TARGETS ===")
IO.puts("Target: <10ms for ValidityGate deterministic/heuristic")
IO.puts("Target: <200ms for LLM classification (when needed)")
IO.puts("\n=== BENCHMARK COMPLETE ===")
