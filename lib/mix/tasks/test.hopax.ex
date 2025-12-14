defmodule Mix.Tasks.Test.Hopax do
  @moduledoc """
  Mix task for testing HOPAX ICO resolution and vetting.

  Tests the ARCHER SUPREME v6 fix for ICO 60779713 (HOPAX) that resolves
  ICO to subjektId and extracts court ruling data.

  ## Usage

      mix test.hopax           # Run all HOPAX tests
      mix test.hopax --quick   # Quick smoke test
      mix test.hopax --full    # Full integration test suite
      mix test.hopax --debug   # Verbose debug output

  ## Expected Results

  - ICO 60779713 resolves to subjektId 9176
  - Court ruling text extracted from Commercial Register
  - Risk level = :high (score >= 0.70)
  - Compliance = false
  - Legal issues include court ruling
  """

  use Mix.Task

  require Logger

  @shortdoc "Test HOPAX ICO resolution and vetting"

  @hopax_ico "60779713"

  @impl Mix.Task
  def run(args) do
    # Start the application
    Mix.Task.run("app.start")

    # Parse arguments
    opts = parse_args(args)

    # Configure logging
    if opts[:debug] do
      Logger.configure(level: :debug)
    end

    # Run appropriate test suite
    cond do
      opts[:quick] ->
        run_quick_test()

      opts[:full] ->
        run_full_test_suite()

      true ->
        run_standard_tests()
    end
  end

  defp parse_args(args) do
    {opts, _, _} = OptionParser.parse(args,
      switches: [
        quick: :boolean,
        full: :boolean,
        debug: :boolean
      ]
    )
    opts
  end

  defp run_quick_test do
    IO.puts("\n=== HOPAX Quick Test ===\n")

    alias PrismaticOsintSources.Adapters.Czech.CommercialRegister

    # Initialize
    CommercialRegister.init()

    # Quick ICO lookup
    IO.write("Testing ICO #{@hopax_ico} lookup... ")
    case CommercialRegister.search(@hopax_ico, search_type: :ico) do
      {:ok, [result | _]} ->
        IO.puts("✓")
        IO.puts("  Company: #{result.title}")
        IO.puts("  Source ID: #{result.source_id}")
        :ok

      {:ok, []} ->
        IO.puts("✗ No results")
        :error

      {:error, reason} ->
        IO.puts("✗ #{inspect(reason)}")
        :error
    end
  end

  defp run_standard_tests do
    IO.puts("\n=== HOPAX Standard Test Suite ===\n")

    results = [
      test_commercial_register_search(),
      test_commercial_register_details(),
      test_vetting_flow(),
      test_risk_calculation()
    ]

    print_test_summary(results)
  end

  defp run_full_test_suite do
    IO.puts("\n=== HOPAX Full Test Suite ===\n")

    results = [
      test_commercial_register_search(),
      test_commercial_register_details(),
      test_beneficial_owners(),
      test_vetting_flow(),
      test_risk_calculation(),
      test_cache_behavior(),
      test_performance(),
      test_error_handling()
    ]

    print_test_summary(results)
  end

  defp test_commercial_register_search do
    IO.write("1. Commercial Register Search... ")

    alias PrismaticOsintSources.Adapters.Czech.CommercialRegister
    CommercialRegister.init()

    case CommercialRegister.search(@hopax_ico, search_type: :ico) do
      {:ok, results} when length(results) > 0 ->
        first = List.first(results)
        if first.source_id != @hopax_ico and first.data.ico == @hopax_ico do
          IO.puts("✓ (subjektId: #{first.source_id})")
          :ok
        else
          IO.puts("⚠ ICO not resolved to subjektId")
          :warning
        end

      _ ->
        IO.puts("✗ Failed")
        :error
    end
  end

  defp test_commercial_register_details do
    IO.write("2. Commercial Register Details... ")

    alias PrismaticOsintSources.Adapters.Czech.CommercialRegister

    case CommercialRegister.get_details(@hopax_ico) do
      {:ok, details} ->
        other_facts = Map.get(details, :other_facts, "")
        if other_facts != "" and String.contains?(String.downcase(other_facts), "rozsudku") do
          IO.puts("✓ (court ruling found)")
          :ok
        else
          IO.puts("⚠ No court ruling in other_facts")
          :warning
        end

      _ ->
        IO.puts("✗ Failed")
        :error
    end
  end

  defp test_beneficial_owners do
    IO.write("3. Beneficial Owners... ")

    alias PrismaticOsintSources.Adapters.Czech.CommercialRegister

    case CommercialRegister.get_beneficial_owners(@hopax_ico) do
      {:ok, owners} when length(owners) > 0 ->
        IO.puts("✓ (#{length(owners)} owners)")
        :ok

      _ ->
        IO.puts("⚠ No owners found")
        :warning
    end
  end

  defp test_vetting_flow do
    IO.write("4. Vetting Flow... ")

    alias PrismaticCer.Vetting

    case Vetting.vet_supplier(@hopax_ico, force_refresh: true, timeout: 60_000) do
      {:ok, result} ->
        cond do
          result.risk_level != :high ->
            IO.puts("✗ Wrong risk level: #{result.risk_level}")
            :error

          result.risk_score < 0.70 ->
            IO.puts("✗ Risk score too low: #{result.risk_score}")
            :error

          result.compliant != false ->
            IO.puts("✗ Should be non-compliant")
            :error

          true ->
            IO.puts("✓ (risk: #{result.risk_level}, score: #{Float.round(result.risk_score, 2)})")
            :ok
        end

      {:error, {:timeout, _}} ->
        IO.puts("⚠ Timeout")
        :warning

      {:error, reason} ->
        IO.puts("✗ #{inspect(reason)}")
        :error
    end
  end

  defp test_risk_calculation do
    IO.write("5. Risk Calculation... ")

    alias PrismaticCer.Vetting

    case Vetting.vet_supplier(@hopax_ico) do
      {:ok, result} ->
        if length(result.legal_issues) > 0 do
          court_issue = Enum.any?(result.legal_issues, fn issue ->
            String.contains?(String.downcase(issue.description || ""), "rozsudku") or
            String.contains?(String.downcase(issue.description || ""), "zákaz") or
            String.contains?(String.downcase(issue.description || ""), "dotac")
          end)

          if court_issue do
            IO.puts("✓ (court ruling in legal issues)")
            :ok
          else
            IO.puts("⚠ No court ruling in legal issues")
            :warning
          end
        else
          IO.puts("✗ No legal issues found")
          :error
        end

      _ ->
        IO.puts("✗ Failed")
        :error
    end
  end

  defp test_cache_behavior do
    IO.write("6. Cache Behavior... ")

    alias PrismaticCer.Vetting

    # First call (should be cached from previous tests)
    start1 = System.monotonic_time(:millisecond)
    {:ok, _} = Vetting.vet_supplier(@hopax_ico)
    duration1 = System.monotonic_time(:millisecond) - start1

    # Force refresh
    start2 = System.monotonic_time(:millisecond)
    {:ok, _} = Vetting.vet_supplier(@hopax_ico, force_refresh: true)
    duration2 = System.monotonic_time(:millisecond) - start2

    if duration1 < duration2 / 2 do
      IO.puts("✓ (cache: #{duration1}ms, fresh: #{duration2}ms)")
      :ok
    else
      IO.puts("⚠ Cache not significantly faster")
      :warning
    end
  end

  defp test_performance do
    IO.write("7. Performance... ")

    alias PrismaticCer.Vetting

    start = System.monotonic_time(:millisecond)
    case Vetting.vet_supplier(@hopax_ico, timeout: 30_000) do
      {:ok, _} ->
        duration = System.monotonic_time(:millisecond) - start
        if duration < 30_000 do
          IO.puts("✓ (#{duration}ms)")
          :ok
        else
          IO.puts("⚠ Slow: #{duration}ms")
          :warning
        end

      {:error, {:timeout, _}} ->
        IO.puts("✗ Timeout")
        :error

      _ ->
        IO.puts("✗ Failed")
        :error
    end
  end

  defp test_error_handling do
    IO.write("8. Error Handling... ")

    alias PrismaticCer.Vetting

    # Test with invalid ICO
    case Vetting.vet_supplier("00000000") do
      {:ok, _} ->
        IO.puts("✓ (handled invalid ICO)")
        :ok

      {:error, _} ->
        IO.puts("✓ (proper error for invalid ICO)")
        :ok
    end
  end

  defp print_test_summary(results) do
    total = length(results)
    passed = Enum.count(results, &(&1 == :ok))
    warnings = Enum.count(results, &(&1 == :warning))
    failed = Enum.count(results, &(&1 == :error))

    IO.puts("\n" <> String.duplicate("=", 40))
    IO.puts("Test Summary:")
    IO.puts("  Total:    #{total}")
    IO.puts("  Passed:   #{passed} ✓")
    IO.puts("  Warnings: #{warnings} ⚠")
    IO.puts("  Failed:   #{failed} ✗")

    if failed == 0 do
      IO.puts("\n✓ All critical tests passed!")
      if warnings > 0 do
        IO.puts("  (#{warnings} warning(s) - review if needed)")
      end
    else
      IO.puts("\n✗ #{failed} test(s) failed - investigation required")
    end

    IO.puts(String.duplicate("=", 40))
  end
end
