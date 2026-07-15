defmodule Prismatic.Singularity.TestRunner do
  @moduledoc """
  Canonical bounded runner for a shell command (e.g. `mix test <path>`), shared by the
  epistemic-maintenance adapters (ADR-025 §43 reuse — one canonical runner, not N copies).

  The command runs inside a supervised, UNLINKED task (`Task.Supervisor.async_nolink`) with a
  hard time bound. Consequences:

  - A hanging command (deadlock, infinite loop, blocked receive) is shut down at `:timeout_ms`
    and reported as a synthetic non-zero result, so it can never block the caller (§41).
  - A crashing command (any exception, exit, or throw — e.g. a missing executable makes
    `System.cmd/3` raise) is isolated by `async_nolink` and surfaced as `{:exit, reason}`, so it
    never propagates to or crashes the caller (no catch-all rescue needed → ZERO-compliant).

  ## Known limitation (recorded finding — deferred to the Executor phase)

  On timeout the BEAM task is `:brutal_kill`ed, but the underlying OS subprocess spawned by
  `System.cmd/3` is NOT guaranteed to be terminated (Erlang port-vs-OS-process gotcha). Fully
  reaping the OS process requires Port-based execution with the os_pid; that is out of scope for
  this bounded wrapper and belongs to the Executor. Treat a timeout result as "OS work may
  still be running".

  ## Provenance

  `Prismatic.Auto.Executor` passes `System.cmd(..., timeout: ...)`, but `System.cmd/3` has no
  `:timeout` option — it is silently ignored, so that runner is NOT actually bounded and its
  `rescue RuntimeError` "timeout" clause is dead code. This module is the corrected replacement
  (recorded as a finding in the subsystem inventory).
  """

  @default_timeout_ms 300_000
  @default_supervisor Prismatic.TaskSupervisor

  @type command :: (-> {String.t(), non_neg_integer()})

  @doc """
  Runs `command` (a 0-arity fun returning `{output, exit_code}`) under a hard time bound.

  Options:
    - `:timeout_ms` - hard bound in ms (default #{@default_timeout_ms}).
    - `:supervisor` - `Task.Supervisor` name/pid to run under (default `Prismatic.TaskSupervisor`).
  """
  @spec run(command(), keyword()) :: {String.t(), non_neg_integer()}
  def run(command, opts \\ []) when is_function(command, 0) do
    timeout_ms = Keyword.get(opts, :timeout_ms, @default_timeout_ms)
    supervisor = Keyword.get(opts, :supervisor, @default_supervisor)

    task = Task.Supervisor.async_nolink(supervisor, command)

    case Task.yield(task, timeout_ms) || Task.shutdown(task, :brutal_kill) do
      {:ok, {output, code}} when is_binary(output) and is_integer(code) ->
        {output, code}

      {:ok, other} ->
        {"[TestRunner] unexpected runner result: #{inspect(other)}", 1}

      {:exit, reason} ->
        {"[TestRunner] command crashed: #{inspect(reason)}", 1}

      nil ->
        {"[TestRunner] command timed out after #{timeout_ms}ms", 1}
    end
  end
end
