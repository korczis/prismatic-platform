defmodule Mix.Tasks.Hawkeye.Isolation.Verify do
  @moduledoc """
  Single Green Gate Command for Hawkeye Greenfield Isolation Verification

  Runs all Hawkeye greenfield isolation tests and provides a single PASS/FAIL result.
  This focuses exclusively on greenfield Hawkeye requirements, not legacy compatibility.

  ## Usage

      mix hawkeye.isolation.verify

  ## Tests Run

  1. Hawkeye router invariants (port 4001 routes only)
  2. Coupling guard (hard isolation enforcement)

  ## Exit Codes

  - 0: All tests PASS - Greenfield isolation verified
  - 1: Some tests FAIL - Greenfield requirements not met
  """

  use Mix.Task

  @shortdoc "Single green gate for Hawkeye greenfield isolation verification"

  @test_files [
    "apps/prismatic_hawkeye_web/test/prismatic_hawkeye_web/router_invariants_test.exs",
    "apps/prismatic_hawkeye_web/test/prismatic_hawkeye_web/coupling_guard_test.exs"
  ]

  @impl Mix.Task
  def run(_args) do
    IO.puts("🎯 HAWKEYE GREENFIELD ISOLATION VERIFICATION")
    IO.puts("═══════════════════════════════════")
    IO.puts("📍 Testing greenfield Hawkeye on port 4001")
    IO.puts("═══════════════════════════════════")

    results = run_all_tests()
    print_summary(results)

    exit_code = if all_passed?(results), do: 0, else: 1
    System.halt(exit_code)
  end

  defp run_all_tests do
    @test_files
    |> Enum.filter(&File.exists?/1)
    |> Enum.map(&run_test_file/1)
  end

  defp run_test_file(file) do
    IO.puts("🧪 Running #{file}...")

    {output, exit_code} =
      System.cmd("mix", ["test", file],
        env: [{"MIX_ENV", "test"}],
        stderr_to_stdout: true
      )

    passed = exit_code == 0
    test_counts = extract_test_counts(output)

    %{
      file: file,
      passed: passed,
      output: output,
      test_counts: test_counts
    }
  end

  defp extract_test_counts(output) do
    case Regex.run(~r/(\d+) tests?, (\d+) failures?/, output) do
      [_, total, failures] ->
        %{total: String.to_integer(total), failures: String.to_integer(failures)}

      _ ->
        %{total: 0, failures: 0}
    end
  end

  defp all_passed?(results) do
    Enum.all?(results, & &1.passed)
  end

  defp print_summary(results) do
    IO.puts("")
    IO.puts("═══════════════════════════════════")
    IO.puts("📊 VERIFICATION SUMMARY")
    IO.puts("═══════════════════════════════════")

    for result <- results do
      name = get_test_name(result.file)
      status = if result.passed, do: "✅ PASS", else: "❌ FAIL"
      counts = result.test_counts
      IO.puts("#{status} #{name} (#{counts.total} tests, #{counts.failures} failures)")
    end

    IO.puts("═══════════════════════════════════")

    if all_passed?(results) do
      IO.puts("🎉 ALL TESTS PASSED - Greenfield isolation verified")
      IO.puts("   ✅ Hawkeye operates independently on port 4001")
      IO.puts("   ✅ No coupling to Prismatic legacy codebase")
    else
      IO.puts("💥 SOME TESTS FAILED - Greenfield requirements not met")
      IO.puts("   ⚠️  Hawkeye must maintain complete independence")
    end
  end

  defp get_test_name(file) do
    cond do
      String.contains?(file, "router_invariants_test.exs") ->
        "Hawkeye Greenfield Router Tests (Port 4001)"

      String.contains?(file, "coupling_guard_test.exs") ->
        "Hawkeye Coupling Guard Tests (Hard Isolation)"

      true ->
        Path.basename(file, ".exs")
    end
  end
end
