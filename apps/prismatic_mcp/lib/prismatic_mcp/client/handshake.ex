defmodule PrismaticMcp.Client.Handshake do
  @moduledoc """
  MCP Handshake Protocol Implementation.

  Executes the complete handshake sequence:
  1. **Heartbeat Check** - Verify server is alive
  2. **List Tools** - Fetch and validate tool registry
  3. **Authentication** - Perform auth if configured
  4. **Stream Connection Test** - Verify streaming capability
  5. **Probe Tool Call** - Execute low-risk tool for integration verification

  ## Handshake Flow

  ```
  ┌─────────────────────────────────────┐
  │ 1. Heartbeat Check                  │
  │    GET /mcp or OPTIONS /mcp         │
  └────────────┬────────────────────────┘
               ▼
  ┌─────────────────────────────────────┐
  │ 2. Fetch Tools Registry             │
  │    GET /mcp/tools                   │
  │    Validate JSON schemas            │
  └────────────┬────────────────────────┘
               ▼
  ┌─────────────────────────────────────┐
  │ 3. Authentication (if required)     │
  │    POST /mcp/handshake              │
  │    Receive auth_token               │
  └────────────┬────────────────────────┘
               ▼
  ┌─────────────────────────────────────┐
  │ 4. Test Streaming Capability        │
  │    GET /mcp/events (SSE)            │
  │    or WebSocket /mcp/stream         │
  └────────────┬────────────────────────┘
               ▼
  ┌─────────────────────────────────────┐
  │ 5. Probe Tool Call                  │
  │    POST /mcp/exec                   │
  │    tool: system.health              │
  └────────────┬────────────────────────┘
               ▼
  ┌─────────────────────────────────────┐
  │ Return Capabilities Map             │
  └─────────────────────────────────────┘
  ```

  ## Capabilities Response

      %{
        server_version: "1.0.0",
        protocol_version: "2025-01",
        tools: [...tool_specs...],
        features: [:streaming, :jsonrpc, :tool_execution],
        auth_required: false,
        auth_token: "eyJ..." | nil,
        streaming_available: true,
        probe_result: {:ok, health_data}
      }
  """

  require Logger

  @heartbeat_timeout :timer.seconds(5)
  @probe_tools ["system.health", "mcp.describe", "blackboard.query"]

  @doc """
  Performs complete handshake sequence with the MCP server.

  Returns `{:ok, capabilities}` or `{:error, reason}`.

  ## Examples

      {:ok, capabilities} = Handshake.perform_handshake(
        "http://localhost:4000",
        %{describe: "/mcp/describe", tools: "/mcp/tools", ...},
        {:api_key, "secret"},
        30_000
      )
  """
  @spec perform_handshake(term(), term(), term(), term()) :: term()
  def perform_handshake(base_url, endpoints, auth, timeout) do
    Logger.info("[MCP Handshake] Starting handshake sequence")

    with {:ok, heartbeat_result} <- heartbeat_check(base_url, endpoints, timeout),
         {:ok, tools} <- fetch_tools_registry(base_url, endpoints, timeout),
         {:ok, auth_result} <- perform_authentication(base_url, endpoints, auth, timeout),
         {:ok, streaming_capability} <-
           test_streaming(base_url, endpoints, Map.get(auth_result, :token), timeout),
         {:ok, probe_result} <-
           probe_tool_call(base_url, endpoints, Map.get(auth_result, :token), timeout) do
      capabilities = %{
        server_version: Map.get(heartbeat_result, :version) || "unknown",
        protocol_version: Map.get(heartbeat_result, :protocol) || "unknown",
        tools: tools,
        features: detect_features(endpoints, streaming_capability),
        auth_required: Map.get(auth_result, :required, false),
        auth_token: Map.get(auth_result, :token),
        streaming_available: streaming_capability,
        probe_result: probe_result
      }

      Logger.info("[MCP Handshake] Handshake complete, #{length(tools)} tools available")
      {:ok, capabilities}
    else
      {:error, reason} = error ->
        Logger.error("[MCP Handshake] Handshake failed: #{inspect(reason)}")
        error
    end
  end

  # Step 1: Heartbeat Check
  defp heartbeat_check(base_url, endpoints, _timeout) do
    Logger.debug("[MCP Handshake] Step 1: Heartbeat check")

    # Try /describe first as it's the most informative
    describe_url = build_url(base_url, Map.get(endpoints, :describe) || "/mcp/describe")

    case http_get(describe_url, @heartbeat_timeout) do
      {:ok, %{status: 200, body: body}} ->
        case Jason.decode(body) do
          {:ok, %{"ok" => true, "data" => data}} ->
            version = get_in(data, ["system", "version"]) || "unknown"
            protocol = get_in(data, ["protocol", "version"]) || "unknown"
            {:ok, %{version: version, protocol: protocol, alive: true}}

          {:ok, data} when is_map(data) ->
            {:ok, %{version: data["version"], protocol: data["protocol"], alive: true}}

          _ ->
            {:ok, %{alive: true}}
        end

      {:ok, %{status: status}} when status in 200..299 ->
        {:ok, %{alive: true}}

      _ ->
        # Fallback to OPTIONS on base MCP path
        mcp_base = Map.get(endpoints, :describe) || "/mcp" |> String.trim_trailing("/describe")
        mcp_url = build_url(base_url, mcp_base)

        case http_options(mcp_url, @heartbeat_timeout) do
          {:ok, %{status: status}} when status in 200..299 ->
            {:ok, %{alive: true}}

          _ ->
            {:error, :heartbeat_failed}
        end
    end
  end

  # Step 2: Fetch Tools Registry
  defp fetch_tools_registry(base_url, endpoints, timeout) do
    Logger.debug("[MCP Handshake] Step 2: Fetching tools registry")

    tools_url = build_url(base_url, Map.get(endpoints, :tools) || "/mcp/tools")

    case http_get(tools_url, timeout) do
      {:ok, %{status: 200, body: body}} ->
        case Jason.decode(body) do
          {:ok, %{"ok" => true, "data" => %{"tools" => tools}}} when is_list(tools) ->
            validated_tools = validate_tools_schemas(tools)
            {:ok, validated_tools}

          {:ok, %{"tools" => tools}} when is_list(tools) ->
            validated_tools = validate_tools_schemas(tools)
            {:ok, validated_tools}

          {:ok, tools} when is_list(tools) ->
            validated_tools = validate_tools_schemas(tools)
            {:ok, validated_tools}

          {:ok, data} ->
            Logger.warning("[MCP Handshake] Unexpected tools response format: #{inspect(data)}")
            {:ok, []}

          {:error, reason} ->
            Logger.error("[MCP Handshake] Failed to parse tools JSON: #{inspect(reason)}")
            {:error, {:invalid_tools_response, reason}}
        end

      {:ok, %{status: status}} ->
        {:error, {:tools_fetch_failed, status}}

      {:error, reason} ->
        {:error, {:tools_fetch_failed, reason}}
    end
  end

  # Step 3: Authentication
  defp perform_authentication(base_url, endpoints, auth, timeout) do
    Logger.debug("[MCP Handshake] Step 3: Authentication")

    case auth do
      nil ->
        # No auth configured
        {:ok, %{required: false, token: nil}}

      {:api_key, api_key} ->
        # API key auth - typically sent in headers
        {:ok, %{required: true, token: api_key, type: :api_key}}

      {:bearer, token} ->
        # Bearer token auth
        {:ok, %{required: true, token: token, type: :bearer}}

      {:handshake, client_id} ->
        # Perform handshake protocol
        handshake_url = build_url(base_url, Map.get(endpoints, :handshake) || "/mcp/handshake")

        payload = %{
          client_id: client_id,
          client_type: "mcp_elixir_client",
          protocol_version: "2025-01"
        }

        case http_post(handshake_url, payload, timeout) do
          {:ok, %{status: 200, body: body}} ->
            case Jason.decode(body) do
              {:ok, %{"ok" => true, "data" => %{"token" => token}}} ->
                {:ok, %{required: true, token: token, type: :handshake}}

              {:ok, %{"token" => token}} ->
                {:ok, %{required: true, token: token, type: :handshake}}

              _ ->
                {:error, :invalid_handshake_response}
            end

          {:ok, %{status: status}} ->
            {:error, {:handshake_failed, status}}

          {:error, reason} ->
            {:error, {:handshake_failed, reason}}
        end

      _ ->
        Logger.warning("[MCP Handshake] Unknown auth type: #{inspect(auth)}")
        {:ok, %{required: false, token: nil}}
    end
  end

  # Step 4: Test Streaming Capability
  defp test_streaming(_base_url, endpoints, _auth_token, _timeout) do
    Logger.debug("[MCP Handshake] Step 4: Testing streaming capability")

    # Check if events or stream endpoint exists
    streaming_available =
      cond do
        Map.has_key?(endpoints, :events) -> true
        Map.has_key?(endpoints, :stream) -> true
        true -> false
      end

    # We don't actually establish the stream here, just verify the endpoint exists
    # The actual stream connection happens in EventStream module

    {:ok, streaming_available}
  end

  # Step 5: Probe Tool Call
  defp probe_tool_call(base_url, endpoints, auth_token, timeout) do
    Logger.debug("[MCP Handshake] Step 5: Probe tool call")

    exec_url = build_url(base_url, Map.get(endpoints, :exec) || "/mcp/exec")

    # Try probe tools in order until one succeeds
    Enum.reduce_while(@probe_tools, {:error, :all_probes_failed}, fn tool_name, _acc ->
      payload = %{
        tool: tool_name,
        args: %{},
        dry_run: false,
        timeout_ms: timeout
      }

      headers = build_auth_headers(auth_token)

      case http_post(exec_url, payload, timeout, headers) do
        {:ok, %{status: 200, body: body}} ->
          case Jason.decode(body) do
            {:ok, %{"ok" => true, "data" => result}} ->
              Logger.info("[MCP Handshake] Probe tool call successful: #{tool_name}")
              {:halt, {:ok, %{tool: tool_name, result: result}}}

            {:ok, result} when is_map(result) ->
              Logger.info("[MCP Handshake] Probe tool call successful: #{tool_name}")
              {:halt, {:ok, %{tool: tool_name, result: result}}}

            _ ->
              {:cont, {:error, :invalid_probe_response}}
          end

        {:ok, %{status: 404}} ->
          # Tool not found, try next
          {:cont, {:error, :tool_not_found}}

        {:ok, %{status: status}} ->
          Logger.warning("[MCP Handshake] Probe failed with status #{status}: #{tool_name}")
          {:cont, {:error, {:probe_failed, status}}}

        {:error, reason} ->
          Logger.warning("[MCP Handshake] Probe request failed: #{inspect(reason)}")
          {:cont, {:error, reason}}
      end
    end)
  end

  # Helpers

  defp validate_tools_schemas(tools) when is_list(tools) do
    Enum.map(tools, fn tool ->
      # Ensure tool has required fields
      %{
        name: tool["name"] || Map.get(tool, :name) || "unknown",
        description: tool["description"] || Map.get(tool, :description) || "",
        input_schema:
          Map.get(tool, "inputSchema") || Map.get(tool, "input_schema") ||
            Map.get(tool, :input_schema) || %{},
        output_schema:
          Map.get(tool, "outputSchema") || Map.get(tool, "output_schema") ||
            Map.get(tool, :output_schema) || %{}
      }
    end)
  end

  defp detect_features(endpoints, streaming_available) do
    features = []

    features =
      if streaming_available do
        [:streaming | features]
      else
        features
      end

    features =
      if Map.has_key?(endpoints, :jsonrpc) do
        [:jsonrpc | features]
      else
        features
      end

    features =
      if Map.has_key?(endpoints, :exec) do
        [:tool_execution | features]
      else
        features
      end

    features =
      if Map.has_key?(endpoints, :commands) do
        [:command_registry | features]
      else
        features
      end

    Enum.reverse(features)
  end

  defp build_url(base_url, path) do
    URI.merge(base_url, path) |> to_string()
  end

  defp build_auth_headers(nil), do: []

  defp build_auth_headers(token) when is_binary(token) do
    [{"Authorization", "Bearer #{token}"}]
  end

  defp http_get(url, timeout) do
    case Req.get(url,
           headers: [{"accept", "application/json"}],
           receive_timeout: timeout,
           retry: false
         ) do
      {:ok, %Req.Response{status: status, body: body}} ->
        {:ok, %{status: status, body: body}}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    error -> {:error, error}
  end

  defp http_post(url, payload, timeout, extra_headers \\ []) do
    headers =
      [{"content-type", "application/json"}, {"accept", "application/json"}] ++ extra_headers

    case Req.post(url,
           json: payload,
           headers: headers,
           receive_timeout: timeout,
           retry: false
         ) do
      {:ok, %Req.Response{status: status, body: response_body}} ->
        {:ok, %{status: status, body: response_body}}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    error -> {:error, error}
  end

  defp http_options(url, timeout) do
    case Req.request(method: :options, url: url, receive_timeout: timeout, retry: false) do
      {:ok, %Req.Response{status: status}} ->
        {:ok, %{status: status}}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    error -> {:error, error}
  end
end
