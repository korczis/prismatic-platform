defmodule Mix.Tasks.Compile.Strict do
  @moduledoc """
  Compiles the umbrella and fails on any warning or error that the Elixir
  compiler recorded for an umbrella application (#2070).

  Every compile gate (`mix check.precommit`, the pre-push hook, CI) calls this
  task instead of `mix compile --warnings-as-errors`.

  ## Why `mix compile --warnings-as-errors` does not enforce at the umbrella root

  At an umbrella root, `mix compile` first runs `loadpaths`, which runs
  `deps.loadpaths`. Mix treats every umbrella child as a dependency of the root
  (`Mix.Dep.Loader.children/1`), so `deps.loadpaths` compiles each child through
  `deps.compile`, and `deps.compile` passes `--no-warnings-as-errors`. The
  recursive `compile.all` that would honour the flag then finds every child
  already compiled in this run and returns `:noop`. The flag never reaches a
  compiler: the root compile prints the warning and exits 0. `--force` is just as
  inert for the same reason. Run from `apps/<app>`, the same command exits 1.

  ## What this task checks

  1. `mix compile` brings the whole tree up to date. A compile error still fails
     here, as before.
  2. `compile.elixir` is rerun in every umbrella child. `compile.elixir` is a
     recursive task, so Mix visits the children with the same configuration the
     compile used. For a child with nothing stale the rerun returns `:noop`
     together with every diagnostic the compiler recorded in that child's
     manifest, including warnings from earlier, incremental compiles. A warning
     in a module that this run did not recompile is therefore still counted.
     The verdict comes from those returned diagnostics; `--all-warnings` only
     makes Mix print the replayed warnings as well.
  3. The task fails when any returned diagnostic has severity `:warning` or
     `:error`, and lists each one.

  The rerun is not always free. When the first step leaves a child's manifest
  stale relative to the code path (an app compiled earlier from its own
  directory, or a dependency recompiled in step 1), the rerun recompiles the
  affected files of that child. That costs time, and cross-app type checks can
  then report a warning that a cold build of the same tree does not. Such a
  warning is real and is counted.

  Only umbrella children are visited in step 2, so warnings that a hex
  dependency prints while `deps.compile` builds it are not counted. Diagnostics
  are read as `Mix.Task.Compiler.Diagnostic` structs, never matched as text, and
  nothing is waived here.

  The check covers the Elixir compiler, which reports almost every warning.
  Warnings that other compilers print (`compile.app`, for example) are not
  recorded in a manifest and are not counted.

  ## Usage

      mix compile.strict
      mix compile.strict --force
      MIX_ENV=test mix compile.strict

  A forced recompile is not needed for an accurate verdict, because recorded
  warnings are replayed from the manifests. `--force` passes `--force` to the
  `compile.elixir` rerun, so every umbrella child's Elixir sources are compiled
  from scratch (hex dependencies are not); the validation graph's FULL profile
  uses it. Any other argument is rejected.

  ## Exit status

  * 0: every umbrella application compiled with no warning and no error.
  * 1: at least one warning or error (each one is listed), or no application
    result could be read. The failure exits through `{:shutdown, 1}` and prints
    no `** (` exception banner, so the pre-push hook can tell a warning-only
    failure from a compile error. An unread result is reported on an `error:`
    line, so the hook can never waive it as a warning-only failure.
  """

  use Mix.Task

  alias Mix.Task.Compiler.Diagnostic

  @shortdoc "Compiles the umbrella and fails on any warning in an umbrella app (#2070)"

  @failing_severities [:warning, :error]

  @typedoc "One umbrella child's `compile.elixir` result, or `:noop` when Mix did not run it."
  @type app_result :: {Mix.Task.Compiler.status(), [Diagnostic.t()]} | :noop

  @typedoc "Why the check failed."
  @type failure ::
          :no_app_results
          | {:unread_apps, pos_integer()}
          | {:diagnostics, pos_integer(), [Diagnostic.t()]}

  @doc """
  Compiles the umbrella, replays every recorded compiler diagnostic, and exits
  with status 1 when any of them is a warning or an error.
  """
  @impl Mix.Task
  @spec run(OptionParser.argv()) :: :ok | no_return()
  def run(args) do
    rerun_args = rerun_args!(args)

    Mix.Task.run("compile", [])

    results = List.wrap(Mix.Task.rerun("compile.elixir", rerun_args))
    root = File.cwd!()

    case evaluate(results) do
      {:ok, apps} ->
        Mix.shell().info("compile.strict: #{apps} umbrella apps compiled with no warnings")
        :ok

      {:error, failure} ->
        Mix.shell().error(format_failure(failure, root))
        exit({:shutdown, 1})
    end
  end

  @doc """
  Turns the task's arguments into the arguments of the `compile.elixir` rerun.

  Only `--force` is accepted; anything else raises `Mix.Error` instead of being
  silently ignored.
  """
  @spec rerun_args!(OptionParser.argv()) :: [String.t()]
  def rerun_args!(args) do
    case OptionParser.parse(args, strict: [force: :boolean]) do
      {opts, [], []} ->
        if Keyword.get(opts, :force, false),
          do: ["--force", "--all-warnings"],
          else: ["--all-warnings"]

      {_opts, rest, invalid} ->
        rejected = rest ++ Enum.map(invalid, fn {flag, _value} -> flag end)
        Mix.raise("compile.strict accepts only --force, got: #{Enum.join(rejected, " ")}")
    end
  end

  @doc """
  Judges the per-application results of a `compile.elixir` rerun.

  Returns `{:ok, app_count}` only when at least one application result was read
  and none of them carries a warning or an error. An empty result list and a
  `:noop` entry (an application whose compiler did not run) both fail: neither
  is evidence of a clean compile.
  """
  @spec evaluate([app_result()]) :: {:ok, pos_integer()} | {:error, failure()}
  def evaluate([]), do: {:error, :no_app_results}

  def evaluate(results) when is_list(results) do
    unread = Enum.count(results, &(&1 == :noop))

    failing =
      results
      |> Enum.flat_map(&diagnostics_of/1)
      |> Enum.filter(&(&1.severity in @failing_severities))
      |> Enum.uniq_by(&{&1.file, &1.position, &1.severity, &1.message})

    cond do
      unread > 0 -> {:error, {:unread_apps, unread}}
      failing != [] -> {:error, {:diagnostics, length(results), failing}}
      true -> {:ok, length(results)}
    end
  end

  @doc """
  Renders a failure as the lines the task prints.

  Each listed diagnostic starts with `warning:` or `error:` followed by the
  first line of its message, so the severity and the message share one line.
  The summary line contains neither token, and no line starts an exception
  banner. The two unread outcomes are `error:` lines: nothing was read, so the
  failure must not look like a warning that could be waived.
  """
  @spec format_failure(failure(), Path.t()) :: String.t()
  def format_failure(:no_app_results, _root) do
    "compile.strict: error: no umbrella app result was read. Run it from the umbrella " <>
      "root or from an app directory; an empty result is not a clean compile."
  end

  def format_failure({:unread_apps, count}, _root) do
    "compile.strict: error: the Elixir compiler did not run for #{count} umbrella " <>
      "app(s), so their warnings were not read. Rerun the task in a fresh `mix` process."
  end

  def format_failure({:diagnostics, apps, diagnostics}, root) do
    {errors, warnings} = Enum.split_with(diagnostics, &(&1.severity == :error))

    header =
      "compile.strict: #{length(warnings)} warnings and #{length(errors)} errors " <>
        "in #{apps} umbrella apps. The umbrella root does not enforce " <>
        "--warnings-as-errors (#2070); fix every one listed below."

    lines =
      diagnostics
      |> Enum.sort_by(&{location(&1, root), &1.message})
      |> Enum.map(&format_diagnostic(&1, root))

    Enum.join([header | lines], "\n")
  end

  defp diagnostics_of({_status, diagnostics}) when is_list(diagnostics), do: diagnostics
  defp diagnostics_of(_), do: []

  defp format_diagnostic(%Diagnostic{} = diagnostic, root) do
    first_line =
      diagnostic.message
      |> IO.chardata_to_string()
      |> String.split("\n", parts: 2)
      |> hd()

    "  #{diagnostic.severity}: #{first_line}\n    #{location(diagnostic, root)}"
  end

  defp location(%Diagnostic{file: nil}, _root), do: "(no file)"

  defp location(%Diagnostic{file: file, position: position}, root) do
    relative = Path.relative_to(file, root)

    case position do
      {line, column} -> "#{relative}:#{line}:#{column}"
      line when is_integer(line) and line > 0 -> "#{relative}:#{line}"
      _ -> relative
    end
  end
end
