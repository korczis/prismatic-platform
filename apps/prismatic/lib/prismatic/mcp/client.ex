defmodule Prismatic.MCP.Client do
  @moduledoc """
  MCP Client stub for Blackboard integration.

  This is a temporary stub implementation to allow compilation during the
  mycelial intelligence integration phase. Full MCP client implementation
  will be provided in a future phase.

  ## Status

  **STUB IMPLEMENTATION** - Returns mock data for testing

  ## Production Implementation

  The production implementation will connect to the actual MCP Blackboard
  server and provide real distributed state management.
  """

  @doc """
  Store data in the blackboard.

  ## Stub Behavior

  Returns `{:ok, key}` for any input. Does not actually persist data.
  """
  def store(key, value, opts \\ []) do
    _ = {value, opts}
    {:ok, key}
  end

  @doc """
  Retrieve data from the blackboard.

  ## Stub Behavior

  Returns `{:error, :not_found}` for any key. Does not actually query data.
  """
  def retrieve(key, opts \\ []) do
    _ = {key, opts}
    {:error, :not_found}
  end

  @doc """
  Delete data from the blackboard.

  ## Stub Behavior

  Returns `:ok` for any key. Does not actually delete data.
  """
  def delete(key, opts \\ []) do
    _ = {key, opts}
    :ok
  end

  @doc """
  Query data from the blackboard by pattern.

  ## Stub Behavior

  Returns `{:ok, []}` for any pattern. Does not actually query data.
  """
  def query(pattern, opts \\ []) do
    _ = {pattern, opts}
    {:ok, []}
  end

  @doc """
  Update data in the blackboard.

  ## Stub Behavior

  Returns `{:ok, key}` for any input. Does not actually update data.
  """
  def update(key, value, opts \\ []) do
    _ = {value, opts}
    {:ok, key}
  end
end
