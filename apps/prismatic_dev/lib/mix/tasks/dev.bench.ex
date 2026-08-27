# TACH:EXEMPT — Mix.Task CLI shim; logic lives in Prismatic.Dev.Bench (fully tested).
defmodule Mix.Tasks.Dev.Bench do
  @shortdoc "Run EPIC 7 turnaround benchmark scenarios (semantic assertions, timing recorded)"

  @moduledoc """
  Benchmark harness CLI owned by `Prismatic.Dev.Bench`.

      mix dev.bench list                        # registered scenarios
      mix dev.bench C                           # one scenario (letter or short name)
      mix dev.bench C D --repeat 3              # several, repeated
      mix dev.bench all --format json           # every scenario, JSON records on stdout
      mix dev.bench all --dry-run               # print the plan, execute nothing
      mix dev.bench C --cache-state hit         # record the observed cache precondition
      mix dev.bench C --timeout 600             # per-phase deadline in seconds
      mix dev.bench summary                     # comparison table over tmp/bench/*.json

  Run it from `apps/prismatic_dev`. Scenarios edit one fixture file with a
  no-op comment, run `mix compile --verbose` at the repo root through
  `Prismatic.Dev.Validation.PortRunner` with `MIX_BUILD_PATH` from
  `Prismatic.Dev.Env`, and restore the fixture bytes afterwards. Exit 0 when
  every assertion passed, 1 otherwise, 2 on usage. Timing is never an exit
  criterion.
  """

  use Mix.Task

  alias Prismatic.Dev.Bench
  alias Prismatic.Dev.Bench.Scenario
  alias Prismatic.Dev.Bench.Store
  alias Prismatic.Dev.Env

  @cache_states ~w(cold warm hit miss corrupt unknown)

  @impl Mix.Task
  def run(argv) do
    {opts, positional, invalid} =
      OptionParser.parse(argv,
        strict: [
          repeat: :integer,
          format: :string,
          dry_run: :boolean,
          cache_state: :string,
          timeout: :integer,
          cwd: :string
        ]
      )

    cond do
      invalid != [] -> usage("invalid options: #{inspect(invalid)}")
      positional == [] -> usage("missing scenario (try `mix dev.bench list`)")
      positional == ["list"] -> list()
      positional == ["summary"] -> summary(opts)
      true -> dispatch(positional, opts)
    end
  end

  # ── commands ───────────────────────────────────────────────────────────────

  defp list do
    shell = Mix.shell()

    shell.info(
      "scenario  fixture                                                            expectation"
    )

    shell.info(
      "--------  -----------------------------------------------------------------  -----------"
    )

    Enum.each(Scenario.all(), fn mod ->
      shell.info(
        IO.iodata_to_binary([
          String.pad_trailing(mod.name(), 8),
          "  ",
          String.pad_trailing(mod.fixture_path() || "(none)", 65),
          "  ",
          mod.expectation()
        ])
      )
    end)
  end

  defp summary(opts) do
    with {:ok, env} <- Env.resolve(Keyword.take(opts, [:cwd])) do
      {records, skipped} = env.repo_root |> Store.dir() |> Store.read_all()
      rows = Store.summarize(records)

      if json?(opts) do
        IO.puts(JSON.encode!(%{rows: rows, skipped: skipped}))
      else
        Mix.shell().info(Store.format_table(rows))
        Enum.each(skipped, &Mix.shell().error("skipped undecodable record: #{&1}"))
      end
    else
      {:error, reason} -> usage(reason)
    end
  end

  defp dispatch(ids, opts) do
    with {:ok, mods} <- Bench.select(ids),
         {:ok, cache_state} <- parse_cache_state(Keyword.get(opts, :cache_state)) do
      if Keyword.get(opts, :dry_run, false) do
        dry_run(mods, opts)
      else
        execute(mods, run_opts(opts, cache_state))
      end
    else
      {:error, reason} -> usage(reason)
    end
  end

  defp dry_run(mods, opts) do
    plan = Bench.plan(mods)

    if json?(opts) do
      IO.puts(JSON.encode!(%{dry_run: true, repeat: Keyword.get(opts, :repeat, 1), plan: plan}))
    else
      shell = Mix.shell()
      shell.info("dry run — nothing executed (repeat=#{Keyword.get(opts, :repeat, 1)})")

      Enum.each(plan, fn row ->
        shell.info("")
        shell.info("scenario #{row.scenario} — #{row.description}")
        shell.info("  fixture:     #{row.fixture_path || "(none)"}")
        shell.info("  expectation: #{row.expectation}")
        shell.info("  module:      #{row.module}")
      end)
    end
  end

  defp execute(mods, opts) do
    case Bench.run(mods, opts) do
      {:ok, results} ->
        emit(results, opts)
        unless Bench.all_passed?(results), do: exit({:shutdown, 1})

      {:error, reason} ->
        usage(reason)
    end
  end

  # ── output ─────────────────────────────────────────────────────────────────

  defp emit(results, opts) do
    if json?(opts) do
      results
      |> Enum.map(fn %{record: record, path: path} ->
        record |> Prismatic.Dev.Bench.Record.to_map() |> Map.put(:path, path_value(path))
      end)
      |> JSON.encode!()
      |> IO.puts()
    else
      shell = Mix.shell()

      Enum.each(results, fn %{record: record, path: path} ->
        status = if record.assertion.pass, do: "PASS", else: "FAIL"

        shell.info(
          "#{status}  #{record.scenario}  #{record.duration_ms} ms  #{record.assertion.message}"
        )

        Enum.each(record.phases, fn phase ->
          shell.info(
            "      phase #{phase.name}: #{phase.duration_ms} ms, exit=#{inspect(phase.exit_status)}, modules_compiled=#{inspect(phase.modules_compiled)}"
          )
        end)

        shell.info("      record: #{path_value(path)}")
      end)

      shell.info("")
      shell.info(results |> Enum.map(& &1.record) |> Store.summarize() |> Store.format_table())
    end
  end

  defp path_value(nil), do: "(not written)"
  defp path_value({:error, reason}), do: "(write failed: #{reason})"
  defp path_value(path), do: path

  # ── options ────────────────────────────────────────────────────────────────

  defp run_opts(opts, cache_state) do
    [repeat: Keyword.get(opts, :repeat, 1), cache_state: cache_state]
    |> Keyword.merge(Keyword.take(opts, [:cwd]))
    |> then(fn acc ->
      case Keyword.get(opts, :timeout) do
        nil -> acc
        seconds -> Keyword.put(acc, :timeout_ms, seconds * 1_000)
      end
    end)
  end

  # Closed set — never String.to_atom on user input.
  defp parse_cache_state(nil), do: {:ok, :warm}
  defp parse_cache_state("cold"), do: {:ok, :cold}
  defp parse_cache_state("warm"), do: {:ok, :warm}
  defp parse_cache_state("hit"), do: {:ok, :hit}
  defp parse_cache_state("miss"), do: {:ok, :miss}
  defp parse_cache_state("corrupt"), do: {:ok, :corrupt}
  defp parse_cache_state("unknown"), do: {:ok, :unknown}

  defp parse_cache_state(other),
    do: {:error, "unknown --cache-state #{inspect(other)} (#{Enum.join(@cache_states, "|")})"}

  defp json?(opts), do: Keyword.get(opts, :format) == "json"

  defp usage(message) do
    Mix.shell().error("#{message} — see `mix help dev.bench`")
    exit({:shutdown, 2})
  end
end
