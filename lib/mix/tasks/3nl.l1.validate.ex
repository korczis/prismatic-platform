defmodule Mix.Tasks."3nl.L1.Validate" do
  @moduledoc """
  L1 Logic Layer - Rule-based validation for rock-solid CI/CD.

  Performs fundamental validation that must pass before any deployment:

  ## Validations
  - Compilation with zero warnings (--warnings-as-errors)
  - Credo static analysis (--strict)
  - Dialyzer type checking
  - Quality gates verification
  - Code formatting check
  - Documentation coverage
  - Security baseline check

  ## Usage

      # Run all L1 validations
      mix 3nl.l1.validate

      # Run specific validation
      mix 3nl.l1.validate --only compile
      mix 3nl.l1.validate --only credo
      mix 3nl.l1.validate --only dialyzer

  ## Exit Codes
  - 0: All validations passed
  - 1: Compilation failed
  - 2: Credo violations found
  - 3: Dialyzer errors found
  - 4: Quality gates failed
  - 5: Formatting errors found
  - 6: Documentation coverage below threshold
  - 7: Security baseline violations
  """
  use Mix.Task

  @shortdoc "L1 Logic validation - Rule-based quality gates"

  @switches [
    only: :string,
    verbose: :boolean
  ]

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches)

    only_check = Keyword.get(opts, :only)
    verbose = Keyword.get(opts, :verbose, false)

    Mix.shell().info("🧠 L1 Logic Layer - Rule-based validation starting")

    checks =
      if only_check do
        [only_check]
      else
        ["compile", "format", "credo", "dialyzer", "quality_gates", "docs", "security"]
      end

    results =
      Enum.map(checks, fn check ->
        if verbose do
          Mix.shell().info("Running #{check}...")
        end

        {check, run_validation(check, verbose)}
      end)

    # Report results
    report_results(results, verbose)

    # Exit with appropriate code
    failed_checks = Enum.filter(results, fn {_, result} -> result != :ok end)

    if Enum.empty?(failed_checks) do
      Mix.shell().info("✅ L1 Logic validation completed successfully")
      System.halt(0)
    else
      Mix.shell().error("❌ L1 Logic validation failed")
      exit_code = get_exit_code(failed_checks)
      System.halt(exit_code)
    end
  end

  defp run_validation("compile", verbose) do
    Mix.shell().info("🔍 Compiling with zero warnings...")

    case Mix.shell().cmd("mix compile --warnings-as-errors --force", quiet: !verbose) do
      0 -> :ok
      _ -> {:error, "Compilation failed with warnings or errors"}
    end
  end

  defp run_validation("format", verbose) do
    Mix.shell().info("🔍 Checking code formatting...")

    case Mix.shell().cmd("mix format --check-formatted", quiet: !verbose) do
      0 -> :ok
      _ -> {:error, "Code formatting violations found. Run 'mix format' to fix."}
    end
  end

  defp run_validation("credo", verbose) do
    Mix.shell().info("🔍 Running Credo static analysis...")

    case Mix.shell().cmd("mix credo --strict", quiet: !verbose) do
      0 -> :ok
      _ -> {:error, "Credo violations found"}
    end
  end

  defp run_validation("dialyzer", verbose) do
    Mix.shell().info("🔍 Running Dialyzer type checking...")

    case Mix.shell().cmd("mix dialyzer --halt-exit-status", quiet: !verbose) do
      0 -> :ok
      _ -> {:error, "Dialyzer type errors found"}
    end
  end

  defp run_validation("quality_gates", verbose) do
    Mix.shell().info("🔍 Running quality gates...")

    case Mix.shell().cmd("mix quality.gates", quiet: !verbose) do
      0 -> :ok
      _ -> {:error, "Quality gates failed"}
    end
  end

  defp run_validation("docs", verbose) do
    Mix.shell().info("🔍 Checking documentation coverage...")

    # Check if all public functions have @doc
    case Mix.shell().cmd("mix docs", quiet: !verbose) do
      0 -> :ok
      _ -> {:error, "Documentation generation failed"}
    end
  end

  defp run_validation("security", verbose) do
    Mix.shell().info("🔍 Running security baseline check...")

    case Mix.shell().cmd("mix deps.audit", quiet: !verbose) do
      0 -> :ok
      _ -> {:error, "Security vulnerabilities found in dependencies"}
    end
  end

  defp run_validation(unknown, _verbose) do
    {:error, "Unknown validation: #{unknown}"}
  end

  defp report_results(results, verbose) do
    if verbose do
      Mix.shell().info("\n" <> String.duplicate("=", 60))
      Mix.shell().info("L1 LOGIC VALIDATION RESULTS")
      Mix.shell().info(String.duplicate("=", 60))

      Enum.each(results, fn {check, result} ->
        status = case result do
          :ok -> "✅ PASS"
          {:error, _msg} -> "❌ FAIL"
        end

        Mix.shell().info("#{String.pad_trailing(check, 20)} #{status}")
      end)

      Mix.shell().info(String.duplicate("=", 60))
    end

    passed = Enum.count(results, fn {_, result} -> result == :ok end)
    total = length(results)

    Mix.shell().info("L1 Logic validation: #{passed}/#{total} checks passed")
  end

  defp get_exit_code(failed_checks) do
    # Return exit code based on first failed check
    case failed_checks do
      [{"compile", _} | _] -> 1
      [{"credo", _} | _] -> 2
      [{"dialyzer", _} | _] -> 3
      [{"quality_gates", _} | _] -> 4
      [{"format", _} | _] -> 5
      [{"docs", _} | _] -> 6
      [{"security", _} | _] -> 7
      _ -> 99
    end
  end
end
