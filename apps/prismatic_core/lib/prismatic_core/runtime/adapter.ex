defmodule Prismatic.Runtime.Adapter do
  @moduledoc """
  Runtime adapter for MCP orchestration and step tracking.

  This module provides runtime step tracking capabilities for prismatic_mcp
  and other applications without creating circular dependencies.

  The current implementation uses debug logging to track step lifecycle events,
  which provides sufficient visibility for development and debugging without
  requiring complex state management or persistence.

  This design eliminates potential circular dependency issues that could arise
  from a more complex implementation while still providing the interface
  needed by consuming applications.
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
