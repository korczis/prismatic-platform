defmodule Prismatic.Dev.Validation.Evidence do
  @moduledoc """
  Machine-readable evidence records for validation runs.

  Records are written OUTSIDE tracked history — default location is
  `$PRISMATIC_LOG_DIR/dev-validate/` (the WOS per-worktree log dir) with a
  fallback of `<repo>/tmp/dev-validate/` (gitignored). No tracked report files
  are produced on normal runs, per the telemetry requirement of the
  consolidation program.

  Uses the native `JSON` module (Elixir ≥ 1.18) — no Jason dependency, so the
  orchestrator stays buildable before `deps.get`.
  """

  @schema "prismatic.dev.validation-evidence/1"

  @doc """
  Render a run result (from `Prismatic.Dev.Validation.Executor.execute/4`, or
  from `Prismatic.Dev.Validation.run_with_reuse/2` when the run consulted
  `Prismatic.Dev.Validation.Reuse`) plus its plan into the evidence map.

  A reuse-aware `run_result` carries four extra, optional keys surfaced at
  the top level: `:nodes_reused` (node ids served as a HIT), `:tree_sha`
  (the exact tree the run validated), `:head_sha`, `:fingerprint_key` (the
  build fingerprint's key), and `:merge_tree_sha` (merge-mode runs only).
  Absent for a plain `Executor.execute/4` result, in which case each field is
  `nil` (`:nodes_reused` is `[]`).
  """
  @spec render(map(), [tuple()], keyword()) :: map()
  def render(run_result, plan_entries, meta \\ []) do
    %{
      schema: @schema,
      generated_at: DateTime.to_iso8601(DateTime.utc_now()),
      toolchain: toolchain(),
      profile: run_result.profile,
      context: run_result.context,
      scope: run_result.scope,
      plan:
        Enum.map(plan_entries, fn {node, disposition, reason} ->
          %{id: node.id, disposition: disposition, reason: reason, class: node.class}
        end),
      results: run_result.results,
      totals: totals(run_result.results),
      wall_ms: run_result.wall_ms,
      exit_status: run_result.exit_status,
      nodes_reused: Map.get(run_result, :nodes_reused, []),
      tree_sha: Map.get(run_result, :tree_sha),
      head_sha: Map.get(run_result, :head_sha),
      fingerprint_key: Map.get(run_result, :fingerprint_key),
      merge_tree_sha: Map.get(run_result, :merge_tree_sha),
      meta: Map.new(meta)
    }
  end

  @doc """
  Write the evidence map as JSON; returns the written path.
  """
  @spec write(map(), String.t()) :: {:ok, String.t()} | {:error, String.t()}
  def write(evidence, repo_root) do
    dir = evidence_dir(repo_root)

    with :ok <- File.mkdir_p(dir) do
      stamp = evidence.generated_at |> String.replace(~r/[:.]/, "-")
      path = Path.join(dir, "#{stamp}-#{evidence.profile}.json")

      case File.write(path, JSON.encode!(sanitize(evidence))) do
        :ok -> {:ok, path}
        {:error, posix} -> {:error, "cannot write evidence: #{inspect(posix)}"}
      end
    else
      {:error, posix} -> {:error, "cannot create evidence dir #{dir}: #{inspect(posix)}"}
    end
  end

  @doc """
  Encode the evidence map as a JSON string (for `--format json` stdout mode).
  """
  @spec encode(map()) :: String.t()
  def encode(evidence), do: JSON.encode!(sanitize(evidence))

  # ── internals ──────────────────────────────────────────────────────────────

  defp evidence_dir(repo_root) do
    case System.get_env("PRISMATIC_LOG_DIR") do
      nil -> Path.join([repo_root, "tmp", "dev-validate"])
      log_dir -> Path.join(log_dir, "dev-validate")
    end
  end

  defp totals(results) do
    Enum.reduce(
      results,
      %{passed: 0, failed: 0, advisory_failed: 0, timeout: 0, skipped: 0, reused: 0},
      fn result, acc -> Map.update!(acc, result.status, &(&1 + 1)) end
    )
  end

  defp toolchain do
    %{
      elixir: System.version(),
      otp: System.otp_release(),
      os: to_string(elem(:os.type(), 1))
    }
  end

  # JSON.encode!/1 handles maps/lists/binaries/numbers/atoms; tuples and
  # regexes must not leak into the evidence structure.
  defp sanitize(term) when is_map(term) and not is_struct(term) do
    Map.new(term, fn {key, value} -> {key, sanitize(value)} end)
  end

  defp sanitize(term) when is_list(term), do: Enum.map(term, &sanitize/1)
  defp sanitize(%Regex{} = regex), do: regex.source
  defp sanitize(term) when is_tuple(term), do: term |> Tuple.to_list() |> sanitize()
  defp sanitize(term), do: term
end
