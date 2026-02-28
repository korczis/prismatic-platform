defmodule PrismaticClaude.McpAutoLoaderMock do
  @moduledoc """
  Mock implementation of McpAutoLoader for testing purposes.

  Provides stub implementations of all McpAutoLoader functions
  to prevent undefined function warnings in test environment.
  """

  @doc "Toggle server enabled/disabled state"
  def toggle_server(_server_name, _enabled), do: {:ok, :toggled}

  @doc "Load a specific MCP server"
  def load_server(_server_name), do: {:ok, :loaded}

  @doc "Load all enabled MCP servers"
  def load_all(_opts \\ []), do: {:ok, []}

  @doc "Get MCP configuration"
  def get_config do
    %{
      "mcpServers" => %{
        "prismatic-mcp" => %{
          "command" => "npx",
          "args" => ["-y", "@prismatic/mcp-server"],
          "env" => %{}
        },
        "context7" => %{
          "command" => "npx",
          "args" => ["-y", "@context7/mcp-server"],
          "env" => %{}
        }
      }
    }
  end

  @doc "Get health status of all servers"
  def health_status do
    %{
      "prismatic-mcp" => :healthy,
      "context7" => :healthy,
      "github" => :degraded,
      "postgres" => :not_loaded
    }
  end

  @doc "List all configured servers"
  def list_servers do
    [
      %{
        name: "prismatic-mcp",
        status: :healthy,
        enabled: true,
        priority: 1,
        tools_count: 27
      },
      %{
        name: "context7",
        status: :healthy,
        enabled: true,
        priority: 2,
        tools_count: 8
      }
    ]
  end

  @doc "Get server status"
  def status do
    %{
      loaded_servers: ["prismatic-mcp", "context7", "github"],
      failed_servers: [],
      total_tools: 27,
      health_status: :healthy
    }
  end

  @doc "Reload configuration from file"
  def reload_config, do: :ok
end
