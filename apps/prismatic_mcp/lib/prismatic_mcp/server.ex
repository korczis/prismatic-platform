# TACH:EXEMPT - Server module with existing test coverage
# DOCS:NO_DOC_OK - MCP protocol handlers with clear JSON-RPC semantics
# DOCS:NO_SPEC_OK - Protocol handler specs defined by JSON-RPC contract
# DOCS:NO_DOCTEST_OK - Server functions require running MCP infrastructure
defmodule Prismatic.MCP.Server do
  @moduledoc """
  Model Context Protocol (MCP) Server implementation.

  Handles JSON-RPC 2.0 requests and provides MCP protocol functionality.
  """

  use GenServer
  require Logger

  @doc """
  Returns a child specification for the MCP server.

  ## Examples

      iex> spec = Prismatic.MCP.Server.child_spec([])
      iex> spec.id
      Prismatic.MCP.Server

  """
  @spec child_spec(term()) :: term()
  def child_spec(opts) do
    %{
      id: __MODULE__,
      start: {__MODULE__, :start_link, [opts]},
      type: :worker,
      restart: :permanent,
      shutdown: 500
    }
  end

  @doc """
  Starts the MCP server linked to the current process.

  ## Examples

      iex> {:ok, pid} = Prismatic.MCP.Server.start_link([])
      iex> is_pid(pid)
      true

  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc false
  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(opts) do
    {:ok, opts}
  end

  @doc """
  Handle a JSON-RPC 2.0 request.

  ## Examples

      iex> Prismatic.MCP.Server.handle_request(%{"jsonrpc" => "2.0", "method" => "ping", "id" => 1})
      %{"jsonrpc" => "2.0", "result" => "pong", "id" => 1}
  """
  @spec handle_request(term()) :: term()
  def handle_request(request) when is_map(request) do
    case validate_request(request) do
      :ok ->
        process_request(request)

      {:error, reason} ->
        error_response(request["id"], -32600, "Invalid Request", reason)
    end
  end

  def handle_request(_invalid) do
    error_response(nil, -32700, "Parse error", "Invalid JSON")
  end

  defp validate_request(%{"jsonrpc" => "2.0", "method" => _method} = request) do
    case request["id"] do
      nil -> {:error, "Missing id"}
      id when is_binary(id) or is_number(id) -> :ok
      _ -> {:error, "Invalid id type"}
    end
  end

  defp validate_request(_) do
    {:error, "Invalid JSON-RPC 2.0 request"}
  end

  defp process_request(%{"method" => method, "id" => id} = request) do
    case method do
      "ping" ->
        success_response(id, "pong")

      "initialize" ->
        success_response(id, %{
          "protocolVersion" => "2024-11-05",
          "capabilities" => %{
            "tools" => %{},
            "resources" => %{},
            "prompts" => %{}
          },
          "serverInfo" => %{
            "name" => "prismatic-mcp-server",
            "version" => "0.1.0"
          }
        })

      "tools/list" ->
        # Combine all tool categories
        blackboard_tools =
          if Code.ensure_loaded?(Prismatic.MCP.Tools.Blackboard) do
            Prismatic.MCP.Tools.Blackboard.tool_definitions()
          else
            []
          end

        claude_tools =
          if Code.ensure_loaded?(Prismatic.MCP.ClaudeClient) do
            Prismatic.MCP.ClaudeClient.tool_definitions()
          else
            []
          end

        reload_tools =
          if Code.ensure_loaded?(Prismatic.MCP.Tools.Reload) do
            Prismatic.MCP.Tools.Reload.tool_definitions()
          else
            []
          end

        # IR/PVM Integration Tools
        pvm_tools =
          if Code.ensure_loaded?(Prismatic.MCP.Tools.PVMExecution) do
            Prismatic.MCP.Tools.PVMExecution.tool_definitions()
          else
            []
          end

        ir_tools =
          if Code.ensure_loaded?(Prismatic.MCP.Tools.IRPipeline) do
            Prismatic.MCP.Tools.IRPipeline.tool_definitions()
          else
            []
          end

        # Agent Tools
        agent_tools =
          if Code.ensure_loaded?(Prismatic.MCP.Tools.Agents) do
            Prismatic.MCP.Tools.Agents.list_tools()
            |> Enum.map(fn tool ->
              %{
                "name" => tool.name,
                "description" => tool.description,
                "inputSchema" => tool.inputSchema
              }
            end)
          else
            []
          end

        # Claude Services Tools (claude.* namespace)
        claude_services_tools =
          if Code.ensure_loaded?(Prismatic.MCP.Tools.ClaudeServices) do
            Prismatic.MCP.Tools.ClaudeServices.list_tools()
            |> Enum.map(fn tool ->
              %{
                "name" => tool.name,
                "description" => tool.description,
                "inputSchema" => tool.inputSchema
              }
            end)
          else
            []
          end

        # 3NL Tools (Three-Layer Neural Learning)
        three_nl_tools =
          if Code.ensure_loaded?(Prismatic.MCP.Tools.ThreeNL) do
            Prismatic.MCP.Tools.ThreeNL.tool_definitions()
          else
            []
          end

        # Health Check Tools
        health_tools =
          if Code.ensure_loaded?(Prismatic.MCP.Tools.HealthCheck) do
            Prismatic.MCP.Tools.HealthCheck.list_tools()
            |> Enum.map(fn tool ->
              %{
                "name" => tool.name,
                "description" => tool.description,
                "inputSchema" => tool.inputSchema
              }
            end)
          else
            []
          end

        # Platform Introspection Tools
        introspection_tools =
          if Code.ensure_loaded?(Prismatic.MCP.Tools.PlatformIntrospection) do
            Prismatic.MCP.Tools.PlatformIntrospection.tool_definitions()
          else
            []
          end

        # Epistemic Tools (knowledge graph reasoning)
        epistemic_tools =
          if Code.ensure_loaded?(Prismatic.MCP.Tools.Epistemic) do
            Prismatic.MCP.Tools.Epistemic.tool_definitions()
          else
            []
          end

        # SEADF Tools (Self-Evolving Autonomous Development Framework)
        seadf_tools =
          if Code.ensure_loaded?(Prismatic.MCP.Tools.SEADF) and
               function_exported?(Prismatic.MCP.Tools.SEADF, :tool_definitions, 0) do
            apply(Prismatic.MCP.Tools.SEADF, :tool_definitions, [])
          else
            []
          end

        # Session Context Tools
        session_context_tools =
          if Code.ensure_loaded?(Prismatic.MCP.Tools.SessionContext) and
               function_exported?(Prismatic.MCP.Tools.SessionContext, :tool_definitions, 0) do
            apply(Prismatic.MCP.Tools.SessionContext, :tool_definitions, [])
          else
            []
          end

        # Session Hygiene Tools
        session_hygiene_tools =
          if Code.ensure_loaded?(Prismatic.MCP.Tools.SessionHygiene) and
               function_exported?(Prismatic.MCP.Tools.SessionHygiene, :tool_definitions, 0) do
            apply(Prismatic.MCP.Tools.SessionHygiene, :tool_definitions, [])
          else
            []
          end

        # Pack Tools (source archive creation)
        pack_tools =
          if Code.ensure_loaded?(Prismatic.MCP.Tools.Pack) do
            Prismatic.MCP.Tools.Pack.tool_definitions()
          else
            []
          end

        all_tools =
          [
            %{
              "name" => "search_osint",
              "description" => "Search OSINT data sources",
              "inputSchema" => %{
                "type" => "object",
                "properties" => %{
                  "query" => %{"type" => "string", "description" => "Search query"},
                  "source" => %{"type" => "string", "description" => "Data source"}
                },
                "required" => ["query"]
              }
            }
          ] ++
            blackboard_tools ++
            claude_tools ++
            claude_services_tools ++
            reload_tools ++
            pvm_tools ++
            ir_tools ++
            agent_tools ++
            three_nl_tools ++
            health_tools ++
            introspection_tools ++
            epistemic_tools ++
            seadf_tools ++
            session_context_tools ++
            session_hygiene_tools ++
            pack_tools

        success_response(id, %{"tools" => all_tools})

      "resources/list" ->
        success_response(id, %{
          "resources" => [
            %{
              "uri" => "prismatic://blackboard",
              "name" => "Blackboard",
              "description" => "Shared knowledge base",
              "mimeType" => "application/json"
            }
          ]
        })

      "prompts/list" ->
        success_response(id, %{
          "prompts" => [
            %{
              "name" => "osint_analysis",
              "description" => "OSINT analysis prompt",
              "arguments" => [
                %{
                  "name" => "target",
                  "description" => "Target for analysis",
                  "required" => true
                }
              ]
            }
          ]
        })

      "tools/call" ->
        # Tool execution endpoint
        tool_name = get_in(request, ["params", "name"])
        tool_params = get_in(request, ["params", "arguments"]) || %{}

        case execute_tool(tool_name, tool_params) do
          {:ok, result} ->
            success_response(id, result)

          {:error, error} ->
            error_response(id, -32000, "Tool execution failed", error)
        end

      _ ->
        error_response(id, -32601, "Method not found", "Unknown method: #{method}")
    end
  end

  defp execute_tool(tool_name, params) when is_binary(tool_name) do
    cond do
      String.starts_with?(tool_name, "blackboard.") ->
        # Route to Blackboard tools
        if Code.ensure_loaded?(Prismatic.MCP.Tools.Blackboard) do
          Prismatic.MCP.Tools.Blackboard.execute_tool(tool_name, params)
        else
          {:error,
           %{"code" => "MODULE_NOT_LOADED", "message" => "Blackboard tools not available"}}
        end

      String.starts_with?(tool_name, "claude.") ->
        # Route to Claude Services tools (claude.agents.*, claude.commands.*, etc.)
        # First try ClaudeServices (new platform integration), then fallback to ClaudeClient
        cond do
          Code.ensure_loaded?(Prismatic.MCP.Tools.ClaudeServices) ->
            Prismatic.MCP.Tools.ClaudeServices.execute_tool(tool_name, params)

          Code.ensure_loaded?(Prismatic.MCP.ClaudeClient) and
              function_exported?(Prismatic.MCP.ClaudeClient, :execute_tool, 2) ->
            Prismatic.MCP.ClaudeClient.execute_tool(tool_name, params)

          true ->
            {:error, %{"code" => "MODULE_NOT_LOADED", "message" => "Claude tools not available"}}
        end

      String.starts_with?(tool_name, "reload.") ->
        # Route to AIAD Hot-Reload tools
        if Code.ensure_loaded?(Prismatic.MCP.Tools.Reload) do
          Prismatic.MCP.Tools.Reload.execute_tool(tool_name, params)
        else
          {:error, %{"code" => "MODULE_NOT_LOADED", "message" => "Reload tools not available"}}
        end

      String.starts_with?(tool_name, "pvm.") ->
        # Route to PVM Execution tools
        if Code.ensure_loaded?(Prismatic.MCP.Tools.PVMExecution) do
          Prismatic.MCP.Tools.PVMExecution.execute_tool(tool_name, params)
        else
          {:error, %{"code" => "MODULE_NOT_LOADED", "message" => "PVM tools not available"}}
        end

      String.starts_with?(tool_name, "ir.") ->
        # Route to IR Pipeline tools
        if Code.ensure_loaded?(Prismatic.MCP.Tools.IRPipeline) do
          Prismatic.MCP.Tools.IRPipeline.execute_tool(tool_name, params)
        else
          {:error,
           %{"code" => "MODULE_NOT_LOADED", "message" => "IR Pipeline tools not available"}}
        end

      String.starts_with?(tool_name, "agents.") ->
        # Route to Agent tools
        if Code.ensure_loaded?(Prismatic.MCP.Tools.Agents) do
          Prismatic.MCP.Tools.Agents.execute_tool(tool_name, params)
        else
          {:error, %{"code" => "MODULE_NOT_LOADED", "message" => "Agent tools not available"}}
        end

      String.starts_with?(tool_name, "three_nl.") ->
        # Route to 3NL (Three-Layer Neural Learning) tools
        if Code.ensure_loaded?(Prismatic.MCP.Tools.ThreeNL) do
          Prismatic.MCP.Tools.ThreeNL.execute_tool(tool_name, params)
        else
          {:error, %{"code" => "MODULE_NOT_LOADED", "message" => "3NL tools not available"}}
        end

      String.starts_with?(tool_name, "health.") or String.starts_with?(tool_name, "validate.") ->
        # Route to Health Check and Validation tools
        if Code.ensure_loaded?(Prismatic.MCP.Tools.HealthCheck) do
          Prismatic.MCP.Tools.HealthCheck.execute_tool(tool_name, params)
        else
          {:error,
           %{"code" => "MODULE_NOT_LOADED", "message" => "Health check tools not available"}}
        end

      String.starts_with?(tool_name, "epistemic.") ->
        # Route to Epistemic knowledge graph tools
        if Code.ensure_loaded?(Prismatic.MCP.Tools.Epistemic) do
          Prismatic.MCP.Tools.Epistemic.execute_tool(tool_name, params)
        else
          {:error, %{"code" => "MODULE_NOT_LOADED", "message" => "Epistemic tools not available"}}
        end

      String.starts_with?(tool_name, "seadf.") ->
        # Route to SEADF (Self-Evolving Autonomous Development Framework) tools
        if Code.ensure_loaded?(Prismatic.MCP.Tools.SEADF) and
             function_exported?(Prismatic.MCP.Tools.SEADF, :execute_tool, 2) do
          apply(Prismatic.MCP.Tools.SEADF, :execute_tool, [tool_name, params])
        else
          {:error, %{"code" => "MODULE_NOT_LOADED", "message" => "SEADF tools not available"}}
        end

      String.starts_with?(tool_name, "session.context.") ->
        # Route to Session Context tools
        if Code.ensure_loaded?(Prismatic.MCP.Tools.SessionContext) do
          Prismatic.MCP.Tools.SessionContext.execute_tool(tool_name, params)
        else
          {:error,
           %{"code" => "MODULE_NOT_LOADED", "message" => "Session context tools not available"}}
        end

      String.starts_with?(tool_name, "session.hygiene.") or
          String.starts_with?(tool_name, "session.") ->
        # Route to Session Hygiene/Context tools (session.* namespace)
        cond do
          String.starts_with?(tool_name, "session.hygiene.") and
              Code.ensure_loaded?(Prismatic.MCP.Tools.SessionHygiene) ->
            Prismatic.MCP.Tools.SessionHygiene.execute_tool(tool_name, params)

          Code.ensure_loaded?(Prismatic.MCP.Tools.SessionContext) ->
            Prismatic.MCP.Tools.SessionContext.execute_tool(tool_name, params)

          Code.ensure_loaded?(Prismatic.MCP.Tools.SessionHygiene) ->
            Prismatic.MCP.Tools.SessionHygiene.execute_tool(tool_name, params)

          true ->
            {:error, %{"code" => "MODULE_NOT_LOADED", "message" => "Session tools not available"}}
        end

      String.starts_with?(tool_name, "pack.") ->
        # Route to Pack (source archive) tools
        if Code.ensure_loaded?(Prismatic.MCP.Tools.Pack) do
          Prismatic.MCP.Tools.Pack.execute_tool(tool_name, params)
        else
          {:error, %{"code" => "MODULE_NOT_LOADED", "message" => "Pack tools not available"}}
        end

      tool_name == "search_osint" ->
        # Built-in OSINT search tool
        {:ok, %{"results" => [], "query" => params["query"]}}

      tool_name in ~w(compile_check credo_analysis test_run route_list module_info xref_graph doctrine_check app_list) ->
        # Route to Platform Introspection tools
        if Code.ensure_loaded?(Prismatic.MCP.Tools.PlatformIntrospection) do
          Prismatic.MCP.Tools.PlatformIntrospection.execute_tool(tool_name, params)
        else
          {:error,
           %{
             "code" => "MODULE_NOT_LOADED",
             "message" => "Platform introspection tools not available"
           }}
        end

      true ->
        {:error, %{"code" => "UNKNOWN_TOOL", "message" => "Tool not found: #{tool_name}"}}
    end
  end

  defp execute_tool(_invalid, _params) do
    {:error, %{"code" => "INVALID_TOOL_NAME", "message" => "Tool name must be a string"}}
  end

  defp success_response(id, result) do
    %{
      "jsonrpc" => "2.0",
      "result" => result,
      "id" => id
    }
  end

  defp error_response(id, code, message, data) do
    error = %{
      "code" => code,
      "message" => message
    }

    error = if data, do: Map.put(error, "data", data), else: error

    %{
      "jsonrpc" => "2.0",
      "error" => error,
      "id" => id
    }
  end
end
