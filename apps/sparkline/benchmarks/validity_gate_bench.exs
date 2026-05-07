# ValidityGate Performance Benchmarks
# Test all three layers with various input types

Benchee.run(
  %{
    # Layer 1: Deterministic tests
    "deterministic_empty" => fn ->
      Sparkline.Analysis.ValidityGate.validate("")
    end,
    "deterministic_short" => fn ->
      Sparkline.Analysis.ValidityGate.validate("abc")
    end,
    "deterministic_keyboard_mash" => fn ->
      Sparkline.Analysis.ValidityGate.validate("asdfasdfasdf")
    end,
    "deterministic_repetitive" => fn ->
      Sparkline.Analysis.ValidityGate.validate("aaaaaaaaaa")
    end,

    # Layer 2: Heuristic tests
    "heuristic_nonsense" => fn ->
      Sparkline.Analysis.ValidityGate.validate("blhbhlbkb xyzqwerty")
    end,
    "heuristic_random" => fn ->
      Sparkline.Analysis.ValidityGate.validate("xjkdfhqw ertyxcvb plmn")
    end,

    # Valid content tests (should pass all layers)
    "valid_simple" => fn ->
      Sparkline.Analysis.ValidityGate.validate("What is the weather today?")
    end,
    "valid_complex" => fn ->
      Sparkline.Analysis.ValidityGate.validate("Analyze the performance metrics of our latest deployment and provide recommendations for optimization")
    end,

    # User-reported test cases
    "user_case_1" => fn ->
      Sparkline.Analysis.ValidityGate.validate("asfdasfasfasf")
    end,
    "user_case_2" => fn ->
      Sparkline.Analysis.ValidityGate.validate("lknklndsgklfnsů\\d?")
    end,

    # Edge cases
    "edge_unicode" => fn ->
      Sparkline.Analysis.ValidityGate.validate("こんにちは世界")
    end,
    "edge_emoji" => fn ->
      Sparkline.Analysis.ValidityGate.validate("Hello 👋 World 🌍")
    end,
    "edge_long_valid" => fn ->
      text = String.duplicate("This is a valid sentence. ", 100)
      Sparkline.Analysis.ValidityGate.validate(text)
    end,
    "edge_long_invalid" => fn ->
      text = String.duplicate("asdf", 250)
      Sparkline.Analysis.ValidityGate.validate(text)
    end
  },
  time: 10,
  memory_time: 2,
  warmup: 2,
  formatters: [
    Benchee.Formatters.Console,
    {Benchee.Formatters.HTML, file: "benchmarks/output/validity_gate.html"}
  ],
  print: [
    benchmarking: true,
    configuration: true,
    fast_warning: true
  ],
  unit_scaling: :smallest
)

# Additional load test for concurrent requests
IO.puts("\n=== LOAD TEST: Concurrent Request Simulation ===")

test_cases = [
  "asfdasfasfasf",
  "blhbhlbkb",
  "What is the weather?",
  "Analyze performance metrics",
  "",
  "abc",
  "aaaaaaa",
  String.duplicate("valid text ", 50)
]

# Test different concurrency levels
for concurrency <- [1, 10, 50, 100] do
  IO.puts("\nConcurrency Level: #{concurrency}")

  start_time = System.monotonic_time(:millisecond)

  results =
    1..1000
    |> Task.async_stream(
      fn _i ->
        input = Enum.random(test_cases)
        {time, result} = :timer.tc(fn ->
          Sparkline.Analysis.ValidityGate.validate(input)
        end)
        {time, result, input}
      end,
      max_concurrency: concurrency,
      timeout: 30_000
    )
    |> Enum.map(fn {:ok, val} -> val end)

  end_time = System.monotonic_time(:millisecond)
  total_time = end_time - start_time

  # Calculate statistics
  times = Enum.map(results, fn {time, _, _} -> time / 1000 end) # Convert to ms
  avg_time = Enum.sum(times) / length(times)
  max_time = Enum.max(times)
  min_time = Enum.min(times)
  p95 = Enum.at(Enum.sort(times), round(length(times) * 0.95))
  p99 = Enum.at(Enum.sort(times), round(length(times) * 0.99))

  valid_count = Enum.count(results, fn {_, result, _} ->
    match?({:ok, :valid}, result)
  end)

  invalid_count = Enum.count(results, fn {_, result, _} ->
    match?({:invalid, _}, result)
  end)

  throughput = 1000 / (total_time / 1000) # requests per second

  IO.puts("  Total Time: #{total_time}ms")
  IO.puts("  Throughput: #{Float.round(throughput, 2)} req/s")
  IO.puts("  Avg Response Time: #{Float.round(avg_time, 2)}ms")
  IO.puts("  Min Response Time: #{Float.round(min_time, 2)}ms")
  IO.puts("  Max Response Time: #{Float.round(max_time, 2)}ms")
  IO.puts("  P95: #{Float.round(p95, 2)}ms")
  IO.puts("  P99: #{Float.round(p99, 2)}ms")
  IO.puts("  Valid: #{valid_count}, Invalid: #{invalid_count}")
end

# Test memory usage patterns
IO.puts("\n=== MEMORY USAGE ANALYSIS ===")

inputs = [
  {"small", "test"},
  {"medium", String.duplicate("a", 1000)},
  {"large", String.duplicate("test ", 10_000)}
]

for {label, input} <- inputs do
  before_memory = :erlang.memory(:total)

  # Run validation 1000 times
  for _ <- 1..1000 do
    Sparkline.Analysis.ValidityGate.validate(input)
  end

  after_memory = :erlang.memory(:total)
  memory_used = (after_memory - before_memory) / 1024 / 1024 # Convert to MB

  IO.puts("#{label}: ~#{Float.round(memory_used, 2)}MB for 1000 validations")
end

IO.puts("\n=== BENCHMARK COMPLETE ===")
