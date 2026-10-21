defmodule Mix.Tasks.Dx.Quick do
  @moduledoc """
  Ultra-fast 5-second developer experience health check.

  Performs rapid validation of critical platform components without
  running slow operations like Dialyzer or full test suite.

  ## Usage

      mix dx.quick           # Full quick check
      mix dx.quick --silent  # Exit code only (for CI)
      mix dx.quick --json    # JSON output

  ## Checks Performed

  1. Compilation status (warnings count), from `mix compile.strict` (#2141).
     It compiles the umbrella in a child process, so it has its own 300 s
     budget instead of the 5 s of the other checks.
  2. Credo critical issues
  3. Git status (uncommitted changes)
  4. Application boot check
  5. Key dependencies availability
  6. AIAD index integrity

  ## Exit Codes

  - 0: All checks passed
  - 1: Warnings present but no errors
  - 2: Critical issues found
  """

  use Mix.Task

  alias PrismaticCore.Utils.CompileStrict

  @shortdoc "Ultra-fast 5-second platform health check"

  @switches [
    silent: :boolean,
    json: :boolean,
    verbose: :boolean
  ]

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches)

    start_time = System.monotonic_time(:millisecond)

    results = run_quick_checks(opts)

    end_time = System.monotonic_time(:millisecond)
    duration_ms = end_time - start_time

    output_results(results, duration_ms, opts)
  end

  # The compilation check runs a full `mix compile.strict` in a child process
  # (#2141); on a warm umbrella that alone takes longer than the 5 s budget of
  # the other checks, so it gets its own.
  @compilation_budget_ms 300_000

  defp run_quick_checks(opts) do
    checks = [
      {:compilation, &check_compilation/1, @compilation_budget_ms},
      {:credo_critical, &check_credo_critical/1},
      {:git_status, &check_git_status/1},
      {:deps_compiled, &check_deps_compiled/1},
      {:aiad_index, &check_aiad_index/1},
      {:beam_files, &check_beam_files/1}
    ]

    run_checks(checks, opts, 5_000)
  end

  @typedoc "A named check, optionally with its own budget in ms."
  @type check ::
          {atom(), (keyword() -> term())} | {atom(), (keyword() -> term()), pos_integer()}

  @doc """
  Runs `checks` concurrently and returns a map of check name to result.

  Each check has `default_timeout` ms unless it names its own budget as a third
  element, counted from the moment all checks start. A check still running at
  its deadline is killed and reported under its own name as
  `{:error, %{reason: :timeout}}`; the task reports instead of crashing. Before
  this, one `Task.async_stream/3` budget with the default `on_timeout: :exit`
  exited the caller on the first timeout, and the `{:exit, :timeout}` clause
  could never match. Killing a check that runs `System.cmd/3` does not stop
  the OS process it started.
  """
  @spec run_checks([check()], keyword(), pos_integer()) :: %{atom() => term()}
  def run_checks(checks, opts, default_timeout) do
    started = System.monotonic_time(:millisecond)

    checks
    |> Enum.map(fn check ->
      {name, check_fn, budget} = with_budget(check, default_timeout)
      {name, started + budget, Task.async(fn -> check_fn.(opts) end)}
    end)
    |> Map.new(fn {name, deadline, task} ->
      remaining = max(deadline - System.monotonic_time(:millisecond), 0)

      case Task.yield(task, remaining) || Task.shutdown(task, :brutal_kill) do
        {:ok, result} -> {name, result}
        _timed_out -> {name, {:error, %{reason: :timeout}}}
      end
    end)
  end

  defp with_budget({name, check_fn}, default), do: {name, check_fn, default}
  defp with_budget({_name, _check_fn, _budget} = check, _default), do: check

  defp check_compilation(_opts), do: compilation_check()

  @doc """
  The compilation check, read from `mix compile.strict` (#2141).

  The root `mix compile --force --warnings-as-errors` this replaced exited 0
  with an umbrella app's warning (#2070), so the check reported `:clean`.
  Warnings are `:warn`, compile errors and unread runs are `:error`; an unread
  run is never clean. `run_opts` go to `PrismaticCore.Utils.CompileStrict.run/1`
  (tests inject `:runner`).
  """
  @spec compilation_check(keyword()) :: {:ok | :warn | :error, map()}
  def compilation_check(run_opts \\ []) do
    case CompileStrict.run(run_opts) do
      {:clean, _apps} ->
        {:ok, %{warnings: 0, status: :clean}}

      {:violations, %{errors: 0, warnings: warnings}} ->
        {:warn, %{warnings: warnings, status: :warnings}}

      {:violations, %{errors: errors, warnings: warnings}} ->
        {:error, %{reason: :compilation_failed, errors: errors, warnings: warnings}}

      {:unread, detail} ->
        {:error, %{reason: :compilation_unread, detail: detail}}
    end
  end

  defp check_credo_critical(_opts) do
    case System.cmd(
           "mix",
           ["credo", "--strict", "--format", "oneline", "--only", "warning,error"],
           stderr_to_stdout: true
         ) do
      {_output, 0} ->
        {:ok, %{issues: 0, status: :clean}}

      {output, _code} ->
        issue_count =
          output
          |> String.split("\n")
          |> Enum.count(&String.match?(&1, ~r/^\[.\]/))

        if issue_count > 0 do
          {:warn, %{issues: issue_count, status: :issues}}
        else
          {:ok, %{issues: 0, status: :clean}}
        end
    end
  rescue
    _ -> {:skip, %{reason: :credo_not_available}}
  end

  defp check_git_status(_opts) do
    case System.cmd("git", ["status", "--porcelain"]) do
      {"", 0} ->
        {:ok, %{clean: true, changes: 0}}

      {output, 0} ->
        changes = output |> String.split("\n") |> Enum.reject(&(&1 == "")) |> length()
        {:info, %{clean: false, changes: changes}}

      _ ->
        {:skip, %{reason: :not_git_repo}}
    end
  rescue
    _ -> {:skip, %{reason: :git_not_available}}
  end

  defp check_deps_compiled(_opts) do
    build_path = Path.join([File.cwd!(), "_build", "dev", "lib"])

    if File.dir?(build_path) do
      dep_count =
        build_path
        |> File.ls!()
        |> length()

      {:ok, %{deps: dep_count, status: :compiled}}
    else
      {:warn, %{deps: 0, status: :not_compiled}}
    end
  rescue
    _ -> {:error, %{reason: :check_failed}}
  end

  defp check_aiad_index(_opts) do
    index_path = Path.join([File.cwd!(), ".aiad", "cross-references.json"])

    cond do
      not File.exists?(index_path) ->
        {:warn, %{status: :missing}}

      true ->
        case File.stat(index_path) do
          {:ok, %{mtime: mtime}} ->
            age_hours = div(System.os_time(:second) - to_unix(mtime), 3600)

            if age_hours > 24 do
              {:warn, %{status: :stale, age_hours: age_hours}}
            else
              {:ok, %{status: :fresh, age_hours: age_hours}}
            end

          _ ->
            {:error, %{status: :unreadable}}
        end
    end
  rescue
    _ -> {:skip, %{reason: :check_failed}}
  end

  defp check_beam_files(_opts) do
    ebin_path = Path.join([File.cwd!(), "_build", "dev", "lib", "prismatic", "ebin"])

    if File.dir?(ebin_path) do
      beam_count =
        ebin_path
        |> File.ls!()
        |> Enum.count(&String.ends_with?(&1, ".beam"))

      {:ok, %{beams: beam_count, status: :available}}
    else
      {:warn, %{beams: 0, status: :not_compiled}}
    end
  rescue
    _ -> {:error, %{reason: :check_failed}}
  end

  defp to_unix({{y, m, d}, {h, min, s}}) do
    NaiveDateTime.new!(y, m, d, h, min, s)
    |> DateTime.from_naive!("Etc/UTC")
    |> DateTime.to_unix()
  end

  defp output_results(results, duration_ms, opts) do
    if Map.get(opts, :json) do
      output_json(results, duration_ms)
    else
      output_human(results, duration_ms, opts)
    end

    determine_exit_code(results)
  end

  defp output_json(results, duration_ms) do
    json =
      %{
        results: results,
        duration_ms: duration_ms,
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
      }
      |> Jason.encode!(pretty: true)

    IO.puts(json)
  end

  defp output_human(results, duration_ms, opts) do
    unless Map.get(opts, :silent) do
      IO.puts("")
      IO.puts("\e[1;36m⚡ DX QUICK CHECK\e[0m (#{duration_ms}ms)")
      IO.puts("\e[90m━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\e[0m")
      IO.puts("")

      results
      |> Enum.sort_by(fn {name, _} -> name end)
      |> Enum.each(fn {name, result} ->
        {icon, color} = status_display(result)
        name_str = name |> to_string() |> String.replace("_", " ") |> String.capitalize()
        detail = format_detail(result)
        IO.puts("  #{icon} \e[#{color}m#{name_str}\e[0m #{detail}")
      end)

      IO.puts("")
      IO.puts("\e[90m━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\e[0m")

      summary = summarize_results(results)
      IO.puts("  #{summary}")
      IO.puts("")
    end
  end

  defp status_display({:ok, _}), do: {"✅", "32"}
  defp status_display({:info, _}), do: {"ℹ️ ", "34"}
  defp status_display({:warn, _}), do: {"⚠️ ", "33"}
  defp status_display({:error, _}), do: {"❌", "31"}
  defp status_display({:skip, _}), do: {"⏭️ ", "90"}
  defp status_display(_), do: {"❓", "90"}

  defp format_detail({_, data}) when is_map(data) do
    data
    |> Enum.reject(fn {k, _} -> k in [:status, :reason] end)
    |> Enum.map(fn {k, v} -> "#{k}: #{v}" end)
    |> Enum.join(", ")
    |> case do
      "" -> ""
      s -> "\e[90m(#{s})\e[0m"
    end
  end

  defp format_detail(_), do: ""

  defp summarize_results(results) do
    {oks, warns, errors} =
      Enum.reduce(results, {0, 0, 0}, fn
        {_, {:ok, _}}, {o, w, e} -> {o + 1, w, e}
        {_, {:info, _}}, {o, w, e} -> {o + 1, w, e}
        {_, {:warn, _}}, {o, w, e} -> {o, w + 1, e}
        {_, {:error, _}}, {o, w, e} -> {o, w, e + 1}
        _, acc -> acc
      end)

    cond do
      errors > 0 -> "\e[31m❌ #{errors} errors, #{warns} warnings\e[0m"
      warns > 0 -> "\e[33m⚠️  #{warns} warnings, #{oks} passed\e[0m"
      true -> "\e[32m✅ All #{oks} checks passed\e[0m"
    end
  end

  defp determine_exit_code(results) do
    has_errors = Enum.any?(results, fn {_, {status, _}} -> status == :error end)
    has_warns = Enum.any?(results, fn {_, {status, _}} -> status == :warn end)

    cond do
      has_errors -> System.halt(2)
      has_warns -> System.halt(1)
      true -> :ok
    end
  end
end
