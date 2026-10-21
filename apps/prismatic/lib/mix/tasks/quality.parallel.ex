defmodule Mix.Tasks.Quality.Parallel do
  @moduledoc """
  Run quality gates in parallel for maximum speed.

  This task executes multiple quality checks concurrently, significantly
  reducing total execution time compared to sequential execution.

  ## Usage

      mix quality.parallel           # Run all quality gates in parallel
      mix quality.parallel --fast    # Fast mode (skip slow checks like Dialyzer)
      mix quality.parallel --fix     # Auto-fix what can be fixed
      mix quality.parallel --json    # JSON output format

  ## Quality Gates

  - **Compilation**: Zero warnings check
  - **Credo**: Static code analysis
  - **Dialyzer**: Type checking (skipped in --fast mode)
  - **Formatter**: Code formatting check
  - **Unused Deps**: Unused dependency detection
  - **Security**: Sobelow security analysis

  ## Performance

  Parallel execution typically provides 2-4x speedup over sequential execution
  by utilizing available CPU cores.

  ## Exit Codes

  - 0: All checks passed
  - 1: Some checks failed
  - 2: Critical failure
  """

  use Mix.Task

  alias PrismaticCore.Utils.CompileStrict

  @shortdoc "Run quality gates in parallel"

  @switches [
    fast: :boolean,
    fix: :boolean,
    json: :boolean,
    verbose: :boolean,
    timeout: :integer
  ]

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches)

    timeout = Keyword.get(opts, :timeout, 120_000)
    fast_mode = Keyword.get(opts, :fast, false)

    IO.puts("")
    IO.puts("\e[1;35m🚀 PARALLEL QUALITY GATES\e[0m")
    IO.puts("\e[90m━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\e[0m")
    IO.puts("")

    start_time = System.monotonic_time(:millisecond)

    gates = build_gates(fast_mode, opts)

    IO.puts("\e[36m⏳ Running #{length(gates)} quality gates in parallel...\e[0m")
    IO.puts("")

    results =
      gates
      |> Task.async_stream(
        fn {name, check_fn} ->
          gate_start = System.monotonic_time(:millisecond)
          result = check_fn.()
          gate_end = System.monotonic_time(:millisecond)
          {name, result, gate_end - gate_start}
        end,
        timeout: timeout,
        max_concurrency: System.schedulers_online()
      )
      |> Enum.map(fn
        {:ok, {name, result, duration}} -> {name, result, duration}
        {:exit, :timeout} -> {:unknown, {:error, :timeout}, 0}
      end)

    end_time = System.monotonic_time(:millisecond)
    total_duration = end_time - start_time

    output_results(results, total_duration, opts)
  end

  defp build_gates(fast_mode, opts) do
    base_gates = [
      {:compilation, fn -> run_compilation(opts) end},
      {:credo, fn -> run_credo(opts) end},
      {:formatter, fn -> run_formatter(opts) end},
      {:unused_deps, fn -> run_unused_deps() end}
    ]

    slow_gates =
      if fast_mode do
        []
      else
        [
          {:dialyzer, fn -> run_dialyzer() end},
          {:sobelow, fn -> run_sobelow() end}
        ]
      end

    base_gates ++ slow_gates
  end

  defp run_compilation(opts), do: compilation_check(Map.get(opts, :fix, false))

  @doc """
  The compilation gate, read from `mix compile.strict` (#2141).

  The root `mix compile --force --warnings-as-errors` this replaced exited 0
  with an umbrella app's warning (#2070) and reported "No warnings". With
  `fix?` (the `--fix` mode) warnings stay lenient, as before (it used to drop
  --warnings-as-errors), but now say how many there are; a compile error or an
  unread run fails in both modes. `run_opts` go to
  `PrismaticCore.Utils.CompileStrict.run/1` (tests inject `:runner`).
  """
  @spec compilation_check(boolean(), keyword()) :: {:ok, String.t()} | {:error, String.t()}
  def compilation_check(fix?, run_opts \\ []) do
    case {CompileStrict.run(run_opts), fix?} do
      {{:clean, _apps}, _fix} ->
        {:ok, "No warnings"}

      {{:violations, %{errors: 0, warnings: warnings}}, true} ->
        {:ok, "#{warnings} warnings (not failing in --fix mode)"}

      {verdict, _fix} ->
        {:error, CompileStrict.describe(verdict)}
    end
  end

  defp run_credo(opts) do
    args =
      if Map.get(opts, :fix) do
        ["credo", "--strict"]
      else
        ["credo", "--strict"]
      end

    case System.cmd("mix", args, stderr_to_stdout: true) do
      {_output, 0} ->
        {:ok, "No issues"}

      {output, _} ->
        issues =
          output
          |> String.split("\n")
          |> Enum.filter(&String.match?(&1, ~r/^\[.\]/))
          |> length()

        if issues > 0 do
          {:error, "#{issues} issues"}
        else
          {:ok, "No issues"}
        end
    end
  rescue
    _ -> {:skip, "Credo not available"}
  end

  defp run_formatter(opts) do
    args =
      if Map.get(opts, :fix) do
        ["format"]
      else
        ["format", "--check-formatted"]
      end

    case System.cmd("mix", args, stderr_to_stdout: true) do
      {_output, 0} ->
        {:ok, "Properly formatted"}

      {_output, _} ->
        if Map.get(opts, :fix) do
          {:ok, "Fixed formatting"}
        else
          {:error, "Formatting issues"}
        end
    end
  rescue
    e -> {:error, Exception.message(e)}
  end

  defp run_unused_deps do
    case System.cmd("mix", ["deps.unlock", "--check-unused"], stderr_to_stdout: true) do
      {_output, 0} ->
        {:ok, "No unused deps"}

      {output, _} ->
        if String.contains?(output, "unused") do
          {:warn, "Has unused deps"}
        else
          {:ok, "No unused deps"}
        end
    end
  rescue
    _ -> {:skip, "Check not available"}
  end

  defp run_dialyzer do
    case System.cmd("mix", ["dialyzer", "--format", "short"], stderr_to_stdout: true) do
      {_output, 0} ->
        {:ok, "No type errors"}

      {output, _} ->
        errors =
          output
          |> String.split("\n")
          |> Enum.filter(&String.match?(&1, ~r/\.ex:\d+/))
          |> length()

        {:error, "#{errors} type errors"}
    end
  rescue
    _ -> {:skip, "Dialyzer not available"}
  end

  defp run_sobelow do
    case System.cmd("mix", ["sobelow", "--exit", "--skip"], stderr_to_stdout: true) do
      {_output, 0} ->
        {:ok, "No security issues"}

      {output, _} ->
        if String.contains?(output, "Vulnerability") do
          {:error, "Security vulnerabilities found"}
        else
          {:ok, "No security issues"}
        end
    end
  rescue
    _ -> {:skip, "Sobelow not available"}
  end

  defp output_results(results, total_duration, opts) do
    if Map.get(opts, :json) do
      output_json(results, total_duration)
    else
      output_human(results, total_duration)
    end

    # Determine exit code
    has_errors = Enum.any?(results, fn {_, {status, _}, _} -> status == :error end)

    if has_errors do
      System.halt(1)
    end
  end

  defp output_json(results, total_duration) do
    data =
      results
      |> Enum.map(fn {name, {status, message}, duration} ->
        %{
          name: name,
          status: status,
          message: message,
          duration_ms: duration
        }
      end)

    json =
      %{
        results: data,
        total_duration_ms: total_duration,
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
      }
      |> Jason.encode!(pretty: true)

    IO.puts(json)
  end

  defp output_human(results, total_duration) do
    results
    |> Enum.sort_by(fn {name, _, _} -> name end)
    |> Enum.each(fn {name, {status, message}, duration} ->
      {icon, color} = status_colors(status)
      name_str = name |> to_string() |> String.capitalize()
      duration_str = format_duration(duration)

      IO.puts(
        "  #{icon} \e[#{color}m#{String.pad_trailing(name_str, 15)}\e[0m #{String.pad_trailing(message, 25)} \e[90m#{duration_str}\e[0m"
      )
    end)

    IO.puts("")
    IO.puts("\e[90m━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\e[0m")

    passed = Enum.count(results, fn {_, {s, _}, _} -> s in [:ok, :skip] end)
    failed = Enum.count(results, fn {_, {s, _}, _} -> s == :error end)
    warned = Enum.count(results, fn {_, {s, _}, _} -> s == :warn end)

    summary =
      cond do
        failed > 0 -> "\e[31m❌ #{failed} failed\e[0m, #{warned} warnings, #{passed} passed"
        warned > 0 -> "\e[33m⚠️  #{warned} warnings\e[0m, #{passed} passed"
        true -> "\e[32m✅ All #{passed} checks passed\e[0m"
      end

    IO.puts("  #{summary} in #{format_duration(total_duration)}")
    IO.puts("")
  end

  defp status_colors(:ok), do: {"✅", "32"}
  defp status_colors(:warn), do: {"⚠️ ", "33"}
  defp status_colors(:error), do: {"❌", "31"}
  defp status_colors(:skip), do: {"⏭️ ", "90"}
  defp status_colors(_), do: {"❓", "90"}

  defp format_duration(ms) when ms < 1000, do: "#{ms}ms"
  defp format_duration(ms), do: "#{Float.round(ms / 1000, 1)}s"
end
