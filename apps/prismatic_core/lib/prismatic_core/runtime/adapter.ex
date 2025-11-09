defmodule Prismatic.Runtime.Adapter do
  @moduledoc """
  Runtime adapter stub for MCP orchestration.

  This module provides the interface needed by prismatic_mcp without
  creating circular dependencies. The actual implementation should be
  moved here from apps/prismatic/lib/prismatic/runtime/adapter.ex in a future
  refactoring to resolve the architectural dependency cycle.

  TODO(PLAT-2042): Move full Runtime.Adapter implementation from prismatic app
  to eliminate circular dependency (prismatic -> prismatic_mcp -> prismatic).
  """

  @doc """
  Record that a step has been enqueued.
  """
  @spec step_enqueued(String.t(), String.t(), String.t(), map(), keyword()) :: :ok
  def step_enqueued(agent_id, execution_id, step_id, params, opts \\ []) do
    require Logger
    Logger.debug("Runtime.Adapter.step_enqueued: #{agent_id}/#{execution_id}/#{step_id}")
    Logger.debug("  params: #{inspect(params)}")
    Logger.debug("  opts: #{inspect(opts)}")
    :ok
  end

  @doc """
  Record that a step has been started.
  """
  @spec step_started(String.t(), String.t(), String.t(), map(), keyword()) :: :ok
  def step_started(agent_id, execution_id, step_id, params, opts \\ []) do
    require Logger
    Logger.debug("Runtime.Adapter.step_started: #{agent_id}/#{execution_id}/#{step_id}")
    Logger.debug("  params: #{inspect(params)}")
    Logger.debug("  opts: #{inspect(opts)}")
    :ok
  end

  @doc """
  Record that a step has finished.
  """
  @spec step_finished(String.t(), String.t(), String.t(), map(), map(), keyword(), map()) :: :ok
  def step_finished(agent_id, execution_id, step_id, params, result, opts \\ [], metadata \\ %{}) do
    require Logger
    Logger.debug("Runtime.Adapter.step_finished: #{agent_id}/#{execution_id}/#{step_id}")
    Logger.debug("  params: #{inspect(params)}")
    Logger.debug("  result: #{inspect(result)}")
    Logger.debug("  opts: #{inspect(opts)}")
    Logger.debug("  metadata: #{inspect(metadata)}")
    :ok
  end

  @doc """
  Record that a step has failed.
  """
  @spec step_failed(String.t(), String.t(), String.t(), map(), map(), keyword()) :: :ok
  def step_failed(agent_id, execution_id, step_id, params, error, opts \\ []) do
    require Logger
    Logger.debug("Runtime.Adapter.step_failed: #{agent_id}/#{execution_id}/#{step_id}")
    Logger.debug("  params: #{inspect(params)}")
    Logger.debug("  error: #{inspect(error)}")
    Logger.debug("  opts: #{inspect(opts)}")
    :ok
  end

  @doc """
  Record that a step is being retried.
  """
  @spec step_retry(String.t(), String.t(), String.t(), map(), map(), keyword(), map()) :: :ok
  def step_retry(agent_id, execution_id, step_id, params, error, opts \\ [], metadata \\ %{}) do
    require Logger
    Logger.debug("Runtime.Adapter.step_retry: #{agent_id}/#{execution_id}/#{step_id}")
    Logger.debug("  params: #{inspect(params)}")
    Logger.debug("  error: #{inspect(error)}")
    Logger.debug("  opts: #{inspect(opts)}")
    Logger.debug("  metadata: #{inspect(metadata)}")
    :ok
  end
end
