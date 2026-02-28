defmodule PrismaticMcpCluster.Protocol do
  @moduledoc """
  MCP (Model Context Protocol) implementation for cluster communication.

  Implements the complete MCP 2024-11-05 specification with:
  - JSON-RPC 2.0 transport layer
  - Tool discovery and execution
  - Resource management
  - Prompt templates
  - Session management across cluster
  """

  require Logger

  @mcp_version "2024-11-05"

  @type json_rpc_request :: %{
          jsonrpc: String.t(),
          method: String.t(),
          params: map() | nil,
          id: String.t() | integer() | nil
        }

  @type json_rpc_response :: %{
          jsonrpc: String.t(),
          result: term() | nil,
          error: map() | nil,
          id: String.t() | integer() | nil
        }

  @type mcp_capability :: :tools | :resources | :prompts | :logging

  ## MCP Protocol Messages

  @doc """
  Handle incoming MCP message and route to appropriate handler.
  """
  @spec handle_message(json_rpc_request(), String.t()) :: json_rpc_response()
  def handle_message(request, session_id) do
    Logger.debug("Handling MCP message: #{request.method} for session #{session_id}")

    try do
      result = case request.method do
        # Initialization
        "initialize" -> handle_initialize(request.params, session_id)

        # Tool operations
        "tools/list" -> handle_tools_list(request.params, session_id)
        "tools/call" -> handle_tools_call(request.params, session_id)

        # Resource operations
        "resources/list" -> handle_resources_list(request.params, session_id)
        "resources/read" -> handle_resources_read(request.params, session_id)
        "resources/subscribe" -> handle_resources_subscribe(request.params, session_id)
        "resources/unsubscribe" -> handle_resources_unsubscribe(request.params, session_id)

        # Prompt operations
        "prompts/list" -> handle_prompts_list(request.params, session_id)
        "prompts/get" -> handle_prompts_get(request.params, session_id)

        # Logging
        "logging/setLevel" -> handle_logging_set_level(request.params, session_id)

        # Completion
        "completion/complete" -> handle_completion_complete(request.params, session_id)

        # Ping
        "ping" -> handle_ping(request.params, session_id)

        # Unknown method
        unknown_method ->
          raise_method_not_found_error(unknown_method)
      end

      # Success response
      %{
        jsonrpc: "2.0",
        result: result,
        id: request.id
      }
    rescue
      error ->
        Logger.error("Error handling MCP message: #{inspect(error)}")

        # Error response
        %{
          jsonrpc: "2.0",
          error: format_error(error),
          id: request.id
        }
    end
  end

  ## Initialize

  defp handle_initialize(params, session_id) do
    client_info = params["clientInfo"] || %{}
    protocol_version = params["protocolVersion"] || @mcp_version
    capabilities = params["capabilities"] || %{}

    Logger.info("Initializing MCP session #{session_id} with protocol version #{protocol_version}")

    # Validate protocol version
    unless protocol_version == @mcp_version do
      raise ArgumentError, "Unsupported protocol version: #{protocol_version}"
    end

    # Register session with capabilities
    PrismaticMcpCluster.SessionManager.update_session_capabilities(
      session_id,
      Map.keys(capabilities)
    )

    # Server capabilities
    server_capabilities = %{
      "tools" => %{
        "listChanged" => true
      },
      "resources" => %{
        "subscribe" => true,
        "listChanged" => true
      },
      "prompts" => %{
        "listChanged" => true
      },
      "logging" => %{},
      "experimental" => %{}
    }

    %{
      "protocolVersion" => @mcp_version,
      "capabilities" => server_capabilities,
      "serverInfo" => %{
        "name" => "Prismatic MCP Cluster",
        "version" => get_version()
      },
      "instructions" => """
      Welcome to Prismatic MCP Cluster!

      This cluster provides distributed coordination for multiple AI agents
      and clients. Available capabilities:

      - Tools: Execute distributed tools across cluster nodes
      - Resources: Access shared resources and state
      - Prompts: Use standardized prompt templates
      - Logging: Distributed logging and monitoring

      The cluster automatically load-balances requests across healthy nodes
      and provides high availability through failover mechanisms.
      """
    }
  end

  ## Tools

  defp handle_tools_list(_params, session_id) do
    tools = PrismaticMcpCluster.ToolRegistry.list_tools()

    %{
      "tools" => Enum.map(tools, &format_tool/1)
    }
  end

  defp handle_tools_call(params, session_id) do
    tool_name = params["name"]
    arguments = params["arguments"] || %{}

    case PrismaticMcpCluster.ToolRegistry.execute_tool(tool_name, arguments, session_id) do
      {:ok, result} ->
        %{
          "content" => [
            %{
              "type" => "text",
              "text" => format_tool_result(result)
            }
          ],
          "isError" => false
        }

      {:error, reason} ->
        %{
          "content" => [
            %{
              "type" => "text",
              "text" => "Error executing tool #{tool_name}: #{inspect(reason)}"
            }
          ],
          "isError" => true
        }
    end
  end

  ## Resources

  defp handle_resources_list(_params, session_id) do
    resources = PrismaticMcpCluster.ResourceManager.list_resources()

    %{
      "resources" => Enum.map(resources, &format_resource/1)
    }
  end

  defp handle_resources_read(params, session_id) do
    uri = params["uri"]

    case PrismaticMcpCluster.ResourceManager.read_resource(uri, session_id) do
      {:ok, content} ->
        %{
          "contents" => [
            %{
              "uri" => uri,
              "mimeType" => "application/json",
              "text" => Jason.encode!(content)
            }
          ]
        }

      {:error, reason} ->
        raise ArgumentError, "Failed to read resource #{uri}: #{inspect(reason)}"
    end
  end

  defp handle_resources_subscribe(params, session_id) do
    uri = params["uri"]

    case PrismaticMcpCluster.ResourceManager.subscribe_resource(uri, session_id) do
      :ok ->
        %{} # Empty response for successful subscription

      {:error, reason} ->
        raise ArgumentError, "Failed to subscribe to resource #{uri}: #{inspect(reason)}"
    end
  end

  defp handle_resources_unsubscribe(params, session_id) do
    uri = params["uri"]

    case PrismaticMcpCluster.ResourceManager.unsubscribe_resource(uri, session_id) do
      :ok ->
        %{} # Empty response for successful unsubscription

      {:error, reason} ->
        raise ArgumentError, "Failed to unsubscribe from resource #{uri}: #{inspect(reason)}"
    end
  end

  ## Prompts

  defp handle_prompts_list(_params, session_id) do
    prompts = PrismaticMcpCluster.PromptRegistry.list_prompts()

    %{
      "prompts" => Enum.map(prompts, &format_prompt/1)
    }
  end

  defp handle_prompts_get(params, session_id) do
    name = params["name"]
    arguments = params["arguments"] || %{}

    case PrismaticMcpCluster.PromptRegistry.get_prompt(name, arguments) do
      {:ok, prompt_data} ->
        %{
          "description" => prompt_data.description,
          "messages" => Enum.map(prompt_data.messages, &format_prompt_message/1)
        }

      {:error, reason} ->
        raise ArgumentError, "Failed to get prompt #{name}: #{inspect(reason)}"
    end
  end

  ## Logging

  defp handle_logging_set_level(params, session_id) do
    level = params["level"]

    case PrismaticMcpCluster.Logger.set_level(session_id, level) do
      :ok ->
        %{} # Empty response for successful level setting

      {:error, reason} ->
        raise ArgumentError, "Failed to set logging level: #{inspect(reason)}"
    end
  end

  ## Completion

  defp handle_completion_complete(params, session_id) do
    ref = params["ref"]
    argument = params["argument"] || %{}

    case PrismaticMcpCluster.CompletionEngine.complete(ref, argument, session_id) do
      {:ok, completions} ->
        %{
          "completion" => %{
            "values" => completions,
            "total" => length(completions),
            "hasMore" => false
          }
        }

      {:error, reason} ->
        raise ArgumentError, "Failed to complete: #{inspect(reason)}"
    end
  end

  ## Ping

  defp handle_ping(_params, session_id) do
    %{
      "message" => "pong",
      "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601(),
      "session_id" => session_id,
      "node" => Atom.to_string(Node.self()),
      "cluster_size" => length(PrismaticMcpCluster.Cluster.nodes())
    }
  end

  ## Helper Functions

  defp format_tool(tool) do
    %{
      "name" => tool.name,
      "description" => tool.description,
      "inputSchema" => tool.input_schema
    }
  end

  defp format_tool_result(result) when is_binary(result), do: result
  defp format_tool_result(result), do: Jason.encode!(result)

  defp format_resource(resource) do
    %{
      "uri" => resource.uri,
      "name" => resource.name,
      "description" => resource.description,
      "mimeType" => resource.mime_type
    }
  end

  defp format_prompt(prompt) do
    %{
      "name" => prompt.name,
      "description" => prompt.description,
      "arguments" => prompt.arguments
    }
  end

  defp format_prompt_message(message) do
    %{
      "role" => message.role,
      "content" => format_prompt_content(message.content)
    }
  end

  defp format_prompt_content(%{type: "text", text: text}) do
    %{
      "type" => "text",
      "text" => text
    }
  end

  defp format_prompt_content(content) when is_map(content), do: content
  defp format_prompt_content(content) when is_binary(content) do
    %{
      "type" => "text",
      "text" => content
    }
  end

  defp format_error(%ArgumentError{message: message}) do
    %{
      "code" => -32602,
      "message" => "Invalid params",
      "data" => message
    }
  end

  defp format_error(%{message: message}) do
    %{
      "code" => -32603,
      "message" => "Internal error",
      "data" => message
    }
  end

  defp format_error(error) do
    %{
      "code" => -32603,
      "message" => "Internal error",
      "data" => inspect(error)
    }
  end

  defp raise_method_not_found_error(method) do
    raise ArgumentError, "Method not found: #{method}"
  end

  defp get_version do
    Application.spec(:prismatic_mcp_cluster, :vsn) |> to_string()
  end
end