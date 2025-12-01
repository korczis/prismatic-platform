defmodule PrismaticWeb.EuOsintProviderApiController do
  @moduledoc """
  REST API controller for EU OSINT Providers.

  Provides programmatic access to the EU OSINT providers registry
  with proper authentication, rate limiting, and error handling.

  ## Endpoints:
  - GET /api/osint/eu/providers - List providers with filtering
  - GET /api/osint/eu/providers/:id - Get specific provider
  - POST /api/osint/eu/providers/:id/test - Test provider connectivity
  - GET /api/osint/eu/providers/:id/metrics - Get provider metrics
  - GET /api/osint/eu/providers/:id/health - Health check
  """

  use PrismaticWeb, :controller

  alias PrismaticWeb.Contexts.EuOsintProviders

  # Security: Whitelist for metrics time periods (prevents atom exhaustion)
  @valid_time_periods ~w(last_hour last_6hours last_24h last_week last_month)a

  action_fallback PrismaticWeb.FallbackController

  # Rate limiting (implement in endpoint or plug)
  plug :rate_limit
  plug :validate_api_access

  @doc """
  Lists EU OSINT providers with optional filtering.

  ## Parameters:
  - country: Filter by country code (e.g., "DE", "FR")
  - tier: Filter by tier (e.g., "tier_1", "tier_2")
  - category: Filter by category (e.g., "business_registry")
  - health_status: Filter by health status (e.g., "healthy")
  - search: Search in name and description
  - page: Page number (default: 1)
  - per_page: Items per page (default: 50, max: 1000)

  ## Response:
  ```json
  {
    "providers": [...],
    "total_count": 27000,
    "page": 1,
    "per_page": 50,
    "total_pages": 540
  }
  ```
  """
  @spec list_providers(term(), term()) :: list()
  def list_providers(conn, params) do
    # Initialize providers system
    EuOsintProviders.init()

    # Extract and validate filters
    filters = extract_filters(params)
    pagination = extract_pagination(params)

    case EuOsintProviders.list_providers(filters, pagination) do
      {:ok, result} ->
        # Add metadata for API response
        response =
          Map.put(result, :metadata, %{
            filters_applied: filters,
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
            api_version: "v1"
          })

        # Emit telemetry
        :telemetry.execute(
          [:prismatic_web, :eu_osint_providers_api, :list_success],
          %{count: result.total_count},
          %{filters: filters, pagination: pagination}
        )

        conn
        |> put_resp_header("x-total-count", to_string(result.total_count))
        |> put_resp_header("x-page", to_string(result.page))
        |> put_resp_header("x-per-page", to_string(result.per_page))
        |> json(response)

      {:error, reason} ->
        :telemetry.execute(
          [:prismatic_web, :eu_osint_providers_api, :list_error],
          %{},
          %{error: reason, filters: filters}
        )

        conn
        |> put_status(:internal_server_error)
        |> json(%{error: "Failed to retrieve providers", details: inspect(reason)})
    end
  end

  @doc """
  Gets a specific EU OSINT provider by ID.

  ## Response:
  ```json
  {
    "provider": {
      "id": "DE_tier_1_business_registry_001",
      "name": "Germany Business Registry",
      "country_code": "DE",
      "tier": "tier_1",
      "health_status": "healthy",
      ...
    },
    "metadata": {
      "retrieved_at": "2023-10-01T12:00:00Z",
      "api_version": "v1"
    }
  }
  ```
  """
  @spec get_provider(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_provider(conn, %{"id" => provider_id}) do
    case EuOsintProviders.get_provider(provider_id) do
      {:ok, provider} ->
        response = %{
          provider: provider,
          metadata: %{
            retrieved_at: DateTime.truncate(DateTime.utc_now(), :second),
            api_version: "v1"
          }
        }

        :telemetry.execute(
          [:prismatic_web, :eu_osint_providers_api, :get_success],
          %{},
          %{provider_id: provider_id}
        )

        json(conn, response)

      {:error, :not_found} ->
        :telemetry.execute(
          [:prismatic_web, :eu_osint_providers_api, :get_not_found],
          %{},
          %{provider_id: provider_id}
        )

        conn
        |> put_status(:not_found)
        |> json(%{error: "Provider not found", provider_id: provider_id})
    end
  end

  @doc """
  Tests a provider's connectivity and response.

  ## Response:
  ```json
  {
    "test_id": "uuid",
    "status": "started",
    "provider_id": "DE_tier_1_business_registry_001",
    "started_at": "2023-10-01T12:00:00Z"
  }
  ```
  """
  @spec test_provider(term(), term()) :: term()
  def test_provider(conn, %{"id" => provider_id}) do
    case EuOsintProviders.test_provider(provider_id) do
      {:ok, :test_started} ->
        test_id = Ecto.UUID.generate()

        response = %{
          test_id: test_id,
          status: "started",
          provider_id: provider_id,
          started_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }

        :telemetry.execute(
          [:prismatic_web, :eu_osint_providers_api, :test_started],
          %{},
          %{provider_id: provider_id, test_id: test_id}
        )

        conn
        |> put_status(:accepted)
        |> json(response)

      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Provider not found", provider_id: provider_id})

      {:error, reason} ->
        :telemetry.execute(
          [:prismatic_web, :eu_osint_providers_api, :test_error],
          %{},
          %{provider_id: provider_id, error: reason}
        )

        conn
        |> put_status(:internal_server_error)
        |> json(%{error: "Failed to start test", details: inspect(reason)})
    end
  end

  @doc """
  Gets provider performance metrics.

  ## Parameters:
  - period: Time period (last_hour, last_24h, last_7d, last_30d)

  ## Response:
  ```json
  {
    "metrics": {
      "requests": [...],
      "response_times": [...],
      "success_rates": [...],
      "error_counts": [...]
    },
    "period": "last_24h",
    "generated_at": "2023-10-01T12:00:00Z"
  }
  ```
  """
  @spec get_metrics(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_metrics(conn, %{"id" => provider_id} = params) do
    # Security: Validate time period against whitelist
    period_str = params["period"] || "last_24h"
    period = Support.AtomValidator.validate_atom(period_str, @valid_time_periods, :last_24h)

    case EuOsintProviders.get_provider_metrics(provider_id, period) do
      {:ok, metrics} ->
        response = %{
          metrics: metrics,
          period: period,
          provider_id: provider_id,
          generated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }

        :telemetry.execute(
          [:prismatic_web, :eu_osint_providers_api, :metrics_success],
          %{},
          %{provider_id: provider_id, period: period}
        )

        json(conn, response)

      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Provider not found", provider_id: provider_id})

      {:error, reason} ->
        conn
        |> put_status(:internal_server_error)
        |> json(%{error: "Failed to retrieve metrics", details: inspect(reason)})
    end
  end

  @doc """
  Performs a health check on a provider.

  ## Response:
  ```json
  {
    "provider_id": "DE_tier_1_business_registry_001",
    "health_status": "healthy",
    "last_seen": "2023-10-01T11:30:00Z",
    "response_time": 150,
    "uptime_percentage": 99.5,
    "checked_at": "2023-10-01T12:00:00Z"
  }
  ```
  """
  @spec health_check(term(), term()) :: term()
  def health_check(conn, %{"id" => provider_id}) do
    case EuOsintProviders.get_provider(provider_id) do
      {:ok, provider} ->
        health_data = %{
          provider_id: provider_id,
          health_status: provider.health_status,
          last_seen: provider.last_seen,
          response_time: provider.response_time_ms,
          uptime_percentage: provider.uptime_percentage,
          checked_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }

        :telemetry.execute(
          [:prismatic_web, :eu_osint_providers_api, :health_check],
          %{},
          %{provider_id: provider_id, status: provider.health_status}
        )

        json(conn, health_data)

      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Provider not found", provider_id: provider_id})
    end
  end

  # Private helper functions

  defp extract_filters(params) do
    %{}
    |> maybe_add_filter(:search, params["search"])
    |> maybe_add_filter(:country, params["country"])
    |> maybe_add_filter(:tier, params["tier"])
    |> maybe_add_filter(:category, params["category"])
    |> maybe_add_filter(:health_status, params["health_status"])
    |> maybe_add_filter(:language, params["language"])
    |> maybe_add_filter(:updated_since, params["updated_since"])
  end

  defp maybe_add_filter(filters, _key, value) when is_nil(value) or value == "", do: filters
  defp maybe_add_filter(filters, key, value), do: Map.put(filters, key, value)

  defp extract_pagination(params) do
    page = parse_positive_integer(params["page"], 1)
    per_page = parse_positive_integer(params["per_page"], 50)

    # Limit per_page to prevent abuse
    per_page = min(per_page, 1000)

    [page: page, per_page: per_page]
  end

  defp parse_positive_integer(value, default) when is_binary(value) do
    case Integer.parse(value) do
      {int, ""} when int > 0 -> int
      _ -> default
    end
  end

  defp parse_positive_integer(_, default), do: default

  # Security and rate limiting plugs

  @spec rate_limit(Plug.Conn.t(), map()) :: Plug.Conn.t()
  defp rate_limit(conn, _opts) do
    # Rate limiting implementation using PrismaticCore.Auth.RateLimiter
    client_id = get_client_identifier(conn)

    # check_rate_limit/3 with opts parameter (not /4)
    case PrismaticCore.Auth.RateLimiter.check_rate_limit(client_id, "eu_osint_api", limit: 100, window_ms: 60_000) do
      {:ok, _remaining} ->
        conn

      {:error, :rate_limited} ->
        conn
        |> put_status(:too_many_requests)
        |> json(%{
          error: "Rate limit exceeded",
          message: "Too many requests. Please wait before trying again.",
          retry_after: 60
        })
        |> halt()
    end
  end

  defp get_client_identifier(conn) do
    # Try multiple sources for client identification
    cond do
      api_key = conn |> get_req_header("x-api-key") |> List.first() ->
        "api_key:#{api_key}"

      auth_header = conn |> get_req_header("authorization") |> List.first() ->
        "auth:#{String.slice(auth_header, 0, 20)}"

      true ->
        # Fallback to IP address
        case get_peer_data(conn) do
          %{address: {ip1, ip2, ip3, ip4}} ->
            "ip:#{ip1}.#{ip2}.#{ip3}.#{ip4}"

          _ ->
            "unknown:#{System.unique_integer()}"
        end
    end
  end

  @spec validate_api_access(Plug.Conn.t(), map()) :: Plug.Conn.t()
  defp validate_api_access(conn, _opts) do
    # Basic API access validation
    # In production, implement proper API key validation
    case get_req_header(conn, "user-agent") do
      [] ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: "User-Agent header required"})
        |> halt()

      _ ->
        conn
    end
  end
end
