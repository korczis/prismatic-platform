defmodule Prismatic.MCP.Server do
  @moduledoc """
  Model Context Protocol (MCP) Server implementing JSON-RPC 2.0.

  This is the core MCP server that exposes all Elixir/BEAM capabilities:
  - **Tools** - 22+ tools including blackboard, agents, storage, introspection
  - **Resources** - Context resources (files, database, state)
  - **Prompts** - 27k+ prompt library integration
  - **Sampling** - LLM integration via Orchestrator
  - **Introspection** - Full BEAM VM introspection (:code, :beam_lib, etc.)

  ## Architecture

  ```
  Client (Claude Code)
    ↓ JSON-RPC 2.0
  MCP.Server (this module)
    ↓
  ├── MCP.Exec.Server (tool execution)
  ├── MCP.Tools (tool registry)
  ├── MCP.Introspection (BEAM introspection)
  ├── MCP.Resources (context management)
  ├── MCP.Sampling (LLM integration)
  └── MCP.State (session state)
  ```

  ## Protocol Flow

  ### 1. Initialize

  ```
  Client → Server: initialize request
  Server → Client: initialize response (capabilities)
  ```

  ### 2. Tools

  ```
  Client → Server: tools/list
  Server → Client: [22 tools...]

  Client → Server: tools/call (blackboard.list)
  Server → Client: {messages: [...], total: 10}
  ```

  ### 3. Resources

  ```
  Client → Server: resources/list
  Server → Client: [resources...]

  Client → Server: resources/read (file://...)
  Server → Client: {content: "..."}
  ```

  ### 4. Sampling (Server → Client)

  ```
  Server → Client: sampling/createMessage
  Client → Server: {content: "LLM response"}
  ```

  ## Usage

      # Start MCP server
      {:ok, pid} = MCP.Server.start_link()

      # Handle incoming JSON-RPC message
      json = ~s({"jsonrpc":"2.0","id":1,"method":"tools/list","params":{}})
      {:ok, response} = MCP.Server.handle_message(json)

      # Response:
      # {"jsonrpc":"2.0","id":1,"result":{"tools":[...]}}
  """

  use GenServer
  require Logger

  alias Prismatic.MCP.{Protocol, Tools, Exec, Introspection}

  @vsn "1.0.0"

  @type session_id :: String.t()
  @type capabilities :: map()

  @type state :: %{
          sessions: %{session_id() => session_state()},
          capabilities: capabilities(),
          server_info: map()
        }

  @type session_state :: %{
          id: session_id(),
          client_info: map(),
          capabilities: capabilities(),
          initialized_at: DateTime.t()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the MCP Server.

  ## Options

  - `:name` - Registered process name (default: __MODULE__)
  - `:capabilities` - Server capabilities override
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Handle incoming JSON-RPC 2.0 message.

  ## Examples

      iex> MCP.Server.handle_message(~s({"jsonrpc":"2.0","id":1,"method":"ping","params":{}}))
      {:ok, ~s({"jsonrpc":"2.0","id":1,"result":{"status":"ok"}})}

      iex> MCP.Server.handle_message(~s(invalid json))
      {:ok, ~s({"jsonrpc":"2.0","id":null,"error":{"code":-32700,"message":"Parse error"}})}
  """
  @spec handle_message(String.t(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def handle_message(json, opts \\ []) when is_binary(json) do
    server = Keyword.get(opts, :server, __MODULE__)
    GenServer.call(server, {:handle_message, json})
  end

  @doc """
  Initialize new MCP session.

  ## Examples

      iex> MCP.Server.initialize(%{client_info: %{name: "Claude Code"}})
      {:ok, session_id, %{capabilities: ...}}
  """
  @spec initialize(map(), keyword()) ::
          {:ok, session_id(), map()} | {:error, term()}
  def initialize(params, opts \\ []) do
    server = Keyword.get(opts, :server, __MODULE__)
    GenServer.call(server, {:initialize, params})
  end

  @doc """
  Get server capabilities.
  """
  @spec capabilities(keyword()) :: capabilities()
  def capabilities(opts \\ []) do
    server = Keyword.get(opts, :server, __MODULE__)
    GenServer.call(server, :capabilities)
  end

  @doc """
  Get active sessions.
  """
  @spec sessions(keyword()) :: [session_state()]
  def sessions(opts \\ []) do
    server = Keyword.get(opts, :server, __MODULE__)
    GenServer.call(server, :sessions)
  end

  @doc """
  Terminate session.
  """
  @spec terminate_session(session_id(), keyword()) :: :ok | {:error, :not_found}
  def terminate_session(session_id, opts \\ []) do
    server = Keyword.get(opts, :server, __MODULE__)
    GenServer.call(server, {:terminate_session, session_id})
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl GenServer
  def init(opts) do
    capabilities = build_default_capabilities(opts)

    state = %{
      sessions: %{},
      capabilities: capabilities,
      server_info: %{
        name: "Prismatic MCP Server",
        version: @vsn,
        protocol_version: "2024-11-05"
      }
    }

    Logger.info("MCP.Server started with capabilities: #{inspect(Map.keys(capabilities))}")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:handle_message, json}, _from, state) do
    response_json = do_handle_message(json, state)
    {:reply, {:ok, response_json}, state}
  end

  @impl GenServer
  def handle_call({:initialize, params}, _from, state) do
    {:ok, session_id, session_info, new_state} = do_initialize(params, state)
    {:reply, {:ok, session_id, session_info}, new_state}
  end

  @impl GenServer
  def handle_call(:capabilities, _from, state) do
    {:reply, state.capabilities, state}
  end

  @impl GenServer
  def handle_call(:sessions, _from, state) do
    sessions = Map.values(state.sessions)
    {:reply, sessions, state}
  end

  @impl GenServer
  def handle_call({:terminate_session, session_id}, _from, state) do
    if Map.has_key?(state.sessions, session_id) do
      new_state = %{state | sessions: Map.delete(state.sessions, session_id)}
      Logger.info("Terminated MCP session: #{session_id}")
      {:reply, :ok, new_state}
    else
      {:reply, {:error, :not_found}, state}
    end
  end

  @impl GenServer
  def code_change("1.0.0", state, _extra) do
    # No changes needed for initial version
    {:ok, state}
  end

  def code_change("1.1.0", old_state, _extra) do
    # Example migration: Add new capability
    Logger.info("Migrating MCP.Server from v1.0.0 to v1.1.0")

    new_capabilities =
      old_state.capabilities
      |> Map.put_new(:logging, %{})

    new_state = %{old_state | capabilities: new_capabilities}

    {:ok, new_state}
  end

  def code_change(old_vsn, state, _extra) do
    Logger.warning("MCP.Server code_change from unknown version: #{inspect(old_vsn)}")
    {:ok, state}
  end

  # ============================================================================
  # Message Handling
  # ============================================================================

  defp do_handle_message(json, state) do
    with {:ok, decoded} <- Protocol.decode(json),
         {:ok, parsed} <- Protocol.parse(decoded),
         {:ok, response} <- route_message(parsed, state),
         {:ok, response_json} <- Protocol.encode(response) do
      response_json
    else
      {:error, {:json_decode_failed, _reason}} ->
        error_response = Protocol.error_response(nil, :parse_error, "Invalid JSON", nil)
        {:ok, json} = Protocol.encode(error_response)
        json

      {:error, :invalid_jsonrpc_version} ->
        error_response =
          Protocol.error_response(nil, :invalid_request, "Invalid JSON-RPC version", nil)

        {:ok, json} = Protocol.encode(error_response)
        json

      {:error, :missing_method} ->
        error_response =
          Protocol.error_response(nil, :invalid_request, "Missing required field: method", nil)

        {:ok, json} = Protocol.encode(error_response)
        json

      {:error, :missing_id} ->
        error_response =
          Protocol.error_response(nil, :invalid_request, "Missing required field: id", nil)

        {:ok, json} = Protocol.encode(error_response)
        json

      {:error, :invalid_method} ->
        error_response =
          Protocol.error_response(nil, :invalid_request, "Invalid method field", nil)

        {:ok, json} = Protocol.encode(error_response)
        json

      {:error, :unknown_message_type} ->
        error_response =
          Protocol.error_response(nil, :invalid_request, "Invalid message structure", nil)

        {:ok, json} = Protocol.encode(error_response)
        json

      {:error, reason} ->
        # Sanitize reason for JSON encoding
        sanitized_reason = inspect(reason)

        error_response =
          Protocol.error_response(nil, :internal_error, "Internal error", %{
            reason: sanitized_reason
          })

        {:ok, json} = Protocol.encode(error_response)
        json
    end
  end

  defp route_message(%{type: :request} = message, state) do
    case message.method do
      "initialize" -> handle_initialize_request(message, state)
      "ping" -> handle_ping(message)
      "tools/list" -> handle_tools_list(message)
      "tools/call" -> handle_tools_call(message)
      "resources/list" -> handle_resources_list(message)
      "resources/read" -> handle_resources_read(message)
      "prompts/list" -> handle_prompts_list(message)
      "prompts/get" -> handle_prompts_get(message)
      "introspect/modules" -> handle_introspect_modules(message)
      "introspect/module/analyze" -> handle_introspect_module_analyze(message)
      "introspect/supervision_tree" -> handle_introspect_supervision_tree(message)
      "introspect/processes" -> handle_introspect_processes(message)
      "introspect/dependencies" -> handle_introspect_dependencies(message)
      "introspect/code_path" -> handle_introspect_code_path(message)
      method -> handle_unknown_method(message, method)
    end
  end

  defp route_message(%{type: :notification} = message, _state) do
    Logger.debug("Received notification: #{message.method}")
    # Notifications don't require responses
    {:ok, :no_response}
  end

  defp route_message(%{type: :response}, _state) do
    # This is a response to our request (e.g., sampling response)
    # Handled by sampling mechanism
    {:ok, :no_response}
  end

  # ============================================================================
  # Request Handlers
  # ============================================================================

  defp handle_initialize_request(message, state) do
    params = message.params || %{}
    client_info = Map.get(params, :clientInfo) || Map.get(params, :client_info, %{})

    result = %{
      protocolVersion: "2024-11-05",
      capabilities: state.capabilities,
      serverInfo: state.server_info
    }

    Logger.info("MCP client connected: #{inspect(client_info)}")

    {:ok, Protocol.success_response(message.id, result)}
  end

  defp handle_ping(message) do
    result = %{
      status: "ok",
      timestamp: DateTime.utc_now(),
      server: "Prismatic MCP Server",
      version: @vsn
    }

    {:ok, Protocol.success_response(message.id, result)}
  end

  defp handle_tools_list(message) do
    tools = Tools.registry()

    # Format tools for MCP protocol
    formatted_tools =
      Enum.map(tools, fn tool ->
        %{
          name: tool.name,
          description: tool.description,
          inputSchema: tool.input_schema
        }
      end)

    result = %{tools: formatted_tools}
    {:ok, Protocol.success_response(message.id, result)}
  end

  defp handle_tools_call(message) do
    params = message.params || %{}
    tool_name = Map.get(params, :name) || Map.get(params, "name")
    arguments = Map.get(params, :arguments) || Map.get(params, "arguments", %{})

    case Exec.execute(tool_name, arguments) do
      {:ok, result} ->
        response_result = %{
          content: [
            %{
              type: "text",
              text: Jason.encode!(result)
            }
          ],
          isError: false
        }

        {:ok, Protocol.success_response(message.id, response_result)}

      {:error, reason} ->
        {:ok,
         Protocol.error_response(
           message.id,
           :tool_execution_failed,
           "Tool execution failed",
           %{tool: tool_name, reason: reason}
         )}
    end
  end

  defp handle_resources_list(message) do
    params = message.params || %{}

    # Extract options from params
    opts = []

    opts =
      if scheme = Map.get(params, :scheme) || Map.get(params, "scheme") do
        Keyword.put(opts, :scheme, scheme)
      else
        opts
      end

    opts =
      if limit = Map.get(params, :limit) || Map.get(params, "limit") do
        Keyword.put(opts, :limit, limit)
      else
        opts
      end

    resources = Prismatic.MCP.Resources.list_resources(opts)
    result = %{resources: resources}
    {:ok, Protocol.success_response(message.id, result)}
  end

  defp handle_resources_read(message) do
    params = message.params || %{}
    uri = Map.get(params, :uri) || Map.get(params, "uri")

    case Prismatic.MCP.Resources.read_resource(uri) do
      {:ok, content} ->
        result = %{
          contents: [content]
        }

        {:ok, Protocol.success_response(message.id, result)}

      {:error, :not_found} ->
        {:ok,
         Protocol.error_response(
           message.id,
           :resource_not_found,
           "Resource not found",
           %{uri: uri}
         )}

      {:error, reason} ->
        {:ok,
         Protocol.error_response(
           message.id,
           :internal_error,
           "Failed to read resource",
           %{uri: uri, reason: inspect(reason)}
         )}
    end
  end

  defp handle_prompts_list(message) do
    params = message.params || %{}

    # Build filters from params
    filters = %{}

    filters =
      if search = Map.get(params, :search) || Map.get(params, "search") do
        Map.put(filters, :search, search)
      else
        filters
      end

    filters =
      if tags = Map.get(params, :tags) || Map.get(params, "tags") do
        Map.put(filters, :tags, tags)
      else
        filters
      end

    filters =
      if category = Map.get(params, :category) || Map.get(params, "category") do
        Map.put(filters, :tags, [category])
      else
        filters
      end

    # Build pagination options
    opts = %{}

    opts =
      if limit = Map.get(params, :limit) || Map.get(params, "limit") do
        Map.put(opts, :page_size, limit)
      else
        Map.put(opts, :page_size, 50)
      end

    # List prompts using the Prompts context
    prompts = PrismaticWeb.Contexts.Prompts.list_prompts(filters, opts)

    # Format for MCP protocol
    formatted_prompts =
      Enum.map(prompts, fn prompt ->
        %{
          name: prompt.slug,
          description: prompt.description || prompt.title,
          arguments: format_prompt_arguments(prompt.variables)
        }
      end)

    result = %{prompts: formatted_prompts}
    {:ok, Protocol.success_response(message.id, result)}
  end

  defp handle_prompts_get(message) do
    params = message.params || %{}
    prompt_name = Map.get(params, :name) || Map.get(params, "name")

    case PrismaticWeb.Contexts.Prompts.get_prompt_by_slug(prompt_name) do
      nil ->
        {:ok,
         Protocol.error_response(
           message.id,
           :resource_not_found,
           "Prompt not found",
           %{name: prompt_name}
         )}

      prompt ->
        result = %{
          name: prompt.slug,
          description: prompt.description || prompt.title,
          arguments: format_prompt_arguments(prompt.variables),
          messages: [
            %{
              role: "user",
              content: %{
                type: "text",
                text: prompt.body
              }
            }
          ]
        }

        {:ok, Protocol.success_response(message.id, result)}
    end
  end

  # Helper to format prompt variables for MCP protocol
  defp format_prompt_arguments(nil), do: []

  defp format_prompt_arguments(variables) when is_map(variables) do
    Enum.map(variables, fn {name, var_config} ->
      %{
        name: name,
        description: var_config["description"] || "Variable #{name}",
        required: !Map.has_key?(var_config, "default")
      }
    end)
  end

  defp format_prompt_arguments(_), do: []

  # ============================================================================
  # Introspection Handlers (BEAM VM Capabilities)
  # ============================================================================

  defp handle_introspect_modules(message) do
    params = message.params || %{}
    opts = build_introspection_opts(params)

    case Introspection.list_modules(opts) do
      {:ok, modules} ->
        result = %{
          modules: Enum.map(modules, &to_string/1),
          count: length(modules)
        }

        {:ok, Protocol.success_response(message.id, result)}

      {:error, reason} ->
        {:ok,
         Protocol.error_response(
           message.id,
           :internal_error,
           "Failed to list modules",
           %{reason: reason}
         )}
    end
  end

  defp handle_introspect_module_analyze(message) do
    params = message.params || %{}
    module_name = Map.get(params, :module) || Map.get(params, "module")

    module =
      if is_binary(module_name) do
        try do
          String.to_existing_atom(module_name)
        rescue
          ArgumentError -> nil
        end
      else
        module_name
      end

    if module do
      case Introspection.analyze_module(module) do
        {:ok, analysis} ->
          # Serialize analysis result to be JSON-safe
          serialized_analysis = serialize_analysis(analysis)
          {:ok, Protocol.success_response(message.id, serialized_analysis)}

        {:error, reason} ->
          {:ok,
           Protocol.error_response(
             message.id,
             :internal_error,
             "Failed to analyze module",
             %{reason: reason}
           )}
      end
    else
      {:ok,
       Protocol.error_response(
         message.id,
         :invalid_params,
         "Invalid module name",
         %{module: module_name}
       )}
    end
  end

  # Serialize analysis results to JSON-safe format
  defp serialize_analysis(analysis) when is_map(analysis) do
    analysis
    |> Enum.map(fn {key, value} -> {key, serialize_value(value)} end)
    |> Map.new()
  end

  defp serialize_value(value) when is_list(value) do
    Enum.map(value, &serialize_value/1)
  end

  defp serialize_value(value) when is_tuple(value) do
    # Convert tuples to arrays for JSON serialization
    value
    |> Tuple.to_list()
    |> Enum.map(&serialize_value/1)
  end

  defp serialize_value(value) when is_map(value) do
    serialize_analysis(value)
  end

  defp serialize_value(value) when is_atom(value) do
    # Convert atoms to strings
    to_string(value)
  end

  defp serialize_value(value), do: value

  defp handle_introspect_supervision_tree(message) do
    params = message.params || %{}
    supervisor = Map.get(params, :supervisor) || Map.get(params, "supervisor")

    supervisor_module =
      if is_binary(supervisor) do
        try do
          String.to_existing_atom(supervisor)
        rescue
          ArgumentError -> nil
        end
      else
        supervisor
      end

    if supervisor_module do
      case Introspection.supervision_tree(supervisor_module) do
        {:ok, tree} ->
          {:ok, Protocol.success_response(message.id, tree)}

        {:error, reason} ->
          {:ok,
           Protocol.error_response(
             message.id,
             :internal_error,
             "Failed to get supervision tree",
             %{reason: reason}
           )}
      end
    else
      {:ok,
       Protocol.error_response(
         message.id,
         :invalid_params,
         "Invalid supervisor name",
         %{supervisor: supervisor}
       )}
    end
  end

  defp handle_introspect_processes(message) do
    case Introspection.list_genservers() do
      {:ok, processes} ->
        result = %{
          processes: processes,
          count: length(processes)
        }

        {:ok, Protocol.success_response(message.id, result)}

      {:error, reason} ->
        {:ok,
         Protocol.error_response(
           message.id,
           :internal_error,
           "Failed to list processes",
           %{reason: reason}
         )}
    end
  end

  defp handle_introspect_dependencies(message) do
    params = message.params || %{}
    module_name = Map.get(params, :module) || Map.get(params, "module")

    module =
      if is_binary(module_name) do
        try do
          String.to_existing_atom(module_name)
        rescue
          ArgumentError -> nil
        end
      else
        module_name
      end

    if module do
      with {:ok, forward} <- Introspection.module_dependencies(module),
           {:ok, reverse} <- Introspection.reverse_dependencies(module) do
        result = %{
          module: to_string(module),
          forward_dependencies: Enum.map(forward, &to_string/1),
          reverse_dependencies: Enum.map(reverse, &to_string/1)
        }

        {:ok, Protocol.success_response(message.id, result)}
      else
        {:error, reason} ->
          {:ok,
           Protocol.error_response(
             message.id,
             :internal_error,
             "Failed to get dependencies",
             %{reason: reason}
           )}
      end
    else
      {:ok,
       Protocol.error_response(
         message.id,
         :invalid_params,
         "Invalid module name",
         %{module: module_name}
       )}
    end
  end

  defp handle_introspect_code_path(message) do
    case Introspection.code_path_info() do
      {:ok, info} ->
        {:ok, Protocol.success_response(message.id, info)}

      {:error, reason} ->
        {:ok,
         Protocol.error_response(
           message.id,
           :internal_error,
           "Failed to get code path info",
           %{reason: reason}
         )}
    end
  end

  defp handle_unknown_method(message, method) do
    {:ok,
     Protocol.error_response(
       message.id,
       :method_not_found,
       "Method not found: #{method}",
       %{method: method}
     )}
  end

  # ============================================================================
  # Session Management
  # ============================================================================

  defp do_initialize(params, state) do
    client_info = Map.get(params, :clientInfo) || Map.get(params, :client_info, %{})
    session_id = generate_session_id()

    session = %{
      id: session_id,
      client_info: client_info,
      capabilities: state.capabilities,
      initialized_at: DateTime.utc_now()
    }

    new_state = put_in(state.sessions[session_id], session)

    session_info = %{
      protocolVersion: "2024-11-05",
      capabilities: state.capabilities,
      serverInfo: state.server_info
    }

    {:ok, session_id, session_info, new_state}
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp build_default_capabilities(opts) do
    %{
      tools: %{},
      resources: %{
        subscribe: true,
        listChanged: true
      },
      prompts: %{
        listChanged: true
      },
      sampling: %{},
      logging: %{}
    }
    |> Map.merge(Keyword.get(opts, :capabilities, %{}))
  end

  defp build_introspection_opts(params) do
    opts = []

    opts =
      if pattern = Map.get(params, :pattern) || Map.get(params, "pattern") do
        Keyword.put(opts, :pattern, Regex.compile!(pattern))
      else
        opts
      end

    opts =
      if app = Map.get(params, :application) || Map.get(params, "application") do
        app_atom = if is_binary(app), do: String.to_atom(app), else: app
        Keyword.put(opts, :application, app_atom)
      else
        opts
      end

    opts
  end

  defp generate_session_id do
    "mcp_session_" <> (:crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower))
  end
end
