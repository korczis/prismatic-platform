defmodule Prismatic.Dev.Validation do
  @moduledoc """
  Public API of the canonical validation graph.

  The single implementation behind every validation caller — developer CLI,
  worktree commands, hooks, local CI, GitLab CI:

      canonical repository validation graph
                 |
      +----------+-----------+
      |          |           |
   developer  local runner  GitLab CI

  Profiles are cumulative (`:fast ⊂ :standard ⊂ :merge ⊂ :full`); their node
  membership is defined once, in `Prismatic.Dev.Validation.Profiles`. No
  caller may privately redefine profile meaning. `RELEASE` is deferred:
  deployment validation is owned by the three-phase deploy doctrine
  (`.aiad/policies/production-validation-doctrine.policy.md`) and is unified
  in a later epic of the consolidation program.

  Typical entry points:

      # plan only (no side effects, deterministic)
      {:ok, plan, scope} = Prismatic.Dev.Validation.plan(:fast, repo_root: root)

      # full run
      {:ok, evidence} = Prismatic.Dev.Validation.run(:standard, repo_root: root)

  CLI: `mix dev.validate` (see `Mix.Tasks.Dev.Validate`).
  """

  alias Prismatic.Dev.Validation.{Evidence, Executor, Graph, Reuse, Scope}

  @typedoc "Validation profile."
  @type profile :: :fast | :standard | :merge | :full

  @doc """
  Resolve scope and build the deterministic plan for a profile.

  Options: `:repo_root` (required), `:mode` (`:staged` default,
  `{:base, sha}`, or `{:merge, sha}`), `:changed_files` (explicit override),
  `:skip_tests`, `:only` (list of node ids), `:with` (list of node ids),
  `:nodes` (registry override — test seam, real callers omit it).
  """
  @spec plan(profile(), keyword()) ::
          {:ok, [Graph.plan_entry()], Scope.t()} | {:error, String.t()}
  def plan(profile, opts) do
    repo_root = Keyword.fetch!(opts, :repo_root)

    with :ok <- validate_profile(profile),
         :ok <- Graph.validate_registry(),
         {:ok, scope} <- Scope.resolve(repo_root, Keyword.take(opts, [:mode, :changed_files])),
         {:ok, entries} <-
           Graph.plan(profile, scope, Keyword.take(opts, [:skip_tests, :only, :with, :nodes])) do
      {:ok, entries, scope}
    end
  end

  @doc """
  `plan/2`, plus the reuse decision for every selected node
  (`Prismatic.Dev.Validation.Reuse.decide/4`) — HIT/cached-failure/RUN against
  `Prismatic.Dev.Cache.ResultCache`, without executing anything.

  Accepts every option `plan/2` does, plus `:context` (execution-context
  label; default `"developer"`), `:reuse` (`false` disables lookups) and
  `:fingerprint` (a precomputed `Prismatic.Dev.Fingerprint.t/0`, otherwise
  computed here).
  """
  @spec plan_with_reuse(profile(), keyword()) ::
          {:ok, [Graph.plan_entry()], Scope.t(), Reuse.t()} | {:error, String.t()}
  def plan_with_reuse(profile, opts), do: Reuse.plan(profile, opts)

  @doc """
  Plan and execute a profile; writes an evidence record and returns it.

  Every selected node's result is first checked against
  `Prismatic.Dev.Validation.Reuse` (`plan_with_reuse/2`): a HIT is recorded in
  evidence as `status: :reused` and never executed; a cached failure or a miss
  runs exactly as `Prismatic.Dev.Validation.Executor` would on its own. A node
  that actually ran has its outcome persisted back via `Reuse.record/3` so the
  next identical run reuses it. Passing `reuse: false` (or an unknown
  `:context`) disables lookups: every selected node executes, matching plain
  `Executor.execute/4` behavior exactly.

  Options: everything `plan/2` and `plan_with_reuse/2` accept, plus
  `:fail_fast`, `:io` (progress printer), `:write_evidence` (default `true`).
  """
  @spec run(profile(), keyword()) :: {:ok, map()} | {:error, String.t()}
  def run(profile, opts) do
    repo_root = Keyword.fetch!(opts, :repo_root)

    with {:ok, entries, scope, reuse} <- plan_with_reuse(profile, opts) do
      io = Keyword.get(opts, :io, &IO.puts/1)
      run_result = execute_with_reuse(entries, profile, scope, reuse, opts, io)
      evidence = Evidence.render(run_result, entries)

      evidence =
        if Keyword.get(opts, :write_evidence, true) do
          case Evidence.write(evidence, repo_root) do
            {:ok, path} -> Map.put(evidence, :evidence_path, path)
            {:error, _reason} -> evidence
          end
        else
          evidence
        end

      {:ok, evidence}
    end
  end

  @doc """
  Parse a profile name.

  ## Examples

      iex> Prismatic.Dev.Validation.parse_profile("fast")
      {:ok, :fast}

      iex> Prismatic.Dev.Validation.parse_profile("bogus")
      {:error, "unknown profile \\"bogus\\" (expected fast|standard|merge|full)"}
  """
  @spec parse_profile(String.t()) :: {:ok, profile()} | {:error, String.t()}
  def parse_profile("fast"), do: {:ok, :fast}
  def parse_profile("standard"), do: {:ok, :standard}
  def parse_profile("merge"), do: {:ok, :merge}
  def parse_profile("full"), do: {:ok, :full}

  def parse_profile(other) when is_binary(other) do
    {:error, "unknown profile #{inspect(other)} (expected fast|standard|merge|full)"}
  end

  defp validate_profile(profile) when profile in [:fast, :standard, :merge, :full], do: :ok

  defp validate_profile(other) do
    {:error, "unknown profile #{inspect(other)} (expected fast|standard|merge|full)"}
  end

  # ── reuse-aware execution ───────────────────────────────────────────────────

  # HIT nodes are replaced with a no-op :fun command before reaching
  # Executor, so its own dependency-propagation / fail-fast bookkeeping stays
  # exactly as tested (a HIT counts as non-blocking for downstream nodes,
  # same as a pass) — Executor.ex is not modified. This wrapper then
  # relabels those specific results :reused, attaches their fingerprint key,
  # prints its own [HIT ]/[RUN ] progress line (Executor's own line for the
  # substituted node is suppressed), and persists every node that actually
  # ran via Reuse.record/3.
  defp execute_with_reuse(entries, profile, scope, reuse, opts, io) do
    # `Reuse.hit_ids/1` reads `reuse.decisions`, which `Reuse.decide/4` builds
    # from `Graph.selected(entries)` — the same `:selected` filter applied
    # here — so this is exactly the ids this call's own `entries` would
    # produce, not a broader set from some other plan.
    hit_ids = MapSet.new(Reuse.hit_ids(reuse))

    Enum.each(entries, &print_decision(&1, reuse, io))

    substituted =
      Enum.map(entries, fn
        {node, :selected, reason} ->
          if MapSet.member?(hit_ids, node.id) do
            {%{node | command: {:fun, __MODULE__, :noop}}, :selected, reason}
          else
            {node, :selected, reason}
          end

        entry ->
          entry
      end)

    inner_opts =
      opts
      |> Keyword.put(:io, fn _line -> :ok end)
      |> Keyword.put(:repo_root, Keyword.fetch!(opts, :repo_root))

    run_result = Executor.execute(substituted, profile, scope, inner_opts)
    by_id = Map.new(entries, fn {node, _disposition, _reason} -> {node.id, node} end)

    results =
      Enum.map(run_result.results, fn result ->
        finalize_result(result, Map.fetch!(by_id, result.id), result.id in hit_ids, reuse)
      end)

    run_result
    |> Map.put(:results, results)
    |> Map.put(:nodes_reused, MapSet.to_list(hit_ids))
    |> Map.put(:tree_sha, reuse.ctx.tree)
    |> Map.put(:head_sha, reuse.ctx.head_sha)
    |> Map.put(:fingerprint_key, reuse.ctx.fingerprint.key)
    |> Map.put(:merge_tree_sha, reuse.ctx.merge_tree)
  end

  defp finalize_result(result, _node, true, reuse) do
    {:hit, record, _reason} = Reuse.decision(reuse, result.id)

    result
    |> Map.put(:status, :reused)
    |> Map.put(:exit_code, 0)
    |> Map.put(:fingerprint_key, record.input_fingerprint)
  end

  defp finalize_result(result, node, false, reuse) do
    if result.status in [:passed, :failed] do
      Reuse.record(reuse, node, %{status: result.status})
    end

    Map.put(result, :fingerprint_key, Map.get(reuse.keys, result.id))
  end

  defp print_decision({node, :selected, _reason}, reuse, io) do
    case Reuse.decision(reuse, node.id) do
      {:hit, _record, reason} -> io.("[HIT ] #{node.id} — #{reason}")
      {:cached_failure, _record, reason} -> io.("[RUN ] #{node.id} — #{reason}")
      {:run, reason} -> io.("[RUN ] #{node.id} — #{reason}")
    end
  end

  defp print_decision(_entry, _reuse, _io), do: :ok

  @doc false
  # In-process no-op standing in for a HIT node inside Executor's plan so its
  # dependency-propagation logic treats a reused node exactly like a pass.
  @spec noop(String.t()) :: :ok
  def noop(_repo_root), do: :ok
end
