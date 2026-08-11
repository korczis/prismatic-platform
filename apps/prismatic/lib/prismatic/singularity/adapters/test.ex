defmodule Prismatic.Singularity.Adapters.Test do
  @moduledoc """
  Code/Test adapter for the epistemic-maintenance control loop (ADR-025 D6, Phase 5).

  This is the OBSERVE→NORMALIZE entry of the canonical loop for the test domain: it runs
  a targeted `mix test <path>` and, on failure, normalizes the result into canonical
  Finding attrs suitable for `Prismatic.ErrorIntelligence.Incident.changeset/2`
  (`finding_kind: :test_failure`, `source: :test_suite`).

  It does NOT own a lifecycle, store, scheduler, executor, or authorization — it only
  observes and normalizes (§13 adapter model). Persistence and remediation are the
  control loop's responsibility.

  ## Reuse

  - `Prismatic.ErrorIntelligence.Fingerprinter.compute/1` for stable dedup fingerprints.
  - The `mix test` summary-parse pattern mirrors `Prismatic.Auto.Executor`.

  ## Testability

  Command execution is injected via `opts[:runner]` so parsing/normalization can be
  tested deterministically without a real shell (§20 separation, §39 tests).
  """

  alias Prismatic.ErrorIntelligence.Fingerprinter
  alias Prismatic.Singularity.TestRunner

  @type finding_attrs :: %{required(atom()) => term()}
  @type outcome :: {:pass, map()} | {:fail, finding_attrs()}
  @type runner :: (String.t(), String.t() -> {String.t(), non_neg_integer()})

  @doc """
  Observe a targeted test path. Returns `{:pass, meta}` or `{:fail, finding_attrs}`.

  Options:
    - `:runner` - `(test_path, cwd -> {output, exit_code})`; defaults to a bounded `mix test`.
    - `:cwd` - working directory for the runner; defaults to `File.cwd!/0`.
  """
  @spec observe(String.t(), keyword()) :: outcome()
  def observe(test_path, opts \\ []) when is_binary(test_path) do
    # Defense-in-depth (§17): a path starting with "-" would be parsed by mix as a
    # flag, not a positional path. Reject it fail-fast rather than run an unexpected task.
    if String.starts_with?(test_path, "-") do
      raise ArgumentError, "test_path must be a path, not a flag: #{inspect(test_path)}"
    end

    executable = Keyword.get(opts, :executable, "mix")
    cwd = Keyword.get(opts, :cwd, File.cwd!())
    runner_opts = Keyword.take(opts, [:supervisor, :timeout_ms])

    runner =
      Keyword.get(opts, :runner, fn path, c ->
        default_runner(path, c, executable, runner_opts)
      end)

    {output, exit_code} = runner.(test_path, cwd)

    case parse_result(output, exit_code) do
      {:pass, summary} -> {:pass, %{test_path: test_path, summary: summary}}
      {:fail, summary} -> {:fail, to_finding(test_path, output, summary)}
    end
  end

  @doc """
  Pure classification of a `mix test` result into pass/fail. `exit_code == 0` AND zero
  parsed failures is required for `:pass`.
  """
  @spec parse_result(String.t(), non_neg_integer()) :: {:pass, String.t()} | {:fail, String.t()}
  def parse_result(output, exit_code) when is_binary(output) and is_integer(exit_code) do
    summary = extract_summary(output)

    if exit_code == 0 and extract_failure_count(output) == 0 do
      {:pass, summary}
    else
      {:fail, summary}
    end
  end

  @doc """
  Pure normalization of a failing test run into canonical Finding attrs
  (`ErrorIntelligence.Incident` shape). Deterministic given `test_path` + `output`.
  """
  @spec to_finding(String.t(), String.t(), String.t()) :: finding_attrs()
  def to_finding(test_path, output, summary) when is_binary(test_path) and is_binary(output) do
    message = failure_message(output, summary)
    fingerprint = Fingerprinter.compute(%{source: :test_suite, message: message, file: test_path})
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    %{
      fingerprint: fingerprint,
      finding_kind: :test_failure,
      source: :test_suite,
      severity: :high,
      probable_cause: "test_failure",
      first_seen_at: now,
      last_seen_at: now,
      count: 1,
      route: String.slice(test_path, 0, 512),
      sample_message: String.slice(message, 0, 4096),
      evidence: %{test_path: test_path, summary: summary, kind: "test_failure"}
    }
  end

  # ── Private ────────────────────────────────────────────────────────

  # Real runner: builds the bounded `mix test` command (explicit executable + args, no shell
  # interpolation, §17) and delegates execution to the shared canonical `TestRunner`, which
  # applies the hard timeout and crash isolation (async_nolink). `executable` and the runner
  # opts (`:supervisor`, `:timeout_ms`) are injectable via `observe/2` so this real path is
  # testable (an `echo`/`false` stand-in exercises arg composition + delegation).
  @spec default_runner(String.t(), String.t(), String.t(), keyword()) ::
          {String.t(), non_neg_integer()}
  defp default_runner(test_path, cwd, executable, runner_opts) do
    TestRunner.run(
      fn ->
        System.cmd(executable, ["test", test_path, "--max-failures", "1"],
          cd: cwd,
          stderr_to_stdout: true
        )
      end,
      runner_opts
    )
  end

  @spec extract_summary(String.t()) :: String.t()
  defp extract_summary(output) do
    # Capture the whole ExUnit tally line from "N tests," to end of line, so any token
    # order or extra counts (excluded/skipped/invalid) are preserved verbatim.
    case Regex.run(~r/(\d+ tests?,[^\n]*)/, output) do
      [_, summary] -> String.trim(summary)
      _ -> "unknown test result"
    end
  end

  @spec extract_failure_count(String.t()) :: non_neg_integer()
  defp extract_failure_count(output) do
    case Regex.run(~r/(\d+) failures?/, output) do
      [_, count] -> String.to_integer(count)
      _ -> if String.contains?(output, "failure"), do: 1, else: 0
    end
  end

  # A distinctive message for fingerprinting. Prefer a numbered ExUnit failure line,
  # then any error/crash line, then the first meaningful output line. This ensures
  # structurally different failures (assertion vs compile error vs timeout vs setup
  # crash) on the same test_path produce DISTINCT fingerprints and are not collapsed
  # into one Finding. Falls back to `summary` only when there is no usable output.
  @spec failure_message(String.t(), String.t()) :: String.t()
  defp failure_message(output, summary) do
    lines =
      output
      |> String.split("\n")
      |> Enum.map(&String.trim/1)
      |> Enum.reject(&(&1 == ""))

    numbered = Enum.find(lines, &Regex.match?(~r/^\d+\)\s/, &1))

    error_line =
      Enum.find(lines, &Regex.match?(~r/^\*\* \(|error:|\(CompileError\)|\(ExUnit/, &1))

    numbered || error_line || List.first(lines) || summary
  end
end
