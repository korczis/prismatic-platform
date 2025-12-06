defmodule Mix.Tasks.Quality.DeploymentCheck do
  @moduledoc """
  Runs comprehensive deployment quality checks.

  This task verifies that the application is ready for production deployment
  by running all quality gates that prevent functional regressions.

  ## Examples

      mix quality.deployment_check
      mix quality.deployment_check --strict
      mix quality.deployment_check --report
  """

  @shortdoc "Run comprehensive deployment quality checks"

  use Mix.Task

  def run(args) do
    {opts, _, _} = OptionParser.parse(args,
      switches: [strict: :boolean, report: :boolean],
      aliases: [s: :strict, r: :report]
    )

    Mix.shell().info("🚀 Running Deployment Quality Checks...")

    # Start applications needed for tests
    Mix.Task.run("app.start")

    gates = [
      {"Compilation", &check_compilation/0},
      {"Code Quality", &check_credo/0},
      {"Static Analysis", &check_quality_gates/0},
      {"Unit Tests", &check_unit_tests/0},
      {"Database Safety", &check_database_migrations/0},
      {"CER Integration", &check_cer_integration/0}
    ]

    results = Enum.map(gates, fn {name, check_fn} ->
      Mix.shell().info("🔍 Checking: #{name}")

      try do
        case check_fn.() do
          :ok -> {name, :passed}
          {:error, reason} -> {name, {:failed, reason}}
        end
      rescue
        e -> {name, {:failed, inspect(e)}}
      end
    end)

    # Report results
    passed = Enum.count(results, fn {_, result} -> result == :passed end)
    total = length(results)

    if passed == total do
      Mix.shell().info("✅ All #{total} quality gates passed!")

      if opts[:report] do
        generate_report(results)
      end

      Mix.shell().info("🚀 Deployment ready!")
    else
      failed = total - passed
      Mix.shell().error("❌ #{failed}/#{total} quality gates failed!")

      Enum.each(results, fn
        {name, :passed} -> Mix.shell().info("  ✅ #{name}")
        {name, {:failed, reason}} -> Mix.shell().error("  ❌ #{name}: #{reason}")
      end)

      if opts[:strict] do
        Mix.raise("Quality gates failed - deployment blocked")
      end
    end
  end

  defp check_compilation do
    case Mix.Task.run("compile", ["--warnings-as-errors", "--force"]) do
      [] -> :ok
      _ -> {:error, "Compilation warnings detected"}
    end
  end

  defp check_credo do
    case Mix.Task.run("credo", ["--strict"]) do
      [] -> :ok
      _ -> {:error, "Credo violations detected"}
    end
  end

  defp check_quality_gates do
    case Mix.Task.run("quality.gates") do
      [] -> :ok
      _ -> {:error, "Quality gate violations detected"}
    end
  end

  defp check_unit_tests do
    case Mix.Task.run("test", ["--warnings-as-errors"]) do
      [] -> :ok
      _ -> {:error, "Unit tests failed"}
    end
  end

  defp check_database_migrations do
    try do
      Mix.Task.run("ecto.migrate")
      :ok
    rescue
      _ -> {:error, "Database migration issues"}
    end
  end

  defp check_cer_integration do
    if File.exists?("test/integration/cer_deployment_test.exs") do
      case Mix.Task.run("test", ["test/integration/cer_deployment_test.exs"]) do
        [] -> :ok
        _ -> {:error, "CER integration tests failed"}
      end
    else
      :ok
    end
  end

  defp generate_report(results) do
    timestamp = DateTime.utc_now() |> DateTime.to_string()

    report = """
    # Deployment Quality Report

    **Generated:** #{timestamp}

    ## Quality Gate Results

    #{Enum.map_join(results, "\n", fn
      {name, :passed} -> "- ✅ #{name}: PASSED"
      {name, {:failed, reason}} -> "- ❌ #{name}: FAILED - #{reason}"
    end)}

    ## Summary

    Total Gates: #{length(results)}
    Passed: #{Enum.count(results, fn {_, r} -> r == :passed end)}
    Failed: #{Enum.count(results, fn {_, r} -> match?({:failed, _}, r) end)}
    """

    File.write!("quality_report.md", report)
    Mix.shell().info("📊 Quality report saved to quality_report.md")
  end
end
