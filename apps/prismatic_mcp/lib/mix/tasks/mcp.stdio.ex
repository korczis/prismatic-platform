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

    # Why: stdout is the JSON-RPC channel. The boot logs hundreds of lines, and the
    # console formatter's trailing ANSI reset lands in front of the `initialize`
    # response, so the client cannot parse it and times out. This must run before
    # `app.start`.
    :ok = redirect_logger_to_stderr()

    Mix.Task.run("app.start")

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

  @doc """
  Moves the `:default` logger handler from stdout to stderr, now and across `app.start`.

  `app.start` stops Logger and starts it again, and the restart re-installs `:default`
  from `config :logger, :default_handler`, so the stderr type is written into that env.
  The live handler is swapped as well: `logger_std_h` rejects a runtime change of
  `type` (`:illegal_config_change`), so it is removed and added again with its level,
  formatter and filters. Returns `:ok` when there is no `:default` handler or it
  already writes to stderr.
  """
  @spec redirect_logger_to_stderr() :: :ok | {:error, term()}
  def redirect_logger_to_stderr do
    # `config :logger, :default_handler, false` disables the handler; leave that alone.
    with handler_env when is_list(handler_env) <-
           Application.get_env(:logger, :default_handler, []) do
      config = handler_env |> Keyword.get(:config, []) |> Keyword.put(:type, :standard_error)
      Application.put_env(:logger, :default_handler, Keyword.put(handler_env, :config, config))
    end

    case :logger.get_handler_config(:default) do
      {:ok, %{module: :logger_std_h, config: %{type: :standard_io} = config} = handler} ->
        with :ok <- :logger.remove_handler(:default) do
          :logger.add_handler(:default, :logger_std_h, %{
            handler
            | config: %{config | type: :standard_error}
          })
        end

      _ ->
        :ok
    end
  end
end
