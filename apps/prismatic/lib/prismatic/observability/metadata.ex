defmodule Prismatic.Observability.Metadata do
  @moduledoc """
  Helpers for *propagating* `Logger.metadata/0` across asynchronous
  process boundaries and *bracketing* metadata for the duration of a
  block.

  Vanilla `Task.async/1` and `spawn/1` start a fresh process whose
  `Logger.metadata/0` is empty. Without explicit propagation,
  `request_id`, `trace_id`, `user_id` etc. set by the calling
  pipeline are silently dropped — making async logs orphaned and
  post-incident forensics significantly harder. Audit (2026-05-07)
  found 2 090+ such callsites across the platform.

  The functions here capture the current metadata at call time and
  reinstall it on the spawned process before user code runs.
  """

  @doc """
  Run `fun` with `Logger.metadata/1` enriched by `extra` and restore
  the previous metadata afterwards. Restoration runs in `after`, so
  `fun` raising still restores the parent metadata.
  """
  @spec with_metadata(keyword(), (-> term())) :: term()
  def with_metadata(extra, fun) when is_list(extra) and is_function(fun, 0) do
    previous = Logger.metadata()
    Logger.metadata(extra)

    try do
      fun.()
    after
      Logger.reset_metadata(previous)
    end
  end

  @doc "`Task.async/1` that copies the caller's `Logger.metadata/0` into the spawned process."
  @spec task_async((-> term())) :: Task.t()
  def task_async(fun) when is_function(fun, 0) do
    parent = Logger.metadata()

    Task.async(fn ->
      Logger.metadata(parent)
      fun.()
    end)
  end

  @doc "`Task.Supervisor.async_nolink/3` variant. Same metadata-inheritance contract."
  @spec task_supervisor_async(Supervisor.supervisor(), (-> term())) :: Task.t()
  def task_supervisor_async(supervisor, fun) when is_function(fun, 0) do
    parent = Logger.metadata()

    Task.Supervisor.async_nolink(supervisor, fn ->
      Logger.metadata(parent)
      fun.()
    end)
  end

  @doc """
  Capture the current metadata so it can be passed across a
  non-process boundary (Oban job args, MFA jobs, etc.).
  """
  @spec capture() :: keyword()
  def capture, do: Logger.metadata()

  @doc "Reinstall metadata captured by `capture/0` on the current process."
  @spec restore(keyword()) :: :ok
  def restore(metadata) when is_list(metadata) do
    Logger.metadata(metadata)
    :ok
  end
end
