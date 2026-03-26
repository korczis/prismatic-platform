defmodule Mix.Tasks.Mcp.Stdio do
  @moduledoc """
  Starts the MCP stdio server for Claude Code integration.

  Reads JSON-RPC 2.0 requests from stdin, processes them using
  the Prismatic MCP server, and writes responses to stdout.

  ## Usage

      mix mcp.stdio

  ## Configuration

  Register in `.mcp.json` for Claude Code auto-discovery:

      {
        "mcpServers": {
          "prismatic": {
            "command": "mix",
            "args": ["mcp.stdio"],
            "cwd": "/path/to/prismatic-platform"
          }
        }
      }
  """

  use Mix.Task

  @shortdoc "Start MCP stdio server for Claude Code"

  @impl Mix.Task
  @spec run(list()) :: :ok
  def run(_args) do
    Mix.Task.run("app.start")

    :logger.update_handler_config(:default, %{
      config: %{type: :standard_error}
    })

    Prismatic.MCP.StdioTransport.run()
  end
end
