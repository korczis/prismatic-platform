defmodule PrismaticBlackboard.MCP.Client do
  @moduledoc """
  Blackboard-specific MCP Client stub.

  This module provides the same stub functionality as Prismatic.MCP.ClientStub
  but with the namespace expected by the BlackboardAdapter.

  ## Status

  **STUB IMPLEMENTATION** - Delegates to Prismatic.MCP.ClientStub
  """

  defdelegate store(key, value, opts \\ []), to: Prismatic.MCP.ClientStub
  defdelegate retrieve(key, opts \\ []), to: Prismatic.MCP.ClientStub
  defdelegate delete(key, opts \\ []), to: Prismatic.MCP.ClientStub
  defdelegate query(pattern, opts \\ []), to: Prismatic.MCP.ClientStub
  defdelegate update(key, value, opts \\ []), to: Prismatic.MCP.ClientStub
end
