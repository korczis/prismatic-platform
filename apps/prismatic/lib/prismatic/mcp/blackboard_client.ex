defmodule PrismaticBlackboard.MCP.Client do
  @moduledoc """
  Blackboard-specific MCP Client stub.

  This module provides the same stub functionality as Prismatic.MCP.Client
  but with the namespace expected by the BlackboardAdapter.

  ## Status

  **STUB IMPLEMENTATION** - Delegates to Prismatic.MCP.Client
  """

  defdelegate store(key, value, opts \\ []), to: Prismatic.MCP.Client
  defdelegate retrieve(key, opts \\ []), to: Prismatic.MCP.Client
  defdelegate delete(key, opts \\ []), to: Prismatic.MCP.Client
  defdelegate query(pattern, opts \\ []), to: Prismatic.MCP.Client
  defdelegate update(key, value, opts \\ []), to: Prismatic.MCP.Client
end
