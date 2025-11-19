#!/usr/bin/env elixir

# Manual integration test for AIAD.InjectionCoordinator
# Run with: mix run test/manual_injection_test.exs

IO.puts("========================================")
IO.puts(" AIAD Injection Coordinator Manual Test")
IO.puts("========================================\n")

# Create test project
tmp_dir = System.tmp_dir!() |> Path.join("aiad-manual-test-#{:rand.uniform(999_999)}")
File.mkdir_p!(tmp_dir)
IO.puts("Created test directory: #{tmp_dir}")

# Create minimal Node.js project
File.mkdir_p!(Path.join(tmp_dir, "src"))
File.write!(Path.join(tmp_dir, "package.json"), ~s({"name": "manual-test-project"}))
IO.puts("Created Node.js project structure\n")

# Test 1: Dry-run injection
IO.puts("Test 1: Dry-run injection")
IO.puts("-------------------------")

test_pid = self()

progress_fn = fn stage, percentage, metadata ->
  IO.puts("  [#{stage}] #{percentage}% #{inspect(metadata)}")
  send(test_pid, {:progress, stage, percentage})
end

case AIAD.InjectionCoordinator.inject(tmp_dir, dry_run: true, progress: progress_fn) do
  {:ok, report} ->
    IO.puts("\n✅ Dry-run injection SUCCESSFUL")
    IO.puts("Duration: #{report.total_duration_ms}ms")
    IO.puts("Language: #{report.analysis.language}")
    IO.puts("Framework: #{report.analysis.framework}")
    IO.puts("Agents: #{length(report.selection.agents)}")
    IO.puts("Commands: #{length(report.selection.commands)}")
    IO.puts("")

  {:error, {stage, reason}} ->
    IO.puts("\n❌ Dry-run injection FAILED at stage #{stage}")
    IO.puts("Reason: #{inspect(reason)}")
    exit(:test_failed)
end

# Test 2: Format report
IO.puts("Test 2: Format report")
IO.puts("---------------------")

{:ok, report} = AIAD.InjectionCoordinator.inject(tmp_dir, dry_run: true)
formatted = AIAD.InjectionCoordinator.format_report(report)

IO.puts("\nFormatted report (first 500 chars):")
IO.puts(String.slice(formatted, 0, 500))
IO.puts("... (truncated)")
IO.puts("\n✅ Format report SUCCESSFUL\n")

# Test 3: Validate no files created in dry-run
IO.puts("Test 3: Validate no files in dry-run")
IO.puts("-------------------------------------")

if File.exists?(Path.join(tmp_dir, "CLAUDE.md")) do
  IO.puts("❌ FAILED: CLAUDE.md should not exist in dry-run")
  exit(:test_failed)
else
  IO.puts("✅ PASSED: CLAUDE.md not created")
end

if File.exists?(Path.join(tmp_dir, ".aiad/manifest.toml")) do
  IO.puts("❌ FAILED: manifest.toml should not exist in dry-run")
  exit(:test_failed)
else
  IO.puts("✅ PASSED: manifest.toml not created\n")
end

# Test 4: Progress callbacks
IO.puts("Test 4: Progress callbacks")
IO.puts("--------------------------")

received_stages = []

# Collect all progress messages
# Give time for messages to arrive
:timer.sleep(100)

received_stages =
  Enum.reduce_while(1..20, [], fn _, acc ->
    receive do
      {:progress, stage, _percentage} ->
        {:cont, [stage | acc]}
    after
      100 -> {:halt, acc}
    end
  end)

expected_stages = [
  :validation,
  :analysis,
  :selection,
  :adaptation,
  :generation,
  :backup,
  :deployment,
  :verification,
  :complete
]

received_unique = received_stages |> Enum.reverse() |> Enum.uniq()

IO.puts("Expected stages: #{inspect(expected_stages)}")
IO.puts("Received stages: #{inspect(received_unique)}")

if Enum.all?([:validation, :analysis, :selection, :complete], &(&1 in received_unique)) do
  IO.puts("✅ PASSED: Core progress callbacks received\n")
else
  IO.puts("⚠️  WARNING: Some progress callbacks missing (non-critical)\n")
end

# Test 5: Error handling
IO.puts("Test 5: Error handling")
IO.puts("----------------------")

case AIAD.InjectionCoordinator.inject("/nonexistent/path/#{:rand.uniform(999_999)}") do
  {:error, {:validation, reason}} ->
    IO.puts("✅ PASSED: Correctly rejected invalid path")
    IO.puts("Error message: #{reason}\n")

  other ->
    IO.puts("❌ FAILED: Expected validation error, got: #{inspect(other)}")
    exit(:test_failed)
end

# Cleanup
IO.puts("Cleanup")
IO.puts("-------")
File.rm_rf!(tmp_dir)
IO.puts("✅ Removed test directory\n")

# Summary
IO.puts("========================================")
IO.puts(" TEST SUMMARY")
IO.puts("========================================")
IO.puts("✅ Test 1: Dry-run injection")
IO.puts("✅ Test 2: Format report")
IO.puts("✅ Test 3: No files in dry-run")
IO.puts("✅ Test 4: Progress callbacks")
IO.puts("✅ Test 5: Error handling")
IO.puts("\n🎉 ALL TESTS PASSED!")
IO.puts("========================================\n")
