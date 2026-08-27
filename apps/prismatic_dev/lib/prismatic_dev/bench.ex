defmodule Prismatic.Dev.Bench do
  @moduledoc """
  EPIC 7 benchmark harness — public API behind `mix dev.bench`.

  The harness measures turnaround transitions (design:
  `docs/development/tooling-consolidation/epic7-bench-design.md`) as
  **semantic** scenarios: every run asserts on counts and sets (modules
  compiled, tests selected, exit status) and merely *records* wall time.
  Timing is never an exit criterion.

  Pipeline for one scenario: resolve the worktree environment
  (`Prismatic.Dev.Env.resolve/1`) → build a `Prismatic.Dev.Bench.Context`
  with the production runner (or an injected one) → `Scenario.execute/2`
  `--repeat` times → one `Prismatic.Dev.Bench.Record` per repeat, written by
  `Prismatic.Dev.Bench.Store`.
  """

  alias Prismatic.Dev.Bench.Context
  alias Prismatic.Dev.Bench.Record
  alias Prismatic.Dev.Bench.Scenario
  alias Prismatic.Dev.Bench.Store
  alias Prismatic.Dev.Env
  alias Prismatic.Dev.Fingerprint

  @typedoc "Per-run result returned to the caller."
  @type run_result :: %{
          record: Record.t(),
          path: String.t() | {:error, String.t()} | nil,
          outcome: Scenario.outcome()
        }

  @doc """
  Resolve the scenario selection: `"all"` or a list of ids (letters or short
  names). Unknown ids are reported, not guessed.
  """
  @spec select([String.t()]) :: {:ok, [module()]} | {:error, String.t()}
  def select(["all"]), do: {:ok, Scenario.all()}

  def select(ids) when is_list(ids) and ids != [] do
    {found, missing} =
      Enum.reduce(ids, {[], []}, fn id, {found, missing} ->
        case Scenario.fetch(id) do
          {:ok, mod} -> {[mod | found], missing}
          :error -> {found, [id | missing]}
        end
      end)

    case missing do
      [] -> {:ok, found |> Enum.reverse() |> Enum.uniq()}
      _ -> {:error, "unknown scenario(s): #{Enum.join(Enum.reverse(missing), ", ")}"}
    end
  end

  def select([]), do: {:error, "no scenario given (use `list`, `all`, or a letter)"}

  @doc "Dry-run plan rows for the selected scenarios."
  @spec plan([module()]) :: [map()]
  def plan(mods), do: Enum.map(mods, &Scenario.plan/1)

  @doc """
  Run the scenarios. Options:

    * `:repeat` — repeats per scenario (default 1)
    * `:runner` — `Context.runner()` override (tests)
    * `:cwd` — directory used to resolve the worktree env (default: cwd)
    * `:timeout_ms` — per-phase deadline
    * `:cache_state` — atom recorded as the observed cache precondition
      (default `:warm`)
    * `:write` — persist records through `Store` (default `true`)
    * `:dir` — record directory override
    * `:cmd` — machine-fact command function for `Record.new/1` (tests)
  """
  @spec run([module()], keyword()) :: {:ok, [run_result()]} | {:error, String.t()}
  def run(mods, opts \\ []) do
    repeat = Keyword.get(opts, :repeat, 1)

    with {:ok, env} <- Env.resolve(Keyword.take(opts, [:cwd])) do
      fingerprint_key = fingerprint_key(env, opts)

      results =
        for mod <- mods, index <- 1..repeat//1 do
          ctx = context(env, opts)
          outcome = Scenario.execute(mod, ctx)
          record = to_record(outcome, env, fingerprint_key, index, repeat, opts)
          path = persist(record, env.repo_root, opts)
          %{record: record, path: path, outcome: outcome}
        end

      {:ok, results}
    end
  end

  @doc """
  Build the execution context for a resolved environment.
  """
  @spec context(Env.t(), keyword()) :: Context.t()
  def context(%Env{} = env, opts \\ []) do
    Context.new(
      [
        repo_root: env.repo_root,
        build_path: env.build_path,
        cache_state: Keyword.get(opts, :cache_state, :warm)
      ]
      |> maybe_put(:runner, Keyword.get(opts, :runner))
      |> maybe_put(:timeout_ms, Keyword.get(opts, :timeout_ms))
    )
  end

  @doc """
  Translate a scenario outcome into a run record.
  """
  @spec to_record(
          Scenario.outcome(),
          Env.t(),
          String.t() | nil,
          pos_integer(),
          pos_integer(),
          keyword()
        ) ::
          Record.t()
  def to_record(outcome, %Env{} = env, fingerprint_key, index, repeat, opts \\ []) do
    ctx = outcome.context

    Record.new(
      %{
        scenario: outcome.scenario,
        repo_sha: env.head_sha,
        base_sha: env.base_sha,
        fingerprint_key: fingerprint_key,
        cache_state: ctx.cache_state,
        artifact_key: Keyword.get(opts, :artifact_key),
        duration_ms: outcome.duration_ms,
        phases: ctx.phases,
        exit_status: outcome.exit_status,
        assertion: outcome.assertion,
        notes: ctx.notes ++ ["repeat #{index}/#{repeat}" | cleanup_notes(outcome.cleanup)]
      }
      |> maybe_put_map(:cmd, Keyword.get(opts, :cmd))
    )
  end

  @doc """
  True when every run's assertion passed.
  """
  @spec all_passed?([run_result()]) :: boolean()
  def all_passed?(results), do: Enum.all?(results, & &1.record.assertion.pass)

  # ── internals ──────────────────────────────────────────────────────────────

  defp fingerprint_key(env, opts) do
    if Keyword.get(opts, :fingerprint, true) do
      Fingerprint.compute(env.repo_root, :dev).key
    end
  end

  defp persist(record, repo_root, opts) do
    if Keyword.get(opts, :write, true) do
      case Store.write(record, repo_root, Keyword.take(opts, [:dir])) do
        {:ok, path} -> path
        {:error, _} = error -> error
      end
    end
  end

  defp cleanup_notes(:ok), do: []
  defp cleanup_notes({:error, reason}), do: ["cleanup failed: #{reason}"]

  defp maybe_put(keyword, _key, nil), do: keyword
  defp maybe_put(keyword, key, value), do: Keyword.put(keyword, key, value)

  defp maybe_put_map(map, _key, nil), do: map
  defp maybe_put_map(map, key, value), do: Map.put(map, key, value)
end
