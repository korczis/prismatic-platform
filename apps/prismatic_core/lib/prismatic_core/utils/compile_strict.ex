defmodule PrismaticCore.Utils.CompileStrict do
  @moduledoc """
  Runs `mix compile.strict` in a child `mix` process and reads its verdict (#2141).

  At the umbrella root, `mix compile --warnings-as-errors` exits 0 while an
  umbrella app prints a warning, and `--force` does not reach the apps either
  (#2070). On a warm build the root compile prints nothing at all. A task that
  counted `warning:` lines in that output, or trusted its exit status, read such
  a tree as clean. `mix compile.strict` (`Mix.Tasks.Compile.Strict` in
  `apps/prismatic`) decides from the compiler diagnostics that every umbrella app
  recorded in its manifest, so it also sees a warning in a module this run did
  not recompile. Mix tasks and libraries that need a compile verdict ask for it
  here instead of compiling at the root themselves.

  ## Verdict

  The child's exit status decides. Its output only supplies the counts:

    * `{:clean, apps}`: exit 0 together with the task's success line.
    * `{:violations, report}`: a non-zero exit together with the task's failure
      header, which counts the warnings and errors it listed. `report.lines`
      holds the `warning:` and `error:` lines of that listing, one per counted
      diagnostic. The compiler prints each diagnostic itself before the header
      (`--all-warnings` replays recorded ones, and a recompiled file prints its
      own), so only the lines after the header are read; a listing whose length
      does not match the header's counts is unread.
    * `{:unread, reason}`: anything else. `mix` could not be started, the task
      does not exist, a compile error raised before any diagnostic was read,
      the child was killed, or it exited 0 without the success line. Nothing
      was measured, so a caller must never read this as zero warnings.

  `warning_count/1` turns a verdict into the `{:ok, count} | {:error, reason}`
  shape that most quality tasks report.

  ## Process

  The child runs `mix compile.strict` (`--force` with `force: true`) in the
  caller's working directory, or in `:cd`, with `MIX_ENV` set from `:env` when
  it is given. This module is in `prismatic_core` so that apps which do not
  depend on `:prismatic` (for example `prismatic_tooling`) can use it; it only
  starts the task by name.
  """

  @typedoc "The counts and listed lines of a failing `mix compile.strict` run."
  @type report :: %{
          warnings: non_neg_integer(),
          errors: non_neg_integer(),
          apps: non_neg_integer(),
          lines: [String.t()]
        }

  @typedoc "What a `mix compile.strict` run established."
  @type verdict :: {:clean, pos_integer()} | {:violations, report()} | {:unread, String.t()}

  @typedoc "Runs a command the way `System.cmd/3` does."
  @type runner :: (String.t(), [String.t()], keyword() -> {String.t(), non_neg_integer()})

  @typedoc "Options of `run/1`."
  @type option ::
          {:force, boolean()}
          | {:env, atom() | String.t()}
          | {:cd, Path.t()}
          | {:runner, runner()}

  # Regexes are built inside functions, not stored in module attributes: on
  # OTP 28 a compiled regex in a module attribute is deprecated.

  @doc """
  Runs `mix compile.strict` in a child process and returns its verdict.

  Options:

    * `:force` - pass `--force`, so every umbrella app's Elixir sources are
      recompiled (default `false`; recorded warnings are replayed without it)
    * `:env` - the child's `MIX_ENV` (default: inherited)
    * `:cd` - the child's working directory (default: the current one)
    * `:runner` - replaces `System.cmd/3`, for tests

  A failure to start the child is `{:unread, reason}`, never an exception.
  """
  @spec run([option()]) :: verdict()
  def run(opts \\ []) do
    runner = Keyword.get(opts, :runner, &System.cmd/3)
    force_args = if Keyword.get(opts, :force, false), do: ["--force"], else: []

    {output, status} = runner.("mix", ["compile.strict" | force_args], cmd_options(opts))
    interpret(status, output)
  rescue
    error in [ErlangError, File.Error, ArgumentError] ->
      {:unread, "could not run mix compile.strict: #{Exception.message(error)}"}
  end

  @doc """
  Reads the verdict from the exit status and output of `mix compile.strict`.

  ## Examples

      iex> alias PrismaticCore.Utils.CompileStrict
      iex> CompileStrict.interpret(0, "compile.strict: 97 umbrella apps compiled with no warnings")
      {:clean, 97}
      iex> CompileStrict.interpret(0, "")
      {:unread, "mix compile.strict exited 0 without its verdict line"}
  """
  @spec interpret(integer(), String.t()) :: verdict()
  def interpret(status, output) when is_integer(status) and is_binary(output) do
    text = String.replace(output, ~r/\e\[[0-9;]*m/, "")
    success = Regex.run(success_line(), text)
    failure = Regex.run(failure_header(), text)

    case {status, success, failure} do
      {0, [_, apps], _} ->
        clean_or_unread(String.to_integer(apps))

      {0, nil, _} ->
        {:unread, "mix compile.strict exited 0 without its verdict line"}

      {_failed, _, [_, warnings, errors, apps]} ->
        violations_or_unread(status, text, warnings, errors, apps)

      {_failed, _, nil} ->
        {:unread, "mix compile.strict exited #{status}: #{explanation(text)}"}
    end
  end

  @doc """
  The violation count a quality task reports for `verdict`.

    * `{:clean, _}` is `{:ok, 0}`.
    * Warnings without errors are `{:ok, warnings}`.
    * Any compile error, and any unread verdict, is `{:error, reason}`: code
      that does not compile, or a check that measured nothing, is never a
      count of zero.

  ## Examples

      iex> alias PrismaticCore.Utils.CompileStrict
      iex> CompileStrict.warning_count({:clean, 3})
      {:ok, 0}
      iex> CompileStrict.warning_count({:unread, "mix compile.strict exited 1: boom"})
      {:error, "mix compile.strict exited 1: boom"}
  """
  @spec warning_count(verdict()) :: {:ok, non_neg_integer()} | {:error, String.t()}
  def warning_count({:clean, _apps}), do: {:ok, 0}

  def warning_count({:violations, %{errors: 0, warnings: warnings}}), do: {:ok, warnings}

  def warning_count({:violations, %{errors: errors} = report}) do
    {:error, "mix compile.strict: #{errors} compile error(s)#{first_error(report)}"}
  end

  def warning_count({:unread, reason}), do: {:error, reason}

  @doc """
  One line that describes `verdict`, for reports and log output.

  ## Examples

      iex> PrismaticCore.Utils.CompileStrict.describe({:clean, 2})
      "compile.strict: 2 umbrella apps, no warnings"
  """
  @spec describe(verdict()) :: String.t()
  def describe({:clean, apps}), do: "compile.strict: #{apps} umbrella apps, no warnings"

  def describe({:violations, %{warnings: warnings, errors: errors}}),
    do: "compile.strict: #{warnings} warning(s) and #{errors} error(s)"

  def describe({:unread, reason}), do: "compile.strict: no verdict (#{reason})"

  defp cmd_options(opts) do
    base = [stderr_to_stdout: true]

    base =
      case Keyword.fetch(opts, :env) do
        # ZERO:PORT_ENV_OK - System.cmd/3, not Port.open: its :env takes
        # binaries and converts them itself.
        {:ok, env} -> Keyword.put(base, :env, [{"MIX_ENV", to_string(env)}])
        :error -> base
      end

    case Keyword.fetch(opts, :cd) do
      {:ok, dir} -> Keyword.put(base, :cd, dir)
      :error -> base
    end
  end

  # compile.strict fails an empty result, so a success line naming 0 apps
  # cannot come from it: treat it as unread rather than clean.
  defp clean_or_unread(apps) when apps > 0, do: {:clean, apps}

  defp clean_or_unread(_apps), do: {:unread, "mix compile.strict reported success for 0 umbrella apps"}

  defp violations_or_unread(status, text, warnings, errors, apps) do
    warnings = String.to_integer(warnings)
    errors = String.to_integer(errors)

    lines = listed_lines(text)

    cond do
      warnings + errors == 0 ->
        {:unread, "mix compile.strict exited #{status} with 0 warnings and 0 errors listed"}

      length(lines) != warnings + errors ->
        {:unread,
         "mix compile.strict counted #{warnings} warnings and #{errors} errors " <>
           "but listed #{length(lines)} diagnostic lines"}

      true ->
        {:violations, %{warnings: warnings, errors: errors, apps: String.to_integer(apps), lines: lines}}
    end
  end

  # The listing compile.strict prints after its failure header: one line per
  # counted diagnostic, indented by exactly two spaces. The compiler's own
  # prints of the same diagnostics come before the header and are indented
  # further, so reading the whole output would count each diagnostic twice.
  defp listed_lines(text) do
    [_before, after_header] = Regex.split(failure_header(), text, parts: 2)

    after_header
    |> String.split(["\r\n", "\n"])
    |> Enum.filter(&Regex.match?(~r/^  (warning|error): /, &1))
    |> Enum.map(&String.trim/1)
  end

  defp explanation(text) do
    lines =
      text
      |> String.split(["\r\n", "\n"])
      |> Enum.map(&String.trim/1)
      |> Enum.reject(&(&1 == ""))

    case Enum.find(lines, &error_line?/1) || List.last(lines) do
      nil -> "no output"
      line -> String.slice(line, 0, 300)
    end
  end

  defp success_line do
    ~r/^compile\.strict: (\d+) umbrella apps compiled with no warnings\s*$/m
  end

  defp failure_header do
    ~r/^compile\.strict: (\d+) warnings and (\d+) errors in (\d+) umbrella apps\./m
  end

  defp error_line?(line) do
    Regex.match?(~r/(^|\s)(error:|\*\* \(|== Compilation error)/, line)
  end

  defp first_error(%{lines: lines}) do
    case Enum.find(lines, &String.starts_with?(&1, "error:")) do
      nil -> ""
      line -> ": " <> line
    end
  end
end
