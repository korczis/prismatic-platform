# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticWeb.SdkPlaygroundLive.ApiClient do
  @moduledoc """
  HTTP client for interacting with Prismatic API endpoints.

  Handles endpoint discovery, request execution, and response processing
  for the SDK Playground. Integrates with the Prismatic API on port 4004.
  """

  require Logger

  @api_base_url "http://localhost:4004/api/v1"
  @timeout 30_000

  @type endpoint :: %{
          path: String.t(),
          method: String.t(),
          description: String.t(),
          parameters: list(map()),
          responses: map(),
          tags: list(String.t())
        }

  @type auth_config :: %{
          method: :bearer | :api_key | :oauth,
          token: String.t(),
          api_key: String.t(),
          oauth: map()
        }

  @doc """
  Discovers all available API endpoints from the Prismatic API.
  """
  @spec discover_endpoints() :: list(endpoint())
  def discover_endpoints do
    case make_request(:get, "/endpoints", %{}, %{}) do
      {:ok, %{"endpoints" => endpoints}} ->
        Enum.map(endpoints, &normalize_endpoint/1)

      {:ok, %{"data" => endpoints}} when is_list(endpoints) ->
        Enum.map(endpoints, &normalize_endpoint/1)

      {:ok, %{"data" => endpoints, "count" => _}} ->
        Enum.map(endpoints, &normalize_endpoint/1)

      {:error, reason} ->
        Logger.warning("Failed to discover endpoints", reason: reason)
        build_fallback_endpoints()
    end
  end

  @doc """
  Executes an API request with the given endpoint, parameters, and auth configuration.
  """
  @spec execute_request(endpoint(), map(), auth_config()) :: {:ok, term()} | {:error, term()}
  def execute_request(endpoint, params, auth_config) do
    headers = build_auth_headers(auth_config)

    case endpoint.method do
      method when method in ["GET", "DELETE"] ->
        url_with_params = build_url_with_query_params(endpoint.path, params)
        make_request(http_method_to_atom(method), url_with_params, %{}, headers)

      method when method in ["POST", "PUT", "PATCH"] ->
        make_request(http_method_to_atom(method), endpoint.path, params, headers)

      _ ->
        {:error, "Unsupported HTTP method: #{endpoint.method}"}
    end
  end

  @doc """
  Tests the health of the Prismatic API.
  """
  @spec health_check() :: {:ok, map()} | {:error, term()}
  def health_check do
    make_request(:get, "/health", %{}, %{})
  end

  # Private Functions

  # ZERO:SAFE - explicit HTTP method atom mapping, no String.to_atom
  @spec http_method_to_atom(String.t()) :: atom()
  defp http_method_to_atom(method) do
    case String.downcase(method) do
      "get" -> :get
      "post" -> :post
      "put" -> :put
      "patch" -> :patch
      "delete" -> :delete
      "head" -> :head
      "options" -> :options
    end
  end

  @spec make_request(atom(), String.t(), map(), map()) :: {:ok, term()} | {:error, term()}
  defp make_request(method, path, body, headers) do
    url = @api_base_url <> path

    request_headers =
      headers
      |> Map.put("Content-Type", "application/json")
      |> Map.put("Accept", "application/json")
      |> Map.put("User-Agent", "Prismatic-SDK-Playground/1.0")
      |> Enum.to_list()

    request_body = if body == %{}, do: "", else: Jason.encode!(body)

    Logger.debug("API Request",
      method: method,
      url: url,
      headers: request_headers,
      body: request_body
    )

    case HTTPoison.request(method, url, request_body, request_headers, timeout: @timeout) do
      {:ok, %HTTPoison.Response{status_code: status, body: response_body}}
      when status in 200..299 ->
        case Jason.decode(response_body) do
          {:ok, parsed} -> {:ok, parsed}
          {:error, _} -> {:ok, response_body}
        end

      {:ok, %HTTPoison.Response{status_code: status, body: response_body}} ->
        error_data =
          case Jason.decode(response_body) do
            {:ok, parsed} -> parsed
            {:error, _} -> %{"error" => response_body}
          end

        {:error, %{status_code: status, error: error_data}}

      {:error, %HTTPoison.Error{reason: reason}} ->
        {:error, %{connection_error: reason}}
    end
  end

  @spec build_auth_headers(auth_config()) :: map()
  defp build_auth_headers(%{method: :bearer, token: token}) when token != "" do
    %{"Authorization" => "Bearer #{token}"}
  end

  defp build_auth_headers(%{method: :api_key, api_key: api_key}) when api_key != "" do
    %{"X-API-Key" => api_key}
  end

  defp build_auth_headers(%{method: :oauth, oauth: %{access_token: token}}) when token != "" do
    %{"Authorization" => "Bearer #{token}"}
  end

  defp build_auth_headers(_), do: %{}

  @spec build_url_with_query_params(String.t(), map()) :: String.t()
  defp build_url_with_query_params(path, params) when params == %{}, do: path

  defp build_url_with_query_params(path, params) do
    query_string =
      Enum.map_join(params, "&", fn {key, value} -> "#{key}=#{URI.encode_www_form(to_string(value))}" end)

    "#{path}?#{query_string}"
  end

  @spec normalize_endpoint(map()) :: endpoint()
  defp normalize_endpoint(endpoint) do
    %{
      path: Map.get(endpoint, "path", ""),
      method: Map.get(endpoint, "method", "GET"),
      description: Map.get(endpoint, "description", ""),
      parameters: Map.get(endpoint, "parameters", []),
      responses: Map.get(endpoint, "responses", %{}),
      tags: Map.get(endpoint, "tags", [])
    }
  end

  @spec build_fallback_endpoints() :: list(endpoint())
  defp build_fallback_endpoints do
    [
      %{
        path: "/health",
        method: "GET",
        description: "Health check endpoint",
        parameters: [],
        responses: %{"200" => %{"description" => "API is healthy"}},
        tags: ["health"]
      },
      %{
        path: "/endpoints",
        method: "GET",
        description: "List all available endpoints",
        parameters: [],
        responses: %{"200" => %{"description" => "List of endpoints"}},
        tags: ["meta"]
      },
      %{
        path: "/perimeter/discover",
        method: "POST",
        description: "Discover external attack surface for a domain",
        parameters: [
          %{
            name: "domain",
            type: "string",
            required: true,
            description: "Target domain to analyze"
          }
        ],
        responses: %{"200" => %{"description" => "Discovery results"}},
        tags: ["perimeter", "osint"]
      },
      %{
        path: "/intelligence/search",
        method: "POST",
        description: "Search intelligence data across all sources",
        parameters: [
          %{
            name: "query",
            type: "string",
            required: true,
            description: "Search query string"
          },
          %{
            name: "sources",
            type: "array",
            required: false,
            description: "List of intelligence sources"
          },
          %{
            name: "limit",
            type: "integer",
            required: false,
            description: "Maximum number of results"
          }
        ],
        responses: %{"200" => %{"description" => "Search results"}},
        tags: ["intelligence", "osint"]
      },
      %{
        path: "/storage/ets/keys",
        method: "GET",
        description: "List all keys in ETS storage adapter",
        parameters: [
          %{
            name: "limit",
            type: "integer",
            required: false,
            description: "Maximum number of keys to return"
          }
        ],
        responses: %{"200" => %{"description" => "List of keys"}},
        tags: ["storage"]
      }
    ]
  end
end
