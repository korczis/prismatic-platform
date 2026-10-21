defmodule PrismaticCore.MCP.NestedMixTestGuard do
  @moduledoc """
  One guard for every MCP tool that spawns a child `mix test`.

  A tool that runs `mix test` starts a test suite. When that suite contains a test
  that calls the same tool, the child spawns another `mix test`, and so on: each level
  forks another BEAM. On 2026-08-20 `claude.test_check` did exactly that and the
  pre-push gate reached 132 BEAMs at load 87 (#1994). The guard was then local to
  `claude.test_check`; `claude.coverage_report`, PlatformIntrospection's `test_run`
  and prismatic_core's fallback `claude.test_check` still spawned unguarded (#2111).

  Every such tool goes through this module:

    * `check/1` refuses with a typed error when the current OS process is already a
      child that one of these tools spawned (the `PRISMATIC_MCP_TEST_CHECK_NESTED`
      environment variable is `"1"`);
    * `test_args/1` always appends `--exclude integration`, because the integration
      tests are the ones that call these tools themselves;
    * `cmd_opts/1` puts the guard variable into the child's environment;
    * `run/3` does all three and runs `System.cmd("mix", ...)`;
    * `outcome/1` turns the child's result into a verdict, where an exit status of 0
      with no executed test is `:no_tests_executed`, never a pass.

  The variable name is unchanged from the original `claude.test_check` guard, so a
  child spawned by any of these tools also stops every other one.
  """

  @guard_env "PRISMATIC_MCP_TEST_CHECK_NESTED"

  @typedoc "Why a nested `mix test` was refused: the tool that refused it."
  @type refusal :: {:recursive_mix_test, %{tool: String.t(), guard: String.t()}}

  @doc """
  The environment variable that marks a process as a guarded `mix test` child.

  ## Examples

      iex> PrismaticCore.MCP.NestedMixTestGuard.env_var()
      "PRISMATIC_MCP_TEST_CHECK_NESTED"

  """
  @spec env_var() :: String.t()
  def env_var, do: @guard_env

  @doc """
  True when this OS process is a `mix test` child spawned by a guarded tool.
  """
  @spec nested?() :: boolean()
  def nested?, do: System.get_env(@guard_env) == "1"

  @doc """
  `:ok` outside a guarded child, otherwise a typed refusal naming `tool`.
  """
  @spec check(String.t()) :: :ok | {:error, refusal()}
  def check(tool) when is_binary(tool) do
    if nested?() do
      {:error, {:recursive_mix_test, %{tool: tool, guard: @guard_env}}}
    else
      :ok
    end
  end

  @doc """
  Arguments for a guarded child `mix test`: `["test" | extra]` plus `--exclude integration`.

  ## Examples

      iex> PrismaticCore.MCP.NestedMixTestGuard.test_args(["test/foo_test.exs"])
      ["test", "test/foo_test.exs", "--exclude", "integration"]

      iex> PrismaticCore.MCP.NestedMixTestGuard.test_args(["--cover"])
      ["test", "--cover", "--exclude", "integration"]

  """
  @spec test_args([String.t()]) :: [String.t()]
  def test_args(extra) when is_list(extra), do: ["test" | extra] ++ ["--exclude", "integration"]

  @doc """
  `System.cmd/3` options with the guard variable set in the child's environment.

  Any caller-supplied value for the guard variable is replaced, never kept.

  ## Examples

      iex> PrismaticCore.MCP.NestedMixTestGuard.cmd_opts(stderr_to_stdout: true)[:env]
      [{"PRISMATIC_MCP_TEST_CHECK_NESTED", "1"}]

  """
  @spec cmd_opts(keyword()) :: keyword()
  def cmd_opts(opts) when is_list(opts) do
    env =
      opts
      |> Keyword.get(:env, [])
      |> Enum.reject(fn {key, _value} -> to_string(key) == @guard_env end)

    Keyword.put(opts, :env, [{@guard_env, "1"} | env])
  end

  @doc """
  Runs a guarded child `mix test` with `extra` arguments and `System.cmd/3` options.

  Returns `{:ok, {output, exit_status}}`, or the refusal from `check/1` without
  spawning anything.
  """
  @spec run(String.t(), [String.t()], keyword()) ::
          {:ok, {Collectable.t(), non_neg_integer()}} | {:error, refusal()}
  def run(tool, extra, opts \\ []) do
    with :ok <- check(tool) do
      {:ok, System.cmd("mix", test_args(extra), cmd_opts(opts))}
    end
  end

  @typedoc """
  The counts of an ExUnit summary line. `executed` is what actually ran: every counted
  doctest, property and test minus the skipped ones, and minus the excluded ones when
  the summary counts them (`", N excluded"`; Elixir 1.19 prints `"(N excluded)"` and
  leaves them out of the counts).
  """
  @type summary :: %{
          total: non_neg_integer(),
          failures: non_neg_integer(),
          excluded: non_neg_integer(),
          skipped: non_neg_integer(),
          invalid: non_neg_integer(),
          executed: non_neg_integer()
        }

  @typedoc "How a finished child `mix test` ended."
  @type outcome :: :passed | :failed | :no_tests_executed | :no_summary

  # A whole line of the ExUnit summary shape, so a log line that mentions "2 failures"
  # is never counted: counts, then failures, then optional invalid/skipped/excluded.
  @summary_line ~r/
    ^\s*(?:\d+\ (?:doctests?|propert(?:y|ies)|tests?),\ )+\d+\ failures?
    (?:,\ \d+\ (?:invalid|skipped|excluded))*(?:\ \(\d+\ excluded\))?\s*$
  /mx
  @summary_count ~r/(\d+) (doctests?|tests?|propert(?:y|ies)|failures?|excluded|skipped|invalid)\b/
  @ansi ~r/\e\[[0-9;]*m/

  @doc """
  Parses the ExUnit summary lines of `output` and sums them: a run from the umbrella
  root prints one summary per application, and a later app that ran nothing must not
  hide the tests an earlier one ran.

  Returns `:error` when the output has no summary line, so an unread count is never
  reported as zero.

  ## Examples

      iex> PrismaticCore.MCP.NestedMixTestGuard.summary("0 tests, 0 failures (2 excluded)")
      {:ok, %{total: 0, failures: 0, excluded: 2, skipped: 0, invalid: 0, executed: 0}}

      iex> PrismaticCore.MCP.NestedMixTestGuard.summary("3 tests, 0 failures, 3 excluded")
      {:ok, %{total: 3, failures: 0, excluded: 3, skipped: 0, invalid: 0, executed: 0}}

      iex> PrismaticCore.MCP.NestedMixTestGuard.summary("2 doctests, 3 tests, 1 failure, 1 skipped")
      {:ok, %{total: 5, failures: 1, excluded: 0, skipped: 1, invalid: 0, executed: 4}}

      iex> PrismaticCore.MCP.NestedMixTestGuard.summary("** (Mix) could not compile")
      :error

  """
  @spec summary(String.t()) :: {:ok, summary()} | :error
  def summary(output) when is_binary(output) do
    output
    |> String.replace(@ansi, "")
    |> then(&Regex.scan(@summary_line, &1))
    |> case do
      [] -> :error
      lines -> {:ok, lines |> Enum.map(&(&1 |> hd() |> summary_counts())) |> sum_summaries()}
    end
  end

  defp summary_counts(line) do
    counts =
      Enum.reduce(Regex.scan(@summary_count, line), %{}, fn [_, n, kind], acc ->
        Map.update(acc, summary_key(kind), String.to_integer(n), &(&1 + String.to_integer(n)))
      end)

    total = Map.get(counts, :total, 0)
    excluded = Map.get(counts, :excluded, 0)
    skipped = Map.get(counts, :skipped, 0)
    # "(N excluded)" leaves excluded tests out of the counts; ", N excluded" counts them.
    counted_excluded = if String.contains?(line, "(#{excluded} excluded)"), do: 0, else: excluded

    %{
      total: total,
      failures: Map.get(counts, :failures, 0),
      excluded: excluded,
      skipped: skipped,
      invalid: Map.get(counts, :invalid, 0),
      executed: max(total - skipped - counted_excluded, 0)
    }
  end

  defp sum_summaries(summaries) do
    Enum.reduce(summaries, fn summary, acc -> Map.merge(acc, summary, fn _k, a, b -> a + b end) end)
  end

  defp summary_key("failure" <> _), do: :failures
  defp summary_key("excluded"), do: :excluded
  defp summary_key("skipped"), do: :skipped
  defp summary_key("invalid"), do: :invalid
  defp summary_key(_doctests_tests_or_properties), do: :total

  @doc """
  Classifies a finished child `mix test` from its `{output, exit_status}`.

  Exit status 0 is a pass only when the summary shows at least one executed test.
  Every child excludes `:integration`, and ExUnit exits 0 when every selected test was
  excluded, so a path that selects only integration tests would otherwise read as green
  evidence although nothing ran.

  ## Examples

      iex> PrismaticCore.MCP.NestedMixTestGuard.outcome({"3 tests, 0 failures", 0})
      :passed

      iex> PrismaticCore.MCP.NestedMixTestGuard.outcome({"0 tests, 0 failures (3 excluded)", 0})
      :no_tests_executed

      iex> PrismaticCore.MCP.NestedMixTestGuard.outcome({"Compiling 3 files (.ex)", 0})
      :no_summary

      iex> PrismaticCore.MCP.NestedMixTestGuard.outcome({"3 tests, 1 failure", 2})
      :failed

  """
  @spec outcome({String.t(), non_neg_integer()}) :: outcome()
  def outcome({_output, status}) when status != 0, do: :failed

  def outcome({output, 0}) do
    case summary(output) do
      {:ok, %{executed: 0}} -> :no_tests_executed
      {:ok, _summary} -> :passed
      :error -> :no_summary
    end
  end
end
