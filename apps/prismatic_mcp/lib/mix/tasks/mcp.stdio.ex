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

  ## Recursion guards

  A stdio server never starts another one:

    * this task sets `PRISMATIC_MCP_STDIO_PARENT` and refuses to boot when it is
      already set (it was started from inside another stdio server);
    * `MCP_STDIO_MODE=1` keeps `Prismatic.MCP.AutoBootOrchestrator` dormant;
    * `Prismatic.MCP.ServerManager.start_server/1` refuses configs that would launch
      `mix mcp.stdio` / `mix mcp.serve`.
  """

  use Mix.Task

  @shortdoc "Start MCP stdio server for Claude Code"

  # Set to the OS pid of the running stdio server; inherited by every process it spawns.
  @parent_env "PRISMATIC_MCP_STDIO_PARENT"

  @impl Mix.Task
  @spec run(list()) :: :ok
  def run(_args) do
    # Why: a stdio server started from inside another stdio server is never legitimate.
    # It is how the 2026-10-06 runaway tree formed (each server's AutoBootOrchestrator
    # spawned `mix mcp.stdio` again). Refusing here bounds the depth at one regardless
    # of which code path tries the spawn. This must run before `app.start`.
    case nested_parent(System.get_env(@parent_env)) do
      nil ->
        :ok

      parent ->
        Mix.raise(
          "mix mcp.stdio refused: already running inside mcp.stdio server OS pid #{parent} " <>
            "(#{@parent_env} is set). A stdio MCP server must be started by an MCP client, " <>
            "never by another stdio server."
        )
    end

    System.put_env(@parent_env, System.pid())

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

  @doc """
  Returns the parent stdio server's OS pid when this invocation is nested inside one,
  given the value of `PRISMATIC_MCP_STDIO_PARENT`, or `nil` when it is a top-level start.
  """
  @spec nested_parent(String.t() | nil) :: String.t() | nil
  def nested_parent(nil), do: nil
  def nested_parent(""), do: nil
  def nested_parent(parent) when is_binary(parent), do: parent
end
