defmodule Prismatic.MCP.ClientStub do
  @moduledoc """
  MCP Client stub for Blackboard integration (local stub).

  This is a temporary stub implementation to allow compilation during the
  mycelial intelligence integration phase. Full MCP client implementation
  is available in prismatic_mcp/lib/prismatic/mcp/client.ex.

  ## Status

  **STUB IMPLEMENTATION** - Returns mock data for testing locally

  ## Production Implementation

  The production implementation is available via Prismatic.MCP.Client
  in the prismatic_mcp application.
  """

  @typedoc "Blackboard key identifier"
  @type key :: String.t()

  @typedoc "Blackboard value (any serializable term)"
  @type value :: term()

  @typedoc "Options for blackboard operations"
  @type opts :: keyword()

  @typedoc "Query pattern for blackboard search"
  @type pattern :: String.t() | Regex.t()

  @doc """
  Store data in the blackboard.

  ## Stub Behavior

  Returns `{:ok, key}` for any input. Does not actually persist data.
  """
  @spec store(key(), value(), opts()) :: {:ok, key()}
  def store(key, value, opts \\ []) do
    _ = {value, opts}
    {:ok, key}
  end

  @doc """
  Retrieve data from the blackboard.

  ## Stub Behavior

  Returns `{:error, :not_found}` for any key. Does not actually query data.
  """
  @spec retrieve(key(), opts()) :: {:ok, value()} | {:error, :not_found}
  def retrieve(key, opts \\ []) do
    _ = {key, opts}
    {:error, :not_found}
  end

  @doc """
  Delete data from the blackboard.

  ## Stub Behavior

  Returns `:ok` for any key. Does not actually delete data.
  """
  @spec delete(key(), opts()) :: :ok | {:error, term()}
  def delete(key, opts \\ []) do
    _ = {key, opts}
    :ok
  end

  @doc """
  Query data from the blackboard by pattern.

  ## Stub Behavior

  Returns `{:ok, []}` for any pattern. Does not actually query data.
  """
  @spec query(pattern(), opts()) :: {:ok, [value()]} | {:error, term()}
  def query(pattern, opts \\ []) do
    _ = {pattern, opts}
    {:ok, []}
  end

  @doc """
  Update data in the blackboard.

  ## Stub Behavior

  Returns `{:ok, key}` for any input. Does not actually update data.
  """
  @spec update(key(), value(), opts()) :: {:ok, key()} | {:error, term()}
  def update(key, value, opts \\ []) do
    _ = {value, opts}
    {:ok, key}
  end
end
