# credo:disable-for-this-file Credo.Check.Warning.IoInspectInProduction
# Why: IEx-only dev helpers (per @moduledoc) — IO.inspect is the user-facing inspection.
if Mix.env() == :dev do
  # credo:disable-for-this-file Credo.Check.Warning.IoPutsInProduction
  # Why: IEx helper module — stdout output to REPL is intentional.
  defmodule Prismatic.MCP.IExHelpers do
    @moduledoc """
    IEx helper functions for MCP development and testing.

    Available in development environment only. Import in IEx:

        iex> import Prismatic.MCP.IExHelpers

    ## Functions

    - `mcp_info/0` - Show MCP configuration
    - `mcp_manifest/0` - Generate and display system manifest
    - `mcp_state/0` - Get current runtime state
    - `mcp_state/1` - Get state with scope (`:system`, `:blackboard`, `:agents`, etc.)
    - `mcp_tools/0` - List all available tools
    - `mcp_tool/1` - Get specific tool definition
    - `mcp_exec/2` - Execute a tool
    - `mcp_exec_dry/2` - Dry run execution (show plan)
    - `mcp_reset_rate_limit/1` - Reset rate limit for identifier
    - `mcp_rate_stats/0` - Show rate limiter statistics

    ## Examples

        # Show configuration
        iex> mcp_info()

        # Get system state
        iex> mcp_state()

        # Get specific scope
        iex> mcp_state(:system)

        # List tools
        iex> mcp_tools()

        # Get tool details
        iex> mcp_tool("blackboard.list")

        # Execute tool
        iex> mcp_exec("system.health", %{})

        # Dry run
        iex> mcp_exec_dry("blackboard.list", %{limit: 10})
    """

    alias Prismatic.MCP.{Executor, Manifest, RateLimiter, State, Tools}

    @doc """
    Show MCP configuration.
    """
    @spec mcp_info() :: term()
    def mcp_info do
      config = Application.get_env(:prismatic, :mcp, [])

      IO.puts("\n#{IO.ANSI.cyan()}MCP Configuration#{IO.ANSI.reset()}")
      # credo:disable-for-next-line Credo.Check.Warning.IoInspect
      IO.inspect(config, pretty: true, width: 80)
      IO.puts("")
    end

    @doc """
    Generate and display system manifest.
    """
    @spec mcp_manifest() :: term()
    def mcp_manifest do
      manifest = Manifest.generate()

      IO.puts("\n#{IO.ANSI.cyan()}System Manifest#{IO.ANSI.reset()}")
      # credo:disable-for-next-line Credo.Check.Warning.IoInspect
      IO.inspect(manifest, pretty: true, width: 80, limit: :infinity)
      IO.puts("")

      manifest
    end

    @doc """
    Get current runtime state (all scopes).
    """
    @spec mcp_state() :: term()
    def mcp_state do
      case State.snapshot() do
        {:ok, state} ->
          IO.puts("\n#{IO.ANSI.cyan()}Runtime State#{IO.ANSI.reset()}")
          # credo:disable-for-next-line Credo.Check.Warning.IoInspect
          IO.inspect(state, pretty: true, width: 80, limit: :infinity)
          IO.puts("")
          state

        {:error, reason} ->
          IO.puts("#{IO.ANSI.red()}Error: #{inspect(reason)}#{IO.ANSI.reset()}")
          {:error, reason}
      end
    end

    @doc """
    Get runtime state for specific scope.

    ## Scopes

    - `:all` - All sections (default)
    - `:system` - System metrics only
    - `:blackboard` - Blackboard state
    - `:agents` - Agent status
    - `:storage` - Storage adapters
    - `:llm` - LLM providers

    ## Examples

        iex> mcp_state(:system)
        iex> mcp_state(:blackboard)
    """
    @spec mcp_state(term()) :: term()
    def mcp_state(scope) when is_atom(scope) do
      case State.snapshot(scope: scope) do
        {:ok, state} ->
          IO.puts("\n#{IO.ANSI.cyan()}Runtime State (#{scope})#{IO.ANSI.reset()}")
          # credo:disable-for-next-line Credo.Check.Warning.IoInspect
          IO.inspect(state, pretty: true, width: 80, limit: :infinity)
          IO.puts("")
          state

        {:error, reason} ->
          IO.puts("#{IO.ANSI.red()}Error: #{inspect(reason)}#{IO.ANSI.reset()}")
          {:error, reason}
      end
    end

    @doc """
    List all available MCP tools.
    """
    @spec mcp_tools() :: term()
    def mcp_tools do
      tools = Tools.registry()

      IO.puts("\n#{IO.ANSI.cyan()}Available Tools (#{length(tools)})#{IO.ANSI.reset()}\n")

      by_category = Enum.group_by(tools, & &1.category)

      for {category, category_tools} <- Enum.sort(by_category) do
        IO.puts("#{IO.ANSI.yellow()}#{String.capitalize(category)}:#{IO.ANSI.reset()}")

        for tool <- Enum.sort_by(category_tools, & &1.name) do
          auth = if tool.requires_auth, do: "🔒", else: "  "
          exec = if tool.requires_exec_permission, do: "⚡", else: "  "
          IO.puts("  #{auth}#{exec} #{tool.name}")
          IO.puts("      #{IO.ANSI.faint()}#{tool.description}#{IO.ANSI.reset()}")
        end

        IO.puts("")
      end

      tools
    end

    @doc """
    Get specific tool definition.

    ## Examples

        iex> mcp_tool("blackboard.list")
        iex> mcp_tool("system.health")
    """
    @spec mcp_tool(term()) :: term()
    def mcp_tool(tool_name) do
      case Tools.get_tool(tool_name) do
        {:ok, tool} ->
          IO.puts("\n#{IO.ANSI.cyan()}Tool: #{tool_name}#{IO.ANSI.reset()}")
          # credo:disable-for-next-line Credo.Check.Warning.IoInspect
          IO.inspect(tool, pretty: true, width: 80, limit: :infinity)
          IO.puts("")
          tool

        {:error, :not_found} ->
          IO.puts("#{IO.ANSI.red()}Tool not found: #{tool_name}#{IO.ANSI.reset()}")
          {:error, :not_found}
      end
    end

    @doc """
    Execute MCP tool.

    ## Examples

        iex> mcp_exec("system.health", %{})
        iex> mcp_exec("blackboard.list", %{limit: 10})
        iex> mcp_exec("agent.ping", %{agent_id: "agent_123"})
    """
    @spec mcp_exec(term(), term()) :: term()
    def mcp_exec(tool_name, args \\ %{}) do
      IO.puts("\n#{IO.ANSI.cyan()}Executing: #{tool_name}#{IO.ANSI.reset()}")
      IO.puts("Args: #{inspect(args)}\n")

      case Executor.execute(tool_name, args, source: :internal) do
        {:ok, envelope} ->
          IO.puts("#{IO.ANSI.green()}✓ Success#{IO.ANSI.reset()}")
          IO.puts("Duration: #{envelope.duration_ms}ms")
          IO.puts("Audit ID: #{envelope.audit_id}\n")
          IO.puts("Result:")
          # credo:disable-for-next-line Credo.Check.Warning.IoInspect
          IO.inspect(envelope.data, pretty: true, width: 80, limit: :infinity)
          IO.puts("")
          envelope

        {:error, envelope} ->
          msg =
            case envelope do
              %{errors: [%{message: m} | _]} -> m
              _ -> inspect(envelope)
            end

          IO.puts("#{IO.ANSI.red()}✗ Error: #{msg}#{IO.ANSI.reset()}")
          {:error, envelope}
      end
    end

    @doc """
    Dry run tool execution (show execution plan).

    ## Examples

        iex> mcp_exec_dry("blackboard.post", %{topic: "test", content: %{msg: "hello"}})
    """
    @spec mcp_exec_dry(term(), term()) :: term()
    def mcp_exec_dry(tool_name, args \\ %{}) do
      IO.puts("\n#{IO.ANSI.cyan()}Dry Run: #{tool_name}#{IO.ANSI.reset()}")
      IO.puts("Args: #{inspect(args)}\n")

      case Executor.execute(tool_name, args, source: :internal, dry_run: true) do
        {:ok, envelope} ->
          IO.puts("#{IO.ANSI.yellow()}Dry run passed:#{IO.ANSI.reset()}")
          # credo:disable-for-next-line Credo.Check.Warning.IoInspect
          IO.inspect(envelope, pretty: true, width: 80, limit: :infinity)
          IO.puts("")
          envelope

        {:error, envelope} ->
          msg =
            case envelope do
              %{errors: [%{message: m} | _]} -> m
              _ -> inspect(envelope)
            end

          IO.puts("#{IO.ANSI.red()}✗ Error: #{msg}#{IO.ANSI.reset()}")
          {:error, envelope}
      end
    end

    @doc """
    Reset rate limit for a specific identifier.

    ## Examples

        iex> mcp_reset_rate_limit("user:admin")
        iex> mcp_reset_rate_limit("ip:127.0.0.1")
    """
    @spec mcp_reset_rate_limit(term()) :: term()
    def mcp_reset_rate_limit(identifier) do
      case Process.whereis(RateLimiter) do
        nil ->
          IO.puts("#{IO.ANSI.red()}Rate limiter not running#{IO.ANSI.reset()}")
          {:error, :not_running}

        _pid ->
          RateLimiter.reset_rate_limit(identifier)
          IO.puts("#{IO.ANSI.green()}✓ Rate limit reset for: #{identifier}#{IO.ANSI.reset()}")
          :ok
      end
    end

    @doc """
    Show rate limiter statistics.
    """
    @spec mcp_rate_stats() :: term()
    def mcp_rate_stats do
      case Process.whereis(RateLimiter) do
        nil ->
          IO.puts("#{IO.ANSI.red()}Rate limiter not running#{IO.ANSI.reset()}")
          {:error, :not_running}

        _pid ->
          stats = RateLimiter.get_stats()

          IO.puts("\n#{IO.ANSI.cyan()}Rate Limiter Statistics#{IO.ANSI.reset()}")
          # credo:disable-for-next-line Credo.Check.Warning.IoInspect
          IO.inspect(stats, pretty: true, width: 80)
          IO.puts("")

          stats
      end
    end

    @doc """
    Quick reference for available helpers.
    """
    @spec mcp_help() :: term()
    def mcp_help do
      IO.puts("""
      #{IO.ANSI.cyan()}MCP IEx Helpers#{IO.ANSI.reset()}

      Configuration & Info:
        mcp_info()              - Show MCP configuration
        mcp_manifest()          - Display system manifest
        mcp_help()              - Show this help

      State & Monitoring:
        mcp_state()             - Get all runtime state
        mcp_state(:system)      - Get specific scope state
        mcp_rate_stats()        - Rate limiter statistics

      Tools:
        mcp_tools()             - List all available tools
        mcp_tool("name")        - Get tool details

      Execution:
        mcp_exec("tool", args)  - Execute a tool
        mcp_exec_dry("tool", args) - Dry run (show plan)

      Utilities:
        mcp_reset_rate_limit(id) - Reset rate limit

      Examples:
        mcp_state(:system)
        mcp_exec("system.health", %{})
        mcp_exec_dry("blackboard.list", %{limit: 10})
      """)
    end
  end
end
