defmodule Prismatic.Dev.Validation.Executor do
  @moduledoc """
  Executes a validation plan and produces the evidence record.

  Semantics:

    * nodes run sequentially in plan order (deterministic; bounded-concurrency
      scheduling belongs to the Runner capability of a later epic);
    * a `:blocking` node failure marks the run failed, and every node that
      transitively `requires` the failed node is skipped with reason
      `dependency failed`; independent nodes still run so one invocation
      yields maximal information (`fail_fast: true` stops at the first
      blocking failure instead);
    * an `:advisory` node failure is recorded but does not affect exit status;
    * every node result carries its explicit identity
      (`id`, `impl_version`, `fingerprint_inputs`) so a later epic can cache
      node results without redesigning the graph.
  """

  alias Prismatic.Dev.Validation.{Graph, Node, PortRunner, Scope}

  @typedoc "Result of one executed (or skipped) node."
  @type node_result :: %{
          id: atom(),
          status: :passed | :failed | :advisory_failed | :timeout | :skipped,
          class: Node.class(),
          reason: String.t() | nil,
          duration_ms: non_neg_integer(),
          exit_code: integer() | nil,
          output_tail: String.t() | nil,
          impl_version: String.t(),
          fingerprint_inputs: [atom()],
          absorbed_from: [String.t()]
        }

  @typedoc "Result of a full run."
  @type run_result :: %{
          profile: Node.profile(),
          context: String.t(),
          scope: map(),
          results: [node_result()],
          wall_ms: non_neg_integer(),
          exit_status: 0 | 1
        }

  @doc """
  Execute the plan produced by `Prismatic.Dev.Validation.Graph.plan/3`.

  Options:

    * `:repo_root` (required) — where commands run
    * `:context` — free-form execution-context label (`"developer"`,
      `"precommit"`, `"prepush"`, `"local-ci"`, `"gitlab-ci"`); recorded in
      evidence only, never changes semantics
    * `:fail_fast` — stop at first blocking failure (default `false`)
    * `:io` — a function `(String.t() -> any())` for progress lines
      (default `IO.puts/1`)
  """
  @spec execute([Graph.plan_entry()], Node.profile(), Scope.t(), keyword()) :: run_result()
  def execute(entries, profile, %Scope{} = scope, opts) do
    repo_root = Keyword.fetch!(opts, :repo_root)
    io = Keyword.get(opts, :io, &IO.puts/1)
    fail_fast = Keyword.get(opts, :fail_fast, false)
    started = System.monotonic_time(:millisecond)

    {results, _failed_ids, _halted} =
      Enum.reduce(entries, {[], MapSet.new(), false}, fn
        {node, :skipped, reason}, {acc, failed, halted} ->
          {[skipped_result(node, reason) | acc], failed, halted}

        {node, :selected, _reason}, {acc, failed, halted} ->
          cond do
            halted ->
              {[
                 skipped_result(node, "run halted by earlier blocking failure (--fail-fast)")
                 | acc
               ], failed, halted}

            blocked_by_dependency?(node, failed) ->
              {[
                 skipped_result(
                   node,
                   "dependency failed: #{inspect(blocking_deps(node, failed))}"
                 )
                 | acc
               ], failed, halted}

            true ->
              result = run_node(node, repo_root, io)

              failed =
                if result.status in [:failed, :timeout],
                  do: MapSet.put(failed, node.id),
                  else: failed

              halted = halted or (fail_fast and result.status in [:failed, :timeout])
              {[result | acc], failed, halted}
          end
      end)

    results = Enum.reverse(results)

    blocking_failure? =
      Enum.any?(results, &(&1.status in [:failed, :timeout] and &1.class == :blocking))

    %{
      profile: profile,
      context: Keyword.get(opts, :context, "developer"),
      scope: scope_summary(scope),
      results: results,
      wall_ms: System.monotonic_time(:millisecond) - started,
      exit_status: if(blocking_failure?, do: 1, else: 0)
    }
  end

  # ── internals ──────────────────────────────────────────────────────────────

  defp blocked_by_dependency?(node, failed), do: blocking_deps(node, failed) != []

  defp blocking_deps(node, failed), do: Enum.filter(node.requires, &MapSet.member?(failed, &1))

  defp skipped_result(node, reason) do
    %{
      id: node.id,
      status: :skipped,
      class: node.class,
      reason: reason,
      duration_ms: 0,
      exit_code: nil,
      output_tail: nil,
      impl_version: node.impl_version,
      fingerprint_inputs: node.fingerprint_inputs,
      absorbed_from: node.absorbed_from
    }
  end

  defp run_node(node, repo_root, io) do
    io.("→ #{node.id} — #{node.description}")
    started = System.monotonic_time(:millisecond)
    outcome = dispatch(node, repo_root)
    duration = System.monotonic_time(:millisecond) - started

    {status, exit_code, output} =
      case outcome do
        {:ok, out, 0} -> {:passed, 0, out}
        {:ok, out, code} -> {failure_status(node), code, out}
        {:timeout, out} -> {:timeout, nil, out}
        {:fun_ok, out} -> {:passed, 0, out}
        {:fun_error, out} -> {failure_status(node), 1, out}
      end

    case status do
      :passed -> io.("  ✓ #{node.id} (#{duration} ms)")
      :timeout -> io.("  ✗ #{node.id} TIMEOUT after #{duration} ms")
      _failed -> io.("  ✗ #{node.id} failed (exit #{inspect(exit_code)}, #{duration} ms)")
    end

    %{
      id: node.id,
      status: status,
      class: node.class,
      reason: nil,
      duration_ms: duration,
      exit_code: exit_code,
      output_tail: output,
      impl_version: node.impl_version,
      fingerprint_inputs: node.fingerprint_inputs,
      absorbed_from: node.absorbed_from
    }
  end

  defp failure_status(%Node{class: :advisory}), do: :advisory_failed
  defp failure_status(%Node{class: :blocking}), do: :failed

  defp dispatch(%Node{command: {:mix, args}} = node, repo_root) do
    PortRunner.run("mix", args, repo_root, node.env, node.timeout_ms)
  end

  defp dispatch(%Node{command: {:shell, [executable | args]}} = node, repo_root) do
    PortRunner.run(executable, args, repo_root, node.env, node.timeout_ms)
  end

  defp dispatch(%Node{command: {:fun, module, function}}, repo_root) do
    case apply(module, function, [repo_root]) do
      :ok -> {:fun_ok, ""}
      {:error, message} when is_binary(message) -> {:fun_error, message}
    end
  end

  defp scope_summary(%Scope{} = scope) do
    %{
      mode: inspect(scope.mode),
      changed_files: length(scope.changed_files),
      owning_apps: scope.owning_apps,
      affected_apps: length(scope.affected_apps),
      root_invalidated: scope.root_invalidated?,
      why: Enum.take(scope.why, 20)
    }
  end
end
