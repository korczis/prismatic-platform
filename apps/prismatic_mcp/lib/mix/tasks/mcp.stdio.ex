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
    # Why: each `mix mcp.stdio` invocation boots the full umbrella OTP app.
    # Without this signal every spawn opens its own Repo pool (5+ connections
    # per repo × 6 repos = 30 connections per stdio process). Claude Code may
    # spawn many of these across sessions; without bounded pool we exhaust
    # Postgres max_connections=100 in seconds. Runtime config reads this env
    # and forces pool_size=1 for Prismatic.Repo when set.
    System.put_env("MCP_STDIO_MODE", "1")

    Mix.Task.run("app.start")

    :logger.update_handler_config(:default, %{
      config: %{type: :standard_error}
    })

    # Why: when the parent (Claude Code) dies cleanly it closes our stdin
    # and StdioTransport.run/0's `IO.read/2` returns :eof. That is the
    # *primary* anti-orphan path. The watchdog below is the unconditional
    # fallback for SIGKILLed parents and PTY double-close races on macOS:
    # it polls PPID and halts the BEAM the instant the parent disappears,
    # so we cannot accumulate orphans regardless of stdin behavior.
    Prismatic.MCP.ParentWatchdog.start()

    Prismatic.MCP.StdioTransport.run()
  end
end
