defmodule PrismaticMcp.Client.Discovery do
  @moduledoc """
  MCP Endpoint Discovery Module.

  Implements multi-strategy endpoint discovery:
  1. Well-known locations (`/.well-known/mcp`, `/mcp/.well-known`)
  2. Direct MCP endpoint (`/mcp` with OPTIONS)
  3. OpenAPI spec introspection (`/openapi.json`)
  4. UI routes (`/system/mcp`, `/system/mycelium`)

  ## Discovery Flow

  ```
  ┌─────────────────────────────────────┐
  │ Try /.well-known/mcp                │
  └────────────┬────────────────────────┘
               │ Success? ─────┐
               ▼ No           ▼ Yes
  ┌─────────────────────────────────────┐
  │ Try /mcp/.well-known                │
  └────────────┬────────────────────────┘
               │ Success? ─────┐
               ▼ No           ▼ Yes
  ┌─────────────────────────────────────┐
  │ Try OPTIONS /mcp                    │
  └────────────┬────────────────────────┘
               │ Success? ─────┐
               ▼ No           ▼ Yes
  ┌─────────────────────────────────────┐
  │ Parse /openapi.json                 │
  └────────────┬────────────────────────┘
               │ Success? ─────┐
               ▼ No           ▼ Yes
  ┌─────────────────────────────────────┐
  │ Check UI routes                     │
  └────────────┬────────────────────────┘
               │ Success? ─────┐
               ▼ No           ▼ Yes
  ┌─────────────────────────────────────┐
  │ Return {:error, :no_endpoints}      │
  └─────────────────────────────────────┘
  ```

  ## Expected Endpoint Structure

      %{
        describe: "/mcp/describe" | "/api/mcp/describe",
        state: "/mcp/state" | "/api/mcp/state",
        tools: "/mcp/tools" | "/api/mcp/tools",
        exec: "/mcp/exec" | "/api/mcp/exec",
        events: "/mcp/events" | "/mcp/stream",
        jsonrpc: "/mcp/jsonrpc",
        handshake: "/mcp/handshake",
        commands: "/mcp/commands"
      }
  """

  require Logger

  @well_known_paths [
    "/.well-known/mcp",
    "/mcp/.well-known",
    "/.well-known/model-context-protocol"
  ]

  @mcp_base_paths [
    "/mcp",
    "/api/mcp",
    "/v1/mcp"
  ]

  @ui_paths [
    "/system/mcp",
    "/system/mycelium"
  ]

  @required_endpoints [:describe, :tools, :exec]

  @doc """
  Discovers MCP endpoints from the given base URL.

  Returns `{:ok, endpoints}` on success or `{:error, reason}` if discovery fails.

  ## Examples

      {:ok, endpoints} = Discovery.discover_endpoints("http://localhost:4000", 30_000)

      # Returns:
      %{
        describe: "/api/mcp/describe",
        state: "/api/mcp/state",
        tools: "/api/mcp/tools",
        exec: "/api/mcp/exec",
        events: "/api/mcp/events",
        handshake: "/api/mcp/handshake"
      }
  """
  @spec discover_endpoints(term(), term()) :: term()
  def discover_endpoints(base_url, timeout \\ :timer.seconds(30)) do
    Logger.info("[MCP Discovery] Starting discovery for: #{base_url}")

    with {:error, _} <- try_well_known_discovery(base_url, timeout),
         {:error, _} <- try_mcp_base_discovery(base_url, timeout),
         {:error, _} <- try_openapi_discovery(base_url, timeout),
         {:error, _} <- try_ui_discovery(base_url, timeout) do
      Logger.error("[MCP Discovery] All discovery strategies failed")
      {:error, :no_endpoints_found}
    else
      {:ok, endpoints} -> validate_and_return_endpoints(endpoints)
    end
  end

  # Well-known location discovery
  defp try_well_known_discovery(base_url, timeout) do
    Enum.reduce_while(@well_known_paths, {:error, :not_found}, fn path, _acc ->
      url = URI.merge(base_url, path) |> to_string()
      Logger.debug("[MCP Discovery] Trying well-known: #{url}")

      case http_get(url, timeout) do
        {:ok, %{status: 200, body: body}} ->
          case Jason.decode(body) do
            {:ok, %{"endpoints" => endpoints}} when is_map(endpoints) ->
              Logger.info("[MCP Discovery] Well-known discovery successful: #{path}")
              {:halt, {:ok, parse_endpoints(endpoints)}}

            _ ->
              {:cont, {:error, :invalid_response}}
          end

        _ ->
          {:cont, {:error, :not_found}}
      end
    end)
  end

  # Direct MCP base path discovery
  defp try_mcp_base_discovery(base_url, timeout) do
    Enum.reduce_while(@mcp_base_paths, {:error, :not_found}, fn base_path, _acc ->
      Logger.debug("[MCP Discovery] Trying MCP base: #{base_path}")

      # Try OPTIONS to see what's available
      options_url = URI.merge(base_url, base_path) |> to_string()

      case http_options(options_url, timeout) do
        {:ok, %{status: status, headers: headers}} when status in [200, 204] ->
          allowed_methods = extract_allowed_methods(headers)

          if "GET" in allowed_methods or "POST" in allowed_methods do
            # Assume standard MCP structure
            endpoints = build_standard_mcp_endpoints(base_path)
            Logger.info("[MCP Discovery] MCP base discovery successful: #{base_path}")
            {:halt, {:ok, endpoints}}
          else
            {:cont, {:error, :no_methods}}
          end

        _ ->
          # Try GET on /describe as fallback
          describe_url = URI.merge(base_url, "#{base_path}/describe") |> to_string()

          case http_get(describe_url, timeout) do
            {:ok, %{status: 200}} ->
              endpoints = build_standard_mcp_endpoints(base_path)
              Logger.info("[MCP Discovery] MCP base discovery via /describe: #{base_path}")
              {:halt, {:ok, endpoints}}

            _ ->
              {:cont, {:error, :not_found}}
          end
      end
    end)
  end

  # OpenAPI spec introspection
  defp try_openapi_discovery(base_url, timeout) do
    openapi_paths = ["/openapi.json", "/api/openapi.json", "/swagger.json"]

    Enum.reduce_while(openapi_paths, {:error, :not_found}, fn path, _acc ->
      url = URI.merge(base_url, path) |> to_string()
      Logger.debug("[MCP Discovery] Trying OpenAPI: #{url}")

      case http_get(url, timeout) do
        {:ok, %{status: 200, body: body}} ->
          case Jason.decode(body) do
            {:ok, openapi_spec} ->
              case extract_mcp_paths_from_openapi(openapi_spec) do
                {:ok, endpoints} when map_size(endpoints) > 0 ->
                  Logger.info("[MCP Discovery] OpenAPI discovery successful")
                  {:halt, {:ok, endpoints}}

                _ ->
                  {:cont, {:error, :no_mcp_paths}}
              end

            _ ->
              {:cont, {:error, :invalid_json}}
          end

        _ ->
          {:cont, {:error, :not_found}}
      end
    end)
  end

  # UI route discovery
  defp try_ui_discovery(base_url, timeout) do
    Enum.reduce_while(@ui_paths, {:error, :not_found}, fn path, _acc ->
      url = URI.merge(base_url, path) |> to_string()
      Logger.debug("[MCP Discovery] Trying UI route: #{url}")

      case http_get(url, timeout) do
        {:ok, %{status: 200, body: body}} ->
          # Look for MCP endpoint references in HTML/JSON
          case extract_endpoints_from_ui_response(body) do
            {:ok, endpoints} when map_size(endpoints) > 0 ->
              Logger.info("[MCP Discovery] UI route discovery successful: #{path}")
              {:halt, {:ok, endpoints}}

            _ ->
              {:cont, {:error, :no_endpoints_in_ui}}
          end

        _ ->
          {:cont, {:error, :not_found}}
      end
    end)
  end

  # Build standard MCP endpoint structure
  defp build_standard_mcp_endpoints(base_path) do
    %{
      describe: "#{base_path}/describe",
      state: "#{base_path}/state",
      tools: "#{base_path}/tools",
      exec: "#{base_path}/exec",
      events: "#{base_path}/events",
      jsonrpc: "#{base_path}/jsonrpc",
      handshake: "#{base_path}/handshake",
      commands: "#{base_path}/commands",
      stream: "#{base_path}/stream"
    }
  end

  # Parse endpoints from well-known response
  defp parse_endpoints(endpoints_data) when is_map(endpoints_data) do
    Enum.reduce(endpoints_data, %{}, fn {key, value}, acc ->
      try do
        endpoint_atom = String.to_existing_atom(key)
        Map.put(acc, endpoint_atom, value)
      rescue
        ArgumentError -> acc
      end
    end)
  end

  # Extract MCP paths from OpenAPI spec
  defp extract_mcp_paths_from_openapi(%{"paths" => paths}) when is_map(paths) do
    mcp_endpoints =
      paths
      |> Enum.filter(fn {path, _} -> String.contains?(path, "/mcp") end)
      |> Enum.reduce(%{}, fn {path, _methods}, acc ->
        cond do
          String.ends_with?(path, "/describe") -> Map.put(acc, :describe, path)
          String.ends_with?(path, "/state") -> Map.put(acc, :state, path)
          String.ends_with?(path, "/tools") -> Map.put(acc, :tools, path)
          String.ends_with?(path, "/exec") -> Map.put(acc, :exec, path)
          String.ends_with?(path, "/events") -> Map.put(acc, :events, path)
          String.ends_with?(path, "/jsonrpc") -> Map.put(acc, :jsonrpc, path)
          String.ends_with?(path, "/handshake") -> Map.put(acc, :handshake, path)
          String.ends_with?(path, "/commands") -> Map.put(acc, :commands, path)
          String.ends_with?(path, "/stream") -> Map.put(acc, :stream, path)
          true -> acc
        end
      end)

    if map_size(mcp_endpoints) > 0 do
      {:ok, mcp_endpoints}
    else
      {:error, :no_mcp_paths}
    end
  end

  defp extract_mcp_paths_from_openapi(_), do: {:error, :invalid_spec}

  # Extract endpoints from UI response (HTML or JSON)
  defp extract_endpoints_from_ui_response(body) do
    # Try parsing as JSON first
    case Jason.decode(body) do
      {:ok, %{"mcp_endpoints" => endpoints}} when is_map(endpoints) ->
        {:ok, parse_endpoints(endpoints)}

      {:ok, %{"endpoints" => endpoints}} when is_map(endpoints) ->
        {:ok, parse_endpoints(endpoints)}

      _ ->
        # Try extracting from HTML
        extract_from_html(body)
    end
  end

  defp extract_from_html(html_body) do
    # Simple pattern matching for MCP endpoint URLs in HTML
    patterns = [
      ~r{"/(?:api/)?mcp/describe"},
      ~r{"/(?:api/)?mcp/tools"},
      ~r{"/(?:api/)?mcp/exec"}
    ]

    endpoints =
      Enum.reduce(patterns, %{}, fn pattern, acc ->
        case Regex.run(pattern, html_body) do
          [path] ->
            cond do
              String.ends_with?(path, "/describe") ->
                base = String.trim_trailing(path, "/describe")
                Map.merge(acc, build_standard_mcp_endpoints(base))

              true ->
                acc
            end

          _ ->
            acc
        end
      end)

    if map_size(endpoints) > 0 do
      {:ok, endpoints}
    else
      {:error, :no_endpoints_found}
    end
  end

  # Validate discovered endpoints
  defp validate_and_return_endpoints(endpoints) do
    required_present? = Enum.all?(@required_endpoints, &Map.has_key?(endpoints, &1))

    if required_present? do
      Logger.info("[MCP Discovery] Validation passed: #{inspect(Map.keys(endpoints))}")
      {:ok, endpoints}
    else
      missing = @required_endpoints -- Map.keys(endpoints)
      Logger.error("[MCP Discovery] Validation failed, missing: #{inspect(missing)}")
      {:error, {:missing_required_endpoints, missing}}
    end
  end

  # Extract allowed methods from OPTIONS response headers
  defp extract_allowed_methods(headers) do
    headers
    |> Enum.find_value([], fn
      {"allow", value} -> String.split(value, ",") |> Enum.map(&String.trim/1)
      {"Allow", value} -> String.split(value, ",") |> Enum.map(&String.trim/1)
      _ -> nil
    end)
  end

  # HTTP client helpers using Req
  defp http_get(url, timeout) do
    case Req.get(url,
           headers: [{"accept", "application/json"}],
           receive_timeout: timeout,
           retry: false
         ) do
      {:ok, %Req.Response{status: status, body: body, headers: response_headers}} ->
        {:ok, %{status: status, body: body, headers: Map.to_list(response_headers)}}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    error ->
      Logger.warning("[MCP Discovery] HTTP GET failed: #{inspect(error)}")
      {:error, error}
  end

  defp http_options(url, timeout) do
    case Req.request(method: :options, url: url, receive_timeout: timeout, retry: false) do
      {:ok, %Req.Response{status: status, headers: headers}} ->
        {:ok, %{status: status, headers: Map.to_list(headers)}}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    error ->
      Logger.warning("[MCP Discovery] HTTP OPTIONS failed: #{inspect(error)}")
      {:error, error}
  end
end
