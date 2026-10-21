defmodule Mix.Tasks.Systematic.Integrate do
  @moduledoc """
  Automated integration verification for systematic campaign squads.

  ## Revolutionary Feature

  Automates Wave 3-style frequent integration with compilation verification after
  each squad deployment, preventing integration issues and maintaining zero NEW errors.

  ## Usage

      # Basic integration check
      mix systematic.integrate

      # Integration check with Credo
      mix systematic.integrate --check-credo

      # Integration check for specific squad
      mix systematic.integrate --squad=alpha --wave=4

      # Integration with modified files tracking
      mix systematic.integrate --files="file1.exs,file2.exs"

  ## Features

  - ✅ Compilation verification in all 3 environments (dev/test/prod)
  - ✅ Zero warnings enforcement (`mix compile.strict`, #2141)
  - ✅ Optional Credo strict mode on modified files
  - ✅ Squad/wave context for clear reporting
  - ✅ Detailed error reporting with file context
  - ✅ Exit codes for CI/CD integration

  ## Exit Codes

  - 0: All integration checks passed
  - 1: Compilation failed
  - 2: Credo violations found
  - 3: Both compilation and Credo failed

  ## Examples

      # After Alpha Squad deployment
      mix systematic.integrate --squad=alpha --wave=4 --check-credo

      # Quick integration check
      mix systematic.integrate

      # Integration with specific files
      mix systematic.integrate --files="coordinator_test.exs" --check-credo
  """

  use Mix.Task

  alias PrismaticCore.Utils.CompileStrict

  require Logger

  @shortdoc "Automated integration verification for systematic campaigns"

  @requirements ["app.config"]

  @impl Mix.Task
  def run(args) do
    {opts, _rest} =
      OptionParser.parse!(args,
        strict: [
          squad: :string,
          wave: :string,
          check_credo: :boolean,
          files: :string,
          skip_clean: :boolean
        ]
      )

    # Display header
    display_header(opts)

    start_time = System.monotonic_time(:millisecond)

    # Step 1: Clean build (unless skipped)
    unless Map.get(opts, :skip_clean) do
      clean_result = clean_build()

      if clean_result != :ok do
        exit_with_error(1, "Build clean failed")
      end
    end

    # Step 2: Compilation verification in all environments
    compilation_results = verify_compilation()

    compilation_failed = Enum.any?(compilation_results, fn {_env, result} -> result != :ok end)

    # Step 3: Optional Credo check
    credo_result =
      if Map.get(opts, :check_credo) do
        files = parse_modified_files(Map.get(opts, :files))
        verify_credo(files)
      else
        {:skipped, []}
      end

    credo_failed = credo_result != :ok and credo_result != {:skipped, []}

    # Calculate duration
    end_time = System.monotonic_time(:millisecond)
    duration_ms = end_time - start_time

    # Display summary
    display_summary(opts, compilation_results, credo_result, duration_ms)

    # Determine exit code
    exit_code =
      cond do
        compilation_failed and credo_failed -> 3
        compilation_failed -> 1
        credo_failed -> 2
        true -> 0
      end

    if exit_code == 0 do
      Mix.shell().info("")

      Mix.shell().info(
        "✅ INTEGRATION SUCCESSFUL - #{format_squad_context(opts)} ready for commit"
      )

      Mix.shell().info("")
    else
      Mix.shell().info("")
      Mix.shell().info("❌ INTEGRATION FAILED - Fix errors before proceeding")
      Mix.shell().info("")
      System.halt(exit_code)
    end

    {:ok, exit_code}
  end

  # Display header with squad/wave context
  defp display_header(opts) do
    Mix.shell().info("")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("🏹 ARCHER SUPREME SYSTEMATIC INTEGRATION")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")

    if Map.get(opts, :squad) || Map.get(opts, :wave) do
      squad = Map.get(opts, :squad) || "Unknown"
      wave = Map.get(opts, :wave) || "X"
      Mix.shell().info("Squad: #{squad}")
      Mix.shell().info("Wave: #{wave}")

      if Map.get(opts, :files) do
        file_count = Map.get(opts, :files) |> String.split(",", trim: true) |> length()
        Mix.shell().info("Modified Files: #{file_count}")
      end

      Mix.shell().info("")
    end
  end

  # Clean build artifacts
  defp clean_build do
    Mix.shell().info("🧹 Cleaning build artifacts...")

    case System.cmd("mix", ["clean"], stderr_to_stdout: true) do
      {_output, 0} ->
        Mix.shell().info("   ✅ Build cleaned")
        :ok

      {output, _code} ->
        Mix.shell().info("   ❌ Clean failed:")
        Mix.shell().info(output)
        :error
    end
  end

  # Verify compilation in all environments
  defp verify_compilation do
    environments = [:dev, :test, :prod]

    Mix.shell().info("")
    Mix.shell().info("📦 Compiling in all environments...")
    Mix.shell().info("")

    Enum.map(environments, fn env ->
      {env, compile_environment(env)}
    end)
  end

  @doc """
  Compiles `env` through `mix compile.strict` (#2141): `:ok` for a clean
  umbrella, otherwise `{:error, description}` after printing the first listed
  diagnostics or why no verdict was read.

  The root `mix compile --warnings-as-errors --force` this replaced exited 0
  with an umbrella app's warning (#2070), so the integration reported "PASSED
  (0 warnings)". The child gets `MIX_ENV` directly instead of through
  `System.put_env/2`, so this VM's environment is left alone. `run_opts` go to
  `PrismaticCore.Utils.CompileStrict.run/1` (tests inject `:runner`); `:env` is
  always `env`.
  """
  @spec compile_environment(atom(), keyword()) :: :ok | {:error, String.t()}
  def compile_environment(env, run_opts \\ []) do
    Mix.shell().info("   Compiling (#{env})...")

    case CompileStrict.run(Keyword.put(run_opts, :env, env)) do
      {:clean, _apps} ->
        Mix.shell().info("   ✅ Compilation (#{env}): PASSED (0 warnings)")
        :ok

      verdict ->
        Mix.shell().info("   ❌ Compilation (#{env}): FAILED")
        display_compilation_errors(verdict)
        {:error, CompileStrict.describe(verdict)}
    end
  end

  # Display the first listed diagnostics, or why no verdict was read
  defp display_compilation_errors(verdict) do
    lines =
      case verdict do
        {:violations, %{lines: lines}} -> [CompileStrict.describe(verdict) | lines]
        _unread -> [CompileStrict.describe(verdict)]
      end

    lines
    |> Enum.take(10)
    |> Enum.each(fn line ->
      Mix.shell().info("      #{line}")
    end)

    Mix.shell().info("")
  end

  # Verify Credo on modified files
  defp verify_credo(files) do
    Mix.shell().info("")
    Mix.shell().info("🔍 Running Credo strict mode...")

    if Enum.empty?(files) do
      Mix.shell().info("   ⚠️  No files specified, checking all modified files")

      # Run Credo on all files
      run_credo_all()
    else
      Mix.shell().info("   Checking #{length(files)} files...")

      # Run Credo on specific files
      run_credo_files(files)
    end
  end

  # Run Credo on all files
  defp run_credo_all do
    case System.cmd("mix", ["credo", "--strict"], stderr_to_stdout: true) do
      {_output, 0} ->
        Mix.shell().info("   ✅ Credo Strict: PASSED (0 violations)")
        :ok

      {output, _code} ->
        Mix.shell().info("   ❌ Credo Strict: FAILED")
        display_credo_violations(output)
        {:error, output}
    end
  end

  # Run Credo on specific files
  defp run_credo_files(files) do
    results =
      Enum.map(files, fn file ->
        case System.cmd("mix", ["credo", file, "--strict"], stderr_to_stdout: true) do
          {_output, 0} ->
            {file, :ok}

          {output, _code} ->
            {file, {:error, output}}
        end
      end)

    failed = Enum.filter(results, fn {_file, result} -> result != :ok end)

    if Enum.empty?(failed) do
      Mix.shell().info("   ✅ Credo Strict: PASSED (0 violations in #{length(files)} files)")
      :ok
    else
      Mix.shell().info("   ❌ Credo Strict: FAILED (#{length(failed)} files with violations)")

      Enum.each(failed, fn {file, {:error, output}} ->
        Mix.shell().info("      File: #{file}")
        display_credo_violations(output)
      end)

      {:error, failed}
    end
  end

  # Display Credo violations
  defp display_credo_violations(output) do
    # Extract violation lines
    output
    |> String.split("\n")
    |> Enum.filter(fn line ->
      String.contains?(line, "[W]") or
        String.contains?(line, "[R]") or String.contains?(line, "[F]")
    end)
    |> Enum.take(10)
    |> Enum.each(fn line ->
      Mix.shell().info("      #{line}")
    end)

    Mix.shell().info("")
  end

  # Parse modified files from option
  defp parse_modified_files(nil), do: []

  defp parse_modified_files(files_str) do
    files_str
    |> String.split(",", trim: true)
    |> Enum.map(&String.trim/1)
  end

  # Format squad context
  defp format_squad_context(opts) do
    squad = Map.get(opts, :squad)
    wave = Map.get(opts, :wave)

    cond do
      squad && wave ->
        "Squad #{squad} (Wave #{wave})"

      squad ->
        "Squad #{squad}"

      wave ->
        "Wave #{wave}"

      true ->
        "Integration"
    end
  end

  # Display summary
  defp display_summary(opts, compilation_results, credo_result, duration_ms) do
    Mix.shell().info("")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("📊 Integration Summary")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")

    # Compilation results
    Enum.each(compilation_results, fn {env, result} ->
      status = if result == :ok, do: "✅ PASSED", else: "❌ FAILED"
      Mix.shell().info("Compilation (#{env}): #{status}")
    end)

    # Credo result
    case credo_result do
      :ok ->
        Mix.shell().info("Credo Strict: ✅ PASSED (0 violations)")

      {:skipped, _} ->
        Mix.shell().info("Credo Strict: ⏭️  SKIPPED (use --check-credo to enable)")

      {:error, _} ->
        Mix.shell().info("Credo Strict: ❌ FAILED (violations found)")
    end

    Mix.shell().info("")
    Mix.shell().info("Duration: #{duration_ms}ms")

    if Map.get(opts, :squad) || Map.get(opts, :wave) do
      Mix.shell().info("Context: #{format_squad_context(opts)}")
    end

    Mix.shell().info("")
  end

  # Exit with error code
  defp exit_with_error(code, message) do
    Mix.shell().info("")
    Mix.shell().info("❌ #{message}")
    Mix.shell().info("")
    System.halt(code)
  end
end
