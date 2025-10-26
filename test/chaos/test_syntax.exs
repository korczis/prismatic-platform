# Simple syntax validation for chaos tests
# Run with: elixir test/chaos/test_syntax.exs

files = [
  "scheduler_resilience_test.exs",
  "validator_resilience_test.exs",
  "quality_gates_resilience_test.exs",
  "telemetry_resilience_test.exs"
]

IO.puts("═══════════════════════════════════════")
IO.puts("Chaos Test Syntax Validation")
IO.puts("═══════════════════════════════════════\n")

results = Enum.map(files, fn file ->
  path = Path.join(__DIR__, file)

  result = case Code.compile_file(path) do
    modules when is_list(modules) and length(modules) > 0 ->
      {module, _binary} = List.first(modules)
      {:ok, module}
    _ ->
      {:error, "Compilation failed"}
  end

  case result do
    {:ok, module} ->
      IO.puts("✓ #{file} - #{inspect(module)}")
      :ok
    {:error, reason} ->
      IO.puts("✗ #{file} - #{reason}")
      :error
  end

  result
end)

success_count = Enum.count(results, fn result -> match?({:ok, _}, result) end)
total_count = length(results)

IO.puts("\n═══════════════════════════════════════")
IO.puts("Results: #{success_count}/#{total_count} passed")

if success_count == total_count do
  IO.puts("STATUS: ✓ ALL TESTS VALID")
  System.halt(0)
else
  IO.puts("STATUS: ✗ SOME TESTS FAILED")
  System.halt(1)
end
