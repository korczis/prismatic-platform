defmodule Mix.Tasks.Quality.GatesFast do
  @moduledoc """
  FAST QUALITY GATES CHECK (NO MERCY ENFORCEMENT)

  Runs the four critical checks concurrently inside one time budget and
  reports a single verdict. Called by `.githooks/pre-push`.

  ## Budget

  - Default budget: 30 seconds (`--timeout <ms>` overrides it)
  - Each check gets the budget minus a 2 second margin (at least 1 second),
    because the checks share the wall clock rather than dividing it

  ## Usage

      mix quality.gates_fast                   # human-readable report
      mix quality.gates_fast --json            # JSON report
      mix quality.gates_fast --count-only      # one line: a count, or `no_verdict`
      mix quality.gates_fast --timeout 60000   # larger budget

  ## Critical Checks (P0)

  1. Memory Safety - String.to_atom violations
  2. Compilation - Zero warnings enforcement
  3. Regression Prevention - Critical patterns only
  4. Forbidden Patterns - Mocks, stubs, placeholders

  ## Verdict and exit codes

  A check that finished reports a violation count. A check that ran out of
  budget reports `{:error, "timeout"}` and has NO verdict: it is not counted as
  a violation, and the run is not reported as a pass either (#2048). Any other
  error (a crashed check, an unexpected result, a compile that exited non-zero
  without a counted warning) counts as a failure, so a gate that broke keeps
  blocking. The checks run in unlinked supervised tasks, so a crashing check is
  reported as `ERROR (check crashed: ...)` instead of taking the VM down.

  | exit | meaning |
  |------|---------|
  | 0    | every check finished with 0 violations, within budget |
  | 1    | violations found, or a check crashed |
  | 2    | every check passed, but the run exceeded its budget |
  | 3    | no violations and no crash, but at least one check timed out: no verdict |

  `no_verdict` takes precedence over the budget overrun (exit 3, not 2): a run
  that did not finish its checks has nothing to say about their speed.

  ## Authority

  **NO MERCY, NO DOUBTS** - Critical violations block commits immediately.
  """

  use Mix.Task

  @shortdoc "Fast quality gates check (critical checks, 30s budget)"

  # Performance target (30 seconds - 15K+ files need more than 10s)
  @target_time 30_000

  # Taken off the budget for the checks' shared Task.yield_many/2 bound, so the
  # timed-out checks are shut down and the report printed within the budget.
  @await_margin_ms 2_000

  # Critical checks that must pass
  @critical_checks [
    :memory_safety,
    :compilation,
    :regression_prevention,
    :forbidden_patterns
  ]

  @typedoc "Overall verdict of one run."
  @type verdict :: :passed | :failed | :no_verdict

  @typedoc "What `summarize/2` derives from the per-check results."
  @type summary :: %{
          violations: non_neg_integer(),
          timed_out: non_neg_integer(),
          crashed: non_neg_integer(),
          verdict: verdict()
        }

  @doc "Run critical quality gates (memory safety, compilation, regression, forbidden patterns); halts 1, 2 or 3 per the moduledoc."
  @impl Mix.Task
  @spec run(OptionParser.argv()) :: :ok | no_return
  def run(args) do
    %{timeout: timeout, count_only: count_only, json: json_output} = parse_args(args)
    start_time = System.monotonic_time(:millisecond)

    human_output = not (json_output or count_only)

    if human_output do
      print_header(timeout)
    end

    # Execute critical checks in parallel
    results = execute_fast_checks(timeout)

    summary = summarize(results)
    execution_time = System.monotonic_time(:millisecond) - start_time

    # Output results
    cond do
      count_only ->
        IO.puts(count_only_output(summary))

      json_output ->
        output_json(results, summary, execution_time, timeout)

      true ->
        print_results(results, summary, execution_time, timeout)
    end

    # Check performance target
    check_performance_target(execution_time, timeout)

    # Exit with error code for CI
    case exit_code(summary, execution_time, timeout) do
      0 ->
        if human_output, do: Mix.shell().info("✅ ALL CRITICAL CHECKS PASSED")
        :ok

      1 ->
        if human_output, do: Mix.shell().error("❌ CRITICAL QUALITY VIOLATIONS DETECTED")
        System.halt(1)

      2 ->
        if human_output, do: Mix.shell().error("❌ PERFORMANCE TARGET EXCEEDED")
        System.halt(2)

      3 ->
        if human_output do
          Mix.shell().error(
            "⚠️  NO VERDICT: #{summary.timed_out} check(s) did not complete within the budget"
          )
        end

        System.halt(3)
    end
  end

  @doc """
  Parses the command line into the options `run/1` acts on.

  Unknown switches are ignored, as `OptionParser.parse/2` in strict mode does.
  `--timeout` defaults to the 30 second budget.
  """
  @spec parse_args(OptionParser.argv()) :: %{
          timeout: integer(),
          count_only: boolean(),
          json: boolean()
        }
  def parse_args(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        strict: [
          fast: :boolean,
          critical: :boolean,
          count_only: :boolean,
          json: :boolean,
          timeout: :integer
        ]
      )

    %{
      timeout: Keyword.get(opts, :timeout, @target_time),
      count_only: Keyword.get(opts, :count_only, false),
      json: Keyword.get(opts, :json, false)
    }
  end

  # ============================================================================
  # Verdict
  # ============================================================================

  @doc """
  Reduces per-check results to one verdict (#2048).

  A timed-out check (`{:error, "timeout"}`) produced no verdict, so it is
  counted in `:timed_out`, never as a violation. Every other error, and any
  result that is not a non-negative integer count, is counted in `:crashed`:
  a broken check must keep failing the gate, not slide into "no verdict". A
  check missing from `results` counts as crashed for the same reason.

  Verdict rules, in order: `:failed` when there are violations or a crash;
  otherwise `:no_verdict` when a check timed out; otherwise `:passed`.
  """
  @spec summarize(%{atom() => term()}, [atom()]) :: summary()
  def summarize(results, names \\ @critical_checks) do
    counts =
      Enum.reduce(names, %{violations: 0, timed_out: 0, crashed: 0}, fn name, acc ->
        case Map.get(results, name, {:error, "not_run"}) do
          {:ok, count} when is_integer(count) and count >= 0 ->
            %{acc | violations: acc.violations + count}

          {:error, "timeout"} ->
            %{acc | timed_out: acc.timed_out + 1}

          _crashed_or_unexpected ->
            %{acc | crashed: acc.crashed + 1}
        end
      end)

    # Rules in order: a violation or a crash fails; otherwise a timeout means
    # no verdict; otherwise the run passed. A pipeline-level gate verdict, not
    # a business decision (Prismatic.DecisionPipeline does not apply).
    verdict =
      cond do
        counts.violations > 0 or counts.crashed > 0 -> :failed
        counts.timed_out > 0 -> :no_verdict
        true -> :passed
      end

    Map.put(counts, :verdict, verdict)
  end

  @doc """
  Process exit code for a summary. See the moduledoc table.

  `:no_verdict` is decided before the budget overrun, so a run whose checks
  timed out exits 3 even though it also took longer than the budget.
  """
  @spec exit_code(summary(), non_neg_integer(), pos_integer()) :: 0 | 1 | 2 | 3
  def exit_code(%{verdict: :failed}, _execution_time, _timeout), do: 1
  def exit_code(%{verdict: :no_verdict}, _execution_time, _timeout), do: 3

  def exit_code(%{verdict: :passed}, execution_time, timeout) when execution_time > timeout,
    do: 2

  def exit_code(%{verdict: :passed}, _execution_time, _timeout), do: 0

  @doc """
  The single line `--count-only` prints.

  A run without a verdict prints `no_verdict`, not `0`: a numeric zero would
  tell any reader of the count that the code is clean when nothing was
  measured. Crashed checks are added to the count, so a broken run never
  prints `0` either.
  """
  @spec count_only_output(summary()) :: String.t()
  def count_only_output(%{verdict: :no_verdict}), do: "no_verdict"

  def count_only_output(%{violations: violations, crashed: crashed}),
    do: Integer.to_string(violations + crashed)

  @doc """
  The summary line of the human-readable report.

  The count always follows an opening parenthesis. `.githooks/pre-push`
  recognises a real finding by the per-check form `: <N> violation(s)` with
  N > 0, and this line must never match that form, because it is a summary
  and not a finding.
  """
  @spec result_line(summary()) :: String.t()
  def result_line(%{verdict: :passed}), do: "✅ RESULT: PASSED (0 violations)"

  def result_line(%{verdict: :no_verdict, timed_out: timed_out}) do
    "⚠️  RESULT: NO VERDICT (0 violations; #{timed_out} of " <>
      "#{length(@critical_checks)} checks did not complete)"
  end

  def result_line(%{verdict: :failed} = summary) do
    details =
      [
        "#{summary.violations} violations",
        summary.crashed > 0 && "#{summary.crashed} check(s) crashed",
        summary.timed_out > 0 && "#{summary.timed_out} check(s) timed out"
      ]
      |> Enum.filter(&is_binary/1)
      |> Enum.join(", ")

    "❌ RESULT: FAILED (#{details})"
  end

  @doc """
  The `Performance:` line of the human-readable report.

  Speed is only reported for a run whose checks all finished. A check that
  timed out or crashed did not do its work, and the time it saved is not a
  win: before #2048 an all-timeout run printed "50% under target".
  """
  @spec performance_status(non_neg_integer(), pos_integer(), non_neg_integer()) :: String.t()
  def performance_status(_execution_time, _target, unverified) when unverified > 0,
    do: "n/a: #{unverified} check(s) did not complete"

  def performance_status(execution_time, target, _unverified) when execution_time <= target do
    pct_under = round((target - execution_time) / target * 100)
    "🚀 #{pct_under}% under target"
  end

  def performance_status(execution_time, target, _unverified) do
    pct_over = round((execution_time - target) / target * 100)
    "⚠️  #{pct_over}% over target"
  end

  # ============================================================================
  # Check Execution
  # ============================================================================

  defp execute_fast_checks(timeout) do
    @critical_checks
    |> Enum.map(fn check_name -> {check_name, fn -> execute_check(check_name) end} end)
    |> run_checks(timeout)
  end

  @doc """
  Runs `checks` (`{name, zero-arity fun}` pairs) concurrently and maps each
  name to its result.

  The checks run CONCURRENTLY, so they share the wall clock rather than
  dividing it: each gets `timeout` minus a 2 second margin, at least 1 second.
  `div(timeout, 2)` once capped every check at 15s of a 30s budget; all four
  then reported `ERROR (timeout)` and the run produced no verdict (#2048).

  Each check runs in a task started with `Task.Supervisor.async_nolink/2`. A
  linked `Task.async/1` check that raised or exited took the caller, and with
  it the whole Mix VM, down with it: `Task.yield/2` never returned
  `{:exit, reason}`, the run never reached `summarize/2`, and the hook saw only
  an `** (EXIT from ...)` trace. Unlinked, a crash comes back as
  `{:error, "check crashed: ..."}`, which `summarize/2` counts as a failure.

  `Task.yield_many/2` returns instead of exiting on timeout, so every task is
  accounted for and a slow check degrades to one `{:error, "timeout"}`.
  """
  @spec run_checks([{atom(), (-> term())}], integer()) :: %{atom() => term()}
  def run_checks(checks, timeout) do
    check_timeout = max(timeout - @await_margin_ms, 1_000)
    {:ok, supervisor} = Task.Supervisor.start_link()

    try do
      checks
      |> Enum.map(fn {check_name, fun} ->
        Task.Supervisor.async_nolink(supervisor, fn -> {check_name, fun.()} end)
      end)
      |> Task.yield_many(check_timeout)
      |> normalize_results(Enum.map(checks, &elem(&1, 0)))
    after
      Supervisor.stop(supervisor)
    end
  end

  @doc """
  Maps `Task.yield_many/2` output onto check names.

  Public so the unfinished and crashed branches can be tested directly, next
  to `run_checks/2`, which reaches them with real tasks.

  `Task.yield_many/2` preserves task order, so zipping against `names` keeps
  each verdict attached to its own check rather than silently shifting them.
  """
  @spec normalize_results([{Task.t(), {:ok, term()} | {:exit, term()} | nil}], [atom()]) ::
          %{atom() => term()}
  def normalize_results(yielded, names) do
    yielded
    |> Enum.zip(names)
    |> Enum.map(fn
      {{_task, {:ok, {check_name, result}}}, _expected} ->
        {check_name, result}

      {{task, nil}, check_name} ->
        Task.shutdown(task, :brutal_kill)
        {check_name, {:error, "timeout"}}

      {{_task, {:exit, reason}}, check_name} ->
        {check_name, {:error, "check crashed: #{crash_reason(reason)}"}}
    end)
    |> Map.new()
  end

  defp crash_reason({exception, stacktrace}) when is_exception(exception) and is_list(stacktrace),
    do: "#{inspect(exception.__struct__)}: #{Exception.message(exception)}"

  defp crash_reason(reason), do: inspect(reason, limit: 20, printable_limit: 200)

  defp execute_check(:memory_safety),
    do: mix_task_result(Mix.Task.run("quality.memory_safety", ["--count-only"]))

  defp execute_check(:compilation) do
    {output, status} =
      System.cmd(
        "mix",
        ["compile", "--warnings-as-errors", "--force"],
        stderr_to_stdout: true,
        # ZERO:PORT_ENV_OK - System.cmd/3, not Port.open: its :env takes
        # binaries and converts them itself (String.to_charlist/1).
        env: [{"MIX_ENV", Mix.env() |> to_string()}]
      )

    compilation_result(status, output)
  end

  defp execute_check(:regression_prevention),
    do:
      mix_task_result(Mix.Task.run("quality.regression_prevention", ["--mode", "critical_only"]))

  defp execute_check(:forbidden_patterns),
    do: mix_task_result(Mix.Task.run("quality.forbidden_patterns", ["--count-only"]))

  defp mix_task_result(:ok), do: {:ok, 0}
  defp mix_task_result({:error, count}), do: {:ok, count}
  defp mix_task_result(other), do: {:error, "Unexpected result: #{inspect(other)}"}

  @doc """
  Turns the exit status and output of `mix compile --warnings-as-errors
  --force` into the compilation check's result.

  - Counted warnings (see `real_warning?/2`): `{:ok, count}`.
  - Exit 0 and no counted warning: `{:ok, 0}`.
  - Non-zero exit with a compiler error line (`error:`, `** (...)`,
    `== Compilation error`): `{:error, ...}`, a crash. Before this, a hard
    compile error printed no `warning:` line, counted 0 warnings and was
    reported as `Compilation: 0 violations`.
  - Non-zero exit whose only cause is `--warnings-as-errors` tripping on
    exempted warnings (Elixir prints `Compilation failed due to warnings`):
    `{:ok, 0}`, the exemptions `real_warning?/2` documents.
  - Any other non-zero exit: `{:error, ...}`. An unexplained failure is never
    read as clean.
  """
  @spec compilation_result(integer(), String.t(), boolean()) ::
          {:ok, non_neg_integer()} | {:error, String.t()}
  def compilation_result(
        status,
        output,
        plug_crypto_available? \\ plug_crypto_secure_compare_available?()
      ) do
    lines = String.split(output, "\n")
    warnings = Enum.count(lines, &real_warning?(&1, plug_crypto_available?))

    cond do
      warnings > 0 ->
        {:ok, warnings}

      status == 0 ->
        {:ok, 0}

      error_line = Enum.find(lines, &compiler_error_line?/1) ->
        {:error, "compile exited #{status}: #{String.trim(error_line)}"}

      Enum.any?(lines, &String.contains?(&1, "Compilation failed due to warnings")) ->
        {:ok, 0}

      true ->
        {:error, "compile exited #{status} without a counted warning or error line"}
    end
  end

  defp compiler_error_line?(line) do
    Regex.match?(~r/^\s*(error:|\*\* \(|== Compilation error)/, line)
  end

  @doc """
  Returns `true` only for compiler warnings that should count as quality
  violations, filtering out three known umbrella false positives:

    * `KuzuNif` — optional native NIF that is absent in the standard test image.
    * `redefining module` — stale BEAM in the incremental / Docker-cache-mount
      build is re-loaded then recompiled. The pre-push hook and the Dockerfile
      both tolerate this; this gate stays consistent with them.
    * `Plug.Crypto.secure_compare/2` unresolvable — `mix compile --force` emits
      these across prismatic, prismatic_api, prismatic_perimeter_web and
      prismatic_visitor_intelligence, which makes this gate red on main itself and
      blocks every push from a clean worktree. (The original count of seven included
      the since-retired sparkline app; the current count has not been re-measured, so
      it is deliberately not restated here.)

      The module is fine: `Code.ensure_loaded?(Plug.Crypto)` and
      `function_exported?(Plug.Crypto, :secure_compare, 2)` are both true and
      `module_info(:exports)` lists it. Declaring `{:plug_crypto, "~> 2.0"}` in
      the calling apps does not silence it — verified three times, including
      compiling one app in isolation — so this is compiler visibility.

      The match is pinned to `secure_compare/2` specifically, so any other
      function on the module, and any other module, still counts. Text alone
      cannot separate the artefact from a genuine removal of `plug_crypto` —
      both emit this exact line — so the exemption additionally requires
      `plug_crypto_secure_compare_available?/0` to hold. The gate resolves the
      module itself at decision time and counts the warning whenever the
      function is not actually callable.
  """
  @spec real_warning?(String.t()) :: boolean()
  def real_warning?(line), do: real_warning?(line, plug_crypto_secure_compare_available?())

  @doc """
  `real_warning?/1` with the Plug.Crypto availability probe injected.

  Exists so the negative branch — probe false, therefore the artefact counts as
  a real warning again — is testable without uninstalling the dependency.
  """
  @spec real_warning?(String.t(), boolean()) :: boolean()
  def real_warning?(line, plug_crypto_available?) do
    String.contains?(line, "warning:") and
      not String.contains?(line, "KuzuNif") and
      not String.contains?(line, "redefining module") and
      not plug_crypto_visibility_warning?(line, plug_crypto_available?)
  end

  # The exemption is self-verifying: it applies only while the function really is
  # callable. A genuine removal of :plug_crypto emits the identical compiler line,
  # so a content-only match would swallow it; this check makes the gate resolve the
  # module itself at the moment it decides, and count the warning when it cannot.
  @spec plug_crypto_visibility_warning?(String.t(), boolean()) :: boolean()
  defp plug_crypto_visibility_warning?(line, plug_crypto_available?) do
    plug_crypto_available? and
      String.contains?(line, "Plug.Crypto.secure_compare/2 is undefined") and
      String.contains?(line, "module Plug.Crypto is not available")
  end

  @doc """
  Whether `Plug.Crypto.secure_compare/2` can actually be resolved right now.

  Guards the visibility exemption in `real_warning?/1`. Deliberately uses
  `Code.ensure_loaded?/1` rather than a direct call, so this task keeps no
  compile-time dependency on `plug_crypto` and does not itself emit the warning
  it is filtering.
  """
  @spec plug_crypto_secure_compare_available?() :: boolean()
  def plug_crypto_secure_compare_available? do
    Code.ensure_loaded?(Plug.Crypto) and function_exported?(Plug.Crypto, :secure_compare, 2)
  end

  # ============================================================================
  # Results Processing
  # ============================================================================

  defp print_header(timeout) do
    Mix.shell().info("")
    Mix.shell().info("⚡ FAST QUALITY GATES CHECK")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("   Budget: #{timeout}ms for all checks together")
    Mix.shell().info("   Mode: Critical checks only")
    Mix.shell().info("   Authority: NO MERCY")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")
  end

  defp print_results(results, summary, execution_time, timeout) do
    # Print individual check results
    Enum.each(@critical_checks, fn check_name ->
      case Map.get(results, check_name, {:error, "not_run"}) do
        {:ok, 0} ->
          check_display = format_check_name(check_name)
          Mix.shell().info("✅ #{check_display}: 0 violations")

        {:ok, count} ->
          check_display = format_check_name(check_name)
          Mix.shell().error("❌ #{check_display}: #{count} violations")

        {:error, reason} ->
          check_display = format_check_name(check_name)
          Mix.shell().error("❌ #{check_display}: ERROR (#{reason})")
      end
    end)

    Mix.shell().info("")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    Mix.shell().info(result_line(summary))
    Mix.shell().info("⏱️  Execution Time: #{execution_time}ms")

    unverified = summary.timed_out + summary.crashed
    performance = performance_status(execution_time, timeout, unverified)
    Mix.shell().info("📊 Performance: #{performance}")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")
  end

  defp output_json(results, summary, execution_time, timeout) do
    results
    |> json_report(summary, execution_time, timeout)
    |> Jason.encode!(pretty: true)
    |> IO.puts()
  end

  @doc """
  The `--json` report as a map, before encoding.

  Public so the machine-readable contract (#2048: `status`,
  `checks_without_verdict`, `checks_crashed`, `total_violations`,
  `performance_target_met`) is asserted without running the gate.
  """
  @spec json_report(%{atom() => term()}, summary(), non_neg_integer(), integer()) :: map()
  def json_report(results, summary, execution_time, timeout) do
    unverified = summary.timed_out + summary.crashed

    %{
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      mode: "fast",
      execution_time_ms: execution_time,
      target_time_ms: timeout,
      # A run whose checks did not all finish met no target: it did less work.
      performance_target_met: unverified == 0 and execution_time <= timeout,
      # Crashed checks still count here (fail closed); timed-out ones do not,
      # they are reported in checks_without_verdict instead (#2048).
      total_violations: summary.violations + summary.crashed,
      checks_without_verdict: summary.timed_out,
      checks_crashed: summary.crashed,
      status: Atom.to_string(summary.verdict),
      checks:
        Enum.map(@critical_checks, fn check_name ->
          result = Map.get(results, check_name, {:error, "not_run"})

          %{
            name: check_name,
            status:
              case result do
                {:ok, 0} -> "passed"
                {:ok, _} -> "violations"
                {:error, "timeout"} -> "timeout"
                {:error, _} -> "error"
              end,
            violations:
              case result do
                {:ok, count} -> count
                {:error, _} -> "ERROR"
              end,
            result: encode_result(result)
          }
        end)
    }
  end

  @doc false
  # Public for tests: converts tuple results into Jason-encodable maps.
  # Private callers stay internal; visibility lets us cover the encoder regression.
  def encode_result({:ok, count}), do: %{ok: count}
  def encode_result({:error, reason}), do: %{error: to_string(reason)}
  def encode_result(other), do: %{unknown: inspect(other)}

  defp format_check_name(check_name) do
    check_name
    |> to_string()
    |> String.replace("_", " ")
    |> String.split()
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  defp check_performance_target(execution_time, target_time) do
    if execution_time > target_time do
      overage_pct = round((execution_time - target_time) / target_time * 100)

      if overage_pct > 100 do
        Mix.shell().error("🚨 CRITICAL PERFORMANCE REGRESSION: #{overage_pct}% over target")
        Mix.shell().error("   Immediate optimization required")
      end
    end
  end
end
