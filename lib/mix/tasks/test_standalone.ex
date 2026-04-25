defmodule Mix.Tasks.TestStandalone do
  @moduledoc """
  Mix task for testing the STANDALONE isolation feature.

  This task runs all regression tests for the STANDALONE environment variable
  functionality, ensuring that applications can be selectively disabled to
  prevent port conflicts.

  ## Usage

      mix test.standalone           # Run all STANDALONE tests
      mix test.standalone --quick    # Run quick CI tests only
      mix test.standalone --full     # Run comprehensive test suite

  ## Options

    * `--quick` - Run only quick CI validation tests
    * `--full` - Run full comprehensive test suite including performance tests
    * `--verbose` - Show detailed test output

  ## Examples

      # Basic test run
      $ mix test.standalone

      # Quick CI validation
      $ mix test.standalone --quick

      # Full test suite with verbose output
      $ mix test.standalone --full --verbose

  ## Environment Variables

  The task tests various STANDALONE values:
    * `true`, `TRUE`, `1`, `yes`, `YES` - Enable standalone mode
    * `false`, `FALSE`, `0`, `no`, `NO`, `""` - Disable standalone mode
    * Not set - Default behavior (standalone disabled)
  """

  use Mix.Task
  require Logger

  @shortdoc "Test STANDALONE isolation feature"

  @impl Mix.Task
  def run(args) do
    {opts, _} = OptionParser.parse!(args,
      switches: [
        quick: :boolean,
        full: :boolean,
        verbose: :boolean
      ]
    )

    Mix.Task.run("compile")
    Application.ensure_all_started(:logger)

    Mix.shell().info("\n" <> IO.ANSI.cyan() <> "STANDALONE Isolation Test Suite" <> IO.ANSI.reset())
    Mix.shell().info("================================\n")

    # Save original STANDALONE value
    original_standalone = System.get_env("STANDALONE")

    try do
      cond do
        opts[:quick] ->
          run_quick_tests(opts[:verbose])
        opts[:full] ->
          run_full_tests(opts[:verbose])
        true ->
          run_standard_tests(opts[:verbose])
      end
    after
      # Restore original STANDALONE value
      restore_env("STANDALONE", original_standalone)
    end
  end

  defp run_quick_tests(verbose) do
    Mix.shell().info("Running quick CI validation tests...\n")

    tests = [
      {"Sparkline isolation", "apps/sparkline/test/standalone_isolation_test.exs"},
      {"Prismatic MCP isolation", "apps/prismatic_mcp/test/standalone_isolation_test.exs"},
      {"CI quick validation", "test/ci/standalone_test_suite.exs --only ci"}
    ]

    run_test_files(tests, verbose)
  end

  defp run_standard_tests(verbose) do
    Mix.shell().info("Running standard test suite...\n")

    tests = [
      {"Sparkline isolation", "apps/sparkline/test/standalone_isolation_test.exs"},
      {"Prismatic MCP isolation", "apps/prismatic_mcp/test/standalone_isolation_test.exs"},
      {"Umbrella integration", "test/standalone_umbrella_integration_test.exs"},
      {"CI validation", "test/ci/standalone_test_suite.exs --only ci"}
    ]

    run_test_files(tests, verbose)
  end

  defp run_full_tests(verbose) do
    Mix.shell().info("Running comprehensive test suite...\n")

    # First run standard tests
    tests = [
      {"Sparkline isolation", "apps/sparkline/test/standalone_isolation_test.exs"},
      {"Prismatic MCP isolation", "apps/prismatic_mcp/test/standalone_isolation_test.exs"},
      {"Umbrella integration", "test/standalone_umbrella_integration_test.exs"},
      {"CI validation", "test/ci/standalone_test_suite.exs"},
      {"Performance tests", "test/ci/standalone_test_suite.exs --only performance"},
      {"Regression tests", "test/ci/standalone_test_suite.exs --only regression"}
    ]

    run_test_files(tests, verbose)

    # Then run environment matrix tests
    Mix.shell().info("\n" <> IO.ANSI.yellow() <> "Testing environment matrix..." <> IO.ANSI.reset())
    run_environment_matrix_tests(verbose)
  end

  defp run_test_files(tests, verbose) do
    results = Enum.map(tests, fn {name, file_spec} ->
      IO.write("  Testing #{name}... ")

      cmd = "mix test #{file_spec}"
      cmd = if verbose, do: cmd, else: cmd <> " 2>/dev/null"

      case System.cmd("mix", ["test"] ++ String.split(file_spec), stderr_to_stdout: !verbose) do
        {_output, 0} ->
          Mix.shell().info(IO.ANSI.green() <> "✓ PASSED" <> IO.ANSI.reset())
          {:ok, name}
        {output, _} ->
          Mix.shell().info(IO.ANSI.red() <> "✗ FAILED" <> IO.ANSI.reset())
          if verbose do
            Mix.shell().info("\n" <> output)
          end
          {:error, name}
      end
    end)

    print_summary(results)
  end

  defp run_environment_matrix_tests(verbose) do
    test_cases = [
      {"true", true},
      {"TRUE", true},
      {"1", true},
      {"yes", true},
      {"YES", true},
      {"false", false},
      {"FALSE", false},
      {"0", false},
      {"no", false},
      {"NO", false},
      {"", false}
    ]

    Mix.shell().info("\nTesting STANDALONE values:")

    results = Enum.map(test_cases, fn {value, should_skip} ->
      System.put_env("STANDALONE", value)

      sparkline_mode = Sparkline.Application.standalone_mode?()
      mcp_mode = Prismatic.MCP.Application.standalone_mode?()

      correct = sparkline_mode == should_skip and mcp_mode == should_skip

      status = if correct do
        IO.ANSI.green() <> "✓" <> IO.ANSI.reset()
      else
        IO.ANSI.red() <> "✗" <> IO.ANSI.reset()
      end

      Mix.shell().info("  STANDALONE='#{value}' -> skip=#{should_skip} #{status}")

      if correct, do: {:ok, value}, else: {:error, value}
    end)

    # Test with unset STANDALONE
    System.delete_env("STANDALONE")
    sparkline_mode = Sparkline.Application.standalone_mode?()
    mcp_mode = Prismatic.MCP.Application.standalone_mode?()
    unset_correct = !sparkline_mode and !mcp_mode

    status = if unset_correct do
      IO.ANSI.green() <> "✓" <> IO.ANSI.reset()
    else
      IO.ANSI.red() <> "✗" <> IO.ANSI.reset()
    end

    Mix.shell().info("  STANDALONE=<unset> -> skip=false #{status}")

    final_results = if unset_correct do
      results ++ [{:ok, "unset"}]
    else
      results ++ [{:error, "unset"}]
    end

    print_summary(final_results)
  end

  defp print_summary(results) do
    total = length(results)
    passed = Enum.count(results, fn {status, _} -> status == :ok end)
    failed = total - passed

    Mix.shell().info("\n" <> String.duplicate("-", 40))
    Mix.shell().info("Summary: #{passed}/#{total} tests passed")

    if failed > 0 do
      failed_names = results
        |> Enum.filter(fn {status, _} -> status == :error end)
        |> Enum.map(fn {_, name} -> name end)

      Mix.shell().info(IO.ANSI.red() <> "Failed tests: #{Enum.join(failed_names, ", ")}" <> IO.ANSI.reset())
      exit({:shutdown, 1})
    else
      Mix.shell().info(IO.ANSI.green() <> "All tests passed!" <> IO.ANSI.reset())
    end
  end

  defp restore_env(key, nil), do: System.delete_env(key)
  defp restore_env(key, value), do: System.put_env(key, value)
end
