defmodule PrismaticApi.Controllers.McpController do
  @moduledoc """
  HTTP surface for the Model Context Protocol (MCP).

  Exposes server description, health, tool catalog, execution endpoint,
  JSON-RPC passthrough, and client configuration manifests:

      GET  /api/mcp/describe
      GET  /api/mcp/health
      GET  /api/mcp/tools
      POST /api/mcp/exec       (action :execute_tool)
      POST /api/mcp/jsonrpc
      GET  /api/mcp/events     (SSE not wired; returns 501 with canonical alternatives)
      GET  /.well-known/mcp
      GET  /mcp.json

  All handlers delegate to `Prismatic.MCP.Server`, `Prismatic.MCP.Executor`,
  `Prismatic.MCP.Daemon`, and `Prismatic.MCP.AuditLog`. No placeholder data.
  """

  use Phoenix.Controller, formats: [:json]

  alias Prismatic.MCP.AuditLog
  alias Prismatic.MCP.Daemon
  alias Prismatic.MCP.Executor
  alias Prismatic.MCP.Server

  require Logger

  @mcp_protocol_version "2024-11-05"
  @server_name "prismatic-mcp"

  @doc """
  Return server description, protocol version, capability map, endpoint
  catalog, and current auth/profile mode.
  """
  @spec describe(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def describe(conn, _params) do
    json(conn, %{
      ok: true,
      data: %{
        server: %{name: @server_name, version: server_version()},
        protocol_version: @mcp_protocol_version,
        capabilities: %{
          tools: %{list_changed: false},
          resources: %{list_changed: false, subscribe: false},
          prompts: %{list_changed: false}
        },
        endpoints: %{
          describe: "/api/mcp/describe",
          health: "/api/mcp/health",
          tools: "/api/mcp/tools",
          exec: "/api/mcp/exec",
          jsonrpc: "/api/mcp/jsonrpc",
          events: "/api/mcp/events",
          well_known: "/.well-known/mcp",
          client_config: "/mcp.json",
          openapi: "/api/openapi",
          swagger_ui: "/api/swaggerui"
        },
        auth: auth_descriptor()
      }
    })
  end

  @doc """
  Report MCP subsystem health: daemon liveness, executor readiness, audit log
  responsiveness, current tool count. HTTP 200/206/503 per status.
  """
  @spec health(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def health(conn, _params) do
    daemon = safe_daemon_health()
    mcp = mcp_subsystem_status()

    overall =
      cond do
        daemon.status == :running and mcp.executor_ready? -> :healthy
        mcp.executor_ready? -> :degraded
        true -> :unhealthy
      end

    http_status =
      case overall do
        :healthy -> 200
        :degraded -> 206
        :unhealthy -> 503
      end

    conn
    |> put_status(http_status)
    |> json(%{
      ok: overall in [:healthy, :degraded],
      data: %{
        status: overall,
        daemon: daemon,
        mcp: mcp,
        timestamp: DateTime.utc_now()
      }
    })
  end

  @doc """
  List MCP tools. Optional query params: `category=<atom>`, `read_only=true|false`.
  """
  @spec tools(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def tools(conn, params) do
    filter_opts =
      []
      |> maybe_add(:category, parse_category(params["category"]))
      |> maybe_add(:read_only, parse_bool(params["read_only"]))

    tools = Executor.list_tools(filter_opts)
    json(conn, %{ok: true, data: %{count: length(tools), tools: tools}})
  end

  @doc """
  Execute one MCP tool. Body shape: `{"tool": "<name>", "arguments": {...}}`.
  Routed from `POST /api/mcp/exec`. Returns the canonical envelope from
  `Prismatic.MCP.Executor.execute/3`.
  """
  @spec execute_tool(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def execute_tool(conn, %{"tool" => tool_name} = params) when is_binary(tool_name) do
    arguments =
      case params do
        %{"arguments" => args} when is_map(args) -> args
        %{"params" => args} when is_map(args) -> args
        _ -> %{}
      end

    case profile_allows?(tool_name) do
      :ok ->
        opts = [source: :http, caller: caller_string(conn)]

        case Executor.execute(tool_name, arguments, opts) do
          {:ok, envelope} ->
            conn
            |> put_status(200)
            |> json(%{ok: true, data: envelope})

          {:error, envelope} ->
            conn
            |> put_status(error_http_status(envelope))
            |> json(%{ok: false, error: envelope})
        end

      {:deny, code, message} ->
        conn
        |> put_status(403)
        |> json(%{ok: false, error: %{code: code, message: message}})
    end
  end

  def execute_tool(conn, _params) do
    conn
    |> put_status(400)
    |> json(%{
      ok: false,
      error: %{
        code: "MISSING_TOOL",
        message: "Request body must include a top-level 'tool' string."
      }
    })
  end

  @doc """
  JSON-RPC 2.0 passthrough. Body MUST be a valid JSON-RPC request.
  Dispatches to `Prismatic.MCP.Server.handle_request/1`.
  """
  @spec jsonrpc(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def jsonrpc(conn, params) do
    response = Server.handle_request(params)
    json(conn, response)
  end

  @doc """
  SSE event stream — not yet wired. Returns 501 with documented alternatives so
  clients can discover the canonical replacement instead of polling a dead URL.
  """
  @spec events(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def events(conn, _params) do
    conn
    |> put_status(501)
    |> json(%{
      ok: false,
      error: %{
        code: "EVENTS_NOT_IMPLEMENTED",
        message:
          "Server-Sent Events transport is not yet wired for /api/mcp/events. " <>
            "Use POST /api/mcp/jsonrpc with tools/list polling, or the stdio transport via 'mix mcp.stdio'.",
        canonical_alternatives: ["/api/mcp/jsonrpc", "/api/mcp/exec", "mix mcp.stdio"]
      }
    })
  end

  @doc """
  Endpoint manifest at /.well-known/mcp — clients use this for capability
  discovery. Returns absolute URLs derived from the inbound request.
  """
  @spec well_known(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def well_known(conn, _params) do
    base = base_url(conn)

    json(conn, %{
      server: %{name: @server_name, version: server_version()},
      protocol_version: @mcp_protocol_version,
      transport: %{
        http: %{
          describe: base <> "/api/mcp/describe",
          health: base <> "/api/mcp/health",
          tools: base <> "/api/mcp/tools",
          exec: base <> "/api/mcp/exec",
          jsonrpc: base <> "/api/mcp/jsonrpc",
          events: base <> "/api/mcp/events"
        },
        stdio: %{
          command: "mix",
          args: ["mcp.stdio"]
        }
      },
      documentation: %{
        openapi: base <> "/api/openapi",
        swagger_ui: base <> "/api/swaggerui"
      },
      auth: auth_descriptor()
    })
  end

  @doc """
  Generated MCP client config (mcp.json) for Claude Code and compatible
  clients. Suitable as the response body for tools that fetch
  '<base>/mcp.json' to bootstrap a remote MCP server entry.
  """
  @spec mcp_json(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def mcp_json(conn, _params) do
    base = base_url(conn)

    server_entry = %{
      name: @server_name,
      transport: "http",
      baseUrl: base,
      endpoints: %{
        describe: "/api/mcp/describe",
        health: "/api/mcp/health",
        jsonrpc: "/api/mcp/jsonrpc",
        exec: "/api/mcp/exec",
        tools: "/api/mcp/tools"
      },
      profile: profile()
    }

    server_entry =
      if token_required?() do
        Map.put(server_entry, :auth, %{type: "bearer", header: "Authorization"})
      else
        server_entry
      end

    json(conn, %{mcpServers: %{@server_name => server_entry}})
  end

  ## ─── helpers ──────────────────────────────────────────────────────────

  defp auth_descriptor do
    %{
      required: token_required?(),
      scheme: if(token_required?(), do: "bearer", else: "none"),
      header: if(token_required?(), do: "Authorization", else: nil),
      profile: profile()
    }
  end

  defp server_version do
    case :application.get_key(:prismatic_mcp, :vsn) do
      {:ok, vsn} -> List.to_string(vsn)
      _ -> "0.0.0-dev"
    end
  end

  defp token_required? do
    case System.get_env("PRISMATIC_MCP_TOKEN") do
      nil -> false
      "" -> false
      _ -> true
    end
  end

  defp profile do
    case System.get_env("PRISMATIC_MCP_PROFILE") do
      "full_access" -> "full_access"
      _ -> "read_only"
    end
  end

  # Defense-in-depth: when profile is read_only, reject any tool whose spec
  # advertises read_only? == false or dangerous? == true BEFORE delegating to
  # the Executor. The Executor has its own auth layer; this is a clear,
  # early refusal with a stable HTTP 403 + structured error code.
  defp profile_allows?(tool_name) do
    case profile() do
      "full_access" ->
        :ok

      _read_only ->
        case Executor.tool_metadata(tool_name) do
          {:ok, %{read_only?: true, dangerous?: false}} ->
            :ok

          {:ok, %{dangerous?: true}} ->
            {:deny, "PROFILE_READ_ONLY",
             "Tool '#{tool_name}' is marked dangerous; requires profile=full_access"}

          {:ok, %{read_only?: false}} ->
            {:deny, "PROFILE_READ_ONLY",
             "Tool '#{tool_name}' mutates state; requires profile=full_access"}

          {:ok, _other} ->
            :ok

          {:error, :not_found} ->
            # Let the Executor handle TOOL_NOT_FOUND for consistent envelope.
            :ok
        end
    end
  end

  defp safe_daemon_health do
    if Process.whereis(Daemon) do
      case Daemon.health() do
        {:ok, h} when is_map(h) -> Map.put(h, :status, :running)
        {:error, reason} -> %{status: :error, error: inspect(reason)}
      end
    else
      %{
        status: :not_running,
        hint:
          "Start with: mix mcp.daemon start  OR  PRISMATIC_MCP_ENABLED=true START_PRISMATIC_API=true mix phx.server"
      }
    end
  end

  defp mcp_subsystem_status do
    executor_ready? =
      Code.ensure_loaded?(Executor) and function_exported?(Executor, :list_tools, 1)

    audit_ready? = Process.whereis(AuditLog) != nil
    server_ready? = Code.ensure_loaded?(Server) and function_exported?(Server, :handle_request, 1)

    tool_count = safe_tool_count(executor_ready?)

    %{
      executor_ready?: executor_ready?,
      server_ready?: server_ready?,
      audit_log_ready?: audit_ready?,
      tool_count: tool_count
    }
  end

  defp safe_tool_count(false), do: 0

  defp safe_tool_count(true) do
    Executor.list_tools([]) |> length()
  rescue
    error in [ArgumentError, RuntimeError, UndefinedFunctionError, FunctionClauseError] ->
      Logger.warning("[MCP HTTP] list_tools failed during health check: #{inspect(error)}")
      0
  end

  defp maybe_add(opts, _key, nil), do: opts
  defp maybe_add(opts, key, value), do: Keyword.put(opts, key, value)

  defp parse_bool("true"), do: true
  defp parse_bool("1"), do: true
  defp parse_bool("false"), do: false
  defp parse_bool("0"), do: false
  defp parse_bool(_), do: nil

  defp parse_category(nil), do: nil
  defp parse_category(""), do: nil

  defp parse_category(value) when is_binary(value) do
    String.to_existing_atom(value)
  rescue
    ArgumentError -> nil
  end

  defp parse_category(_), do: nil

  defp caller_string(conn) do
    case conn.remote_ip do
      {a, b, c, d} -> "#{a}.#{b}.#{c}.#{d}"
      {_, _, _, _, _, _, _, _} = ipv6 -> :inet.ntoa(ipv6) |> List.to_string()
      other -> inspect(other)
    end
  end

  defp base_url(conn) do
    scheme = Atom.to_string(conn.scheme)
    host = conn.host
    port = conn.port

    default_port? =
      (scheme == "http" and port == 80) or (scheme == "https" and port == 443)

    if default_port?, do: "#{scheme}://#{host}", else: "#{scheme}://#{host}:#{port}"
  end

  defp error_http_status(%{errors: [%{code: code} | _]}) when is_binary(code) do
    case code do
      "DANGEROUS_TOOL_BLOCKED" -> 403
      "INSUFFICIENT_SCOPE" -> 403
      "TOOL_NOT_FOUND" -> 404
      "INVALID_INPUT" -> 422
      "TIMEOUT" -> 504
      _ -> 422
    end
  end

  defp error_http_status(_), do: 422
end
