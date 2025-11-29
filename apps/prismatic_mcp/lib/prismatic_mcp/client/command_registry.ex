defmodule PrismaticMcp.Client.CommandRegistry do
  @moduledoc """
  MCP Slash Command Registration Module.

  Dynamically registers slash commands with the MCP server.

  ## Command Structure

      %{
        name: "archer-supreme",
        description: "Deploy ARCHER for impossible missions",
        parameters: [
          %{name: "mission", type: "string", required: true, description: "Mission objective"},
          %{name: "confidence", type: "string", default: "supreme", description: "Confidence level"}
        ],
        handler: &ArcherSupremeHandler.handle/1,
        category: "tactical",
        examples: [
          "/archer-supreme mission=\"Fix critical bug\" confidence=\"supreme\"",
          "/archer-supreme mission=\"Implement MCP client\""
        ]
      }

  ## Registration Flow

  ```
  ┌─────────────────────────────────────┐
  │ 1. Validate Command Spec            │
  │    Check required fields            │
  └────────────┬────────────────────────┘
               ▼
  ┌─────────────────────────────────────┐
  │ 2. Build Registration Payload       │
  │    POST /mcp/commands               │
  └────────────┬────────────────────────┘
               ▼
  ┌─────────────────────────────────────┐
  │ 3. Send Registration Request        │
  │    Include command metadata         │
  └────────────┬────────────────────────┘
               ▼
  ┌─────────────────────────────────────┐
  │ 4. Receive Command ID               │
  │    Server assigns unique ID         │
  └────────────┬────────────────────────┘
               ▼
  ┌─────────────────────────────────────┐
  │ Return {:ok, command_id}            │
  └─────────────────────────────────────┘
  ```

  ## Examples

      {:ok, command_id} = CommandRegistry.register(
        "http://localhost:4000",
        %{commands: "/mcp/commands"},
        "auth_token",
        %{
          name: "archer-supreme",
          description: "Deploy ARCHER for impossible missions",
          parameters: [
            %{name: "mission", type: "string", required: true}
          ],
          handler: &ArcherSupremeHandler.handle/1
        }
      )
  """

  require Logger

  @required_fields [:name, :description]
  @doc """
  Registers a slash command with the MCP server.

  Returns `{:ok, command_id}` or `{:error, reason}`.

  ## Parameters

  - `base_url` - Base URL of the MCP server
  - `endpoints` - Map of discovered endpoints
  - `auth_token` - Authentication token (optional)
  - `command_spec` - Command specification map

  ## Command Spec Fields

  - `:name` (required) - Command name (without slash)
  - `:description` (required) - Human-readable description
  - `:parameters` (optional) - List of parameter specifications
  - `:handler` (optional) - Function to handle command execution
  - `:category` (optional) - Command category for grouping
  - `:examples` (optional) - List of usage examples
  - `:permissions` (optional) - Required permissions

  ## Examples

      {:ok, command_id} = CommandRegistry.register(
        "http://localhost:4000",
        %{commands: "/mcp/commands"},
        nil,
        %{
          name: "health-check",
          description: "Check system health",
          parameters: []
        }
      )
  """
  @spec register(term(), term(), term(), term()) :: term()
  def register(base_url, endpoints, auth_token, command_spec) do
    Logger.debug("[MCP CommandRegistry] Registering command: #{command_spec.name}")

    case validate_command_spec(command_spec) do
      :ok ->
        commands_url = build_url(base_url, Map.get(endpoints, :commands) || "/mcp/commands")

        payload = build_registration_payload(command_spec)
        headers = build_auth_headers(auth_token)

        case http_post(commands_url, payload, :timer.seconds(30), headers) do
          {:ok, %{status: 200, body: body}} ->
            parse_registration_response(body, command_spec.name)

          {:ok, %{status: 201, body: body}} ->
            parse_registration_response(body, command_spec.name)

          {:ok, %{status: 400, body: body}} ->
            parse_error_response(body, :bad_request)

          {:ok, %{status: 401}} ->
            {:error, :unauthorized}

          {:ok, %{status: 409}} ->
            {:error, {:command_already_exists, command_spec.name}}

          {:ok, %{status: 422, body: body}} ->
            parse_error_response(body, :validation_failed)

          {:ok, %{status: status}} ->
            {:error, {:unexpected_status, status}}

          {:error, reason} ->
            {:error, {:request_failed, reason}}
        end

      {:error, reason} = error ->
        Logger.error("[MCP CommandRegistry] Invalid command spec: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Lists all registered commands.

  Returns `{:ok, commands}` or `{:error, reason}`.

  ## Examples

      {:ok, commands} = CommandRegistry.list(
        "http://localhost:4000",
        %{commands: "/mcp/commands"},
        "auth_token"
      )
  """
  @spec list(term(), term(), term()) :: term()
  def list(base_url, endpoints, auth_token) do
    commands_url = build_url(base_url, Map.get(endpoints, :commands) || "/mcp/commands")
    headers = build_auth_headers(auth_token)

    case http_get(commands_url, :timer.seconds(10), headers) do
      {:ok, %{status: 200, body: body}} ->
        case Jason.decode(body) do
          {:ok, %{"ok" => true, "data" => %{"commands" => commands}}} when is_list(commands) ->
            {:ok, commands}

          {:ok, %{"commands" => commands}} when is_list(commands) ->
            {:ok, commands}

          {:ok, commands} when is_list(commands) ->
            {:ok, commands}

          _ ->
            {:error, :invalid_response}
        end

      {:ok, %{status: status}} ->
        {:error, {:unexpected_status, status}}

      {:error, reason} ->
        {:error, {:request_failed, reason}}
    end
  end

  # Validation

  defp validate_command_spec(spec) do
    missing_fields = @required_fields -- Map.keys(spec)

    if Enum.empty?(missing_fields) do
      :ok
    else
      {:error, {:missing_required_fields, missing_fields}}
    end
  end

  # Payload Building

  defp build_registration_payload(command_spec) do
    %{
      name: command_spec.name,
      description: command_spec.description,
      parameters: Map.get(command_spec, :parameters) || [],
      category: Map.get(command_spec, :category) || "general",
      examples: Map.get(command_spec, :examples) || [],
      permissions: Map.get(command_spec, :permissions) || []
    }
  end

  # Response Parsing

  defp parse_registration_response(body, command_name) do
    case Jason.decode(body) do
      {:ok, %{"ok" => true, "data" => %{"command_id" => command_id}}} ->
        Logger.info(
          "[MCP CommandRegistry] Command registered: #{command_name} (ID: #{command_id})"
        )

        {:ok, command_id}

      {:ok, %{"command_id" => command_id}} ->
        Logger.info(
          "[MCP CommandRegistry] Command registered: #{command_name} (ID: #{command_id})"
        )

        {:ok, command_id}

      {:ok, %{"id" => command_id}} ->
        Logger.info(
          "[MCP CommandRegistry] Command registered: #{command_name} (ID: #{command_id})"
        )

        {:ok, command_id}

      _ ->
        # Generate a client-side ID if server doesn't provide one
        command_id = Base.encode16(:crypto.strong_rand_bytes(8))

        Logger.info(
          "[MCP CommandRegistry] Command registered: #{command_name} (ID: #{command_id})"
        )

        {:ok, command_id}
    end
  end

  defp parse_error_response(body, error_type) do
    case Jason.decode(body) do
      {:ok, %{"ok" => false, "error" => %{"message" => message}}} ->
        {:error, {error_type, message}}

      {:ok, %{"error" => error}} when is_binary(error) ->
        {:error, {error_type, error}}

      _ ->
        {:error, error_type}
    end
  end

  # Helpers

  defp build_url(base_url, path) do
    URI.merge(base_url, path) |> to_string()
  end

  defp build_auth_headers(nil) do
    [{"Content-Type", "application/json"}, {"Accept", "application/json"}]
  end

  defp build_auth_headers(token) when is_binary(token) do
    [
      {"Content-Type", "application/json"},
      {"Accept", "application/json"},
      {"Authorization", "Bearer #{token}"}
    ]
  end

  defp http_post(url, payload, timeout, headers) do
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

  defp http_get(url, timeout, headers) do
    case Req.get(url,
           headers: headers,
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
end
