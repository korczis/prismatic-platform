defmodule Prismatic.MCP.Tools.BlackboardBehavior do
  @moduledoc """
  Behavior for MCP Blackboard Tools operations.
  Used for mocking in tests.
  """

  @callback execute_tool(tool_name :: String.t(), params :: map()) ::
              {:ok, map()} | {:error, term()}
end

defmodule Prismatic.MCP.ServerBehavior do
  @moduledoc """
  Behavior for MCP Server operations.
  Used for mocking in tests.
  """

  @callback handle_request(request :: map()) :: map()
  @callback list_tools() :: {:ok, [map()]} | {:error, term()}
  @callback get_server_info(server_name :: String.t()) :: {:ok, map()} | {:error, term()}
end

defmodule PrismaticClaude.McpAutoLoaderBehavior do
  @moduledoc """
  Behavior for MCP Auto Loader operations.
  Used for mocking in tests.
  """

  @callback get_config() :: map()
  @callback get_server_data(server_name :: String.t()) :: {:ok, map()} | {:error, term()}
  @callback health_status() :: map()
  @callback toggle_server(server_name :: String.t(), enabled :: boolean()) :: :ok | {:error, term()}
  @callback reload_server(server_name :: String.t()) :: :ok | {:error, term()}
end

defmodule Prismatic.MCP.ExecutionHistoryBehavior do
  @moduledoc """
  Behavior for MCP Execution History operations.
  Used for mocking in tests.
  """

  @callback list_executions(opts :: keyword()) :: {:ok, [map()]} | {:error, term()}
  @callback get_execution(execution_id :: String.t()) :: {:ok, map()} | {:error, term()}
  @callback add_execution(execution :: map()) :: :ok | {:error, term()}
end
