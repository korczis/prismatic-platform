defmodule PrismaticCore.Auth.RateLimiterHelpers do
  @moduledoc """
  Helper functions and macros for easy rate limiting integration.

  Provides convenience functions for common rate limiting patterns,
  Phoenix controller integration, and plug helpers for the PrismaticCore.Auth.RateLimiter.

  ## Common Usage Patterns

  ### Phoenix Controller Rate Limiting

      defmodule MyApp.ApiController do
        use Phoenix.Controller
        import PrismaticCore.Auth.RateLimiterHelpers

        @spec index(term(), term()) :: term()
        def index(conn, _params) do
          case rate_limit_user(conn, "api:general") do
            :ok ->
              # Process request
              json(conn, %{data: []})
            {:error, :rate_limited, retry_after_ms} ->
              # Return rate limit error
              conn
              |> put_status(:too_many_requests)
              |> put_resp_header("retry-after", to_string(div(retry_after_ms, 1000)))
              |> json(%{error: "Rate limit exceeded"})
          end
        end
      end

  ### Plug Integration

      defmodule MyApp.RateLimitPlug do
        import Plug.Conn
        import PrismaticCore.Auth.RateLimiterHelpers

        def init(opts), do: opts

        @spec call(term(), term()) :: term()
        def call(conn, opts) do
          category = Keyword.get(opts, :category, "api:general")
          max_requests = Keyword.get(opts, :max_requests, 60)
          window_ms = Keyword.get(opts, :window_ms, 60_000)

          case rate_limit_request(conn, category, max_requests: max_requests, window_ms: window_ms) do
            :ok ->
              conn
            {:error, :rate_limited, retry_after_ms} ->
              conn
              |> put_status(429)
              |> put_resp_header("retry-after", to_string(div(retry_after_ms, 1000)))
              |> Phoenix.Controller.json(%{error: "Too Many Requests"})
              |> halt()
          end
        end
      end

  ### Custom Rate Limiting

      # Rate limit by user ID
      rate_limit_user(user_id, "mcp:exec", max_requests: 100, window_ms: 300_000)

      # Rate limit by IP address
      rate_limit_ip(ip_address, "api:search")

      # Rate limit by custom identifier
      rate_limit_custom("device:\#{device_id}", "uploads", max_requests: 10, window_ms: 3600_000)

  ## Error Handling

  All rate limiting functions return:
  - `:ok` - Request is allowed
  - `{:error, :rate_limited, retry_after_ms}` - Request exceeds limits
  - `{:error, :disabled}` - Rate limiting is disabled

  ## Phoenix Integration

  For easy Phoenix integration, include this module in your controller:

      defmodule MyApp.BaseController do
        use Phoenix.Controller
        import PrismaticCore.Auth.RateLimiterHelpers

        # Common rate limiting for all actions
        defp rate_limit_api(conn, category \\\\ "api:general") do
          rate_limit_user(conn, category)
        end
      end
  """

  alias PrismaticCore.Auth.RateLimiter
  require Logger

  @doc """
  Rate limits based on user ID from Phoenix connection.

  Extracts user ID from the connection assigns and applies rate limiting.

  ## Parameters

  - `conn` - Phoenix connection (expects `assigns.current_user.id`)
  - `category` - Rate limiting category
  - `opts` - Optional overrides for window_ms and max_requests

  ## Examples

      # Basic user rate limiting
      rate_limit_user(conn, "api:general")
      #=> :ok

      # Custom limits
      rate_limit_user(conn, "mcp:exec", max_requests: 50, window_ms: 300_000)
      #=> {:error, :rate_limited, 45000}

      # When user not authenticated
      rate_limit_user(conn, "api:general")
      #=> {:error, :no_user}
  """
  @spec rate_limit_user(Plug.Conn.t(), String.t(), keyword()) ::
    :ok | {:error, :rate_limited, non_neg_integer()} | {:error, :no_user} | {:error, :disabled}
  @spec rate_limit_user(term(), term(), term()) :: term()
  @doc """
  Executes rate limit user.

    iex> PrismaticCore.Auth.RateLimiterHelpers.rate_limit_user(conn, arg_1, arg_1)
    result

    iex> PrismaticCore.Auth.RateLimiterHelpers.rate_limit_user(conn, arg_2, arg_2)
    result

    iex> PrismaticCore.Auth.RateLimiterHelpers.rate_limit_user(conn, arg_3, arg_3)
    result
  """
  def rate_limit_user(conn, category, opts \\ []) do
    case get_user_id(conn) do
      {:ok, user_id} ->
        identifier = "user:#{user_id}"
        RateLimiter.check_rate_limit(identifier, category, opts)
      {:error, :no_user} ->
        Logger.warning("Rate limiting failed: no user in connection")
        {:error, :no_user}
    end
  end

  @doc """
  Rate limits based on client IP address from Phoenix connection.

  Extracts client IP from the connection and applies rate limiting.

  ## Parameters

  - `conn` - Phoenix connection
  - `category` - Rate limiting category
  - `opts` - Optional overrides for window_ms and max_requests

  ## Examples

      # Basic IP rate limiting
      rate_limit_ip(conn, "api:general")
      #=> :ok

      # More restrictive for sensitive endpoints
      rate_limit_ip(conn, "auth:login", max_requests: 5, window_ms: 300_000)
      #=> {:error, :rate_limited, 180000}
  """
  @spec rate_limit_ip(Plug.Conn.t(), String.t(), keyword()) ::
    :ok | {:error, :rate_limited, non_neg_integer()} | {:error, :disabled}
  @spec rate_limit_ip(term(), term(), term()) :: term()
  @doc """
  Executes rate limit ip.

    iex> PrismaticCore.Auth.RateLimiterHelpers.rate_limit_ip(conn, arg_1, arg_1)
    result

    iex> PrismaticCore.Auth.RateLimiterHelpers.rate_limit_ip(conn, arg_2, arg_2)
    result

    iex> PrismaticCore.Auth.RateLimiterHelpers.rate_limit_ip(conn, arg_3, arg_3)
    result
  """
  def rate_limit_ip(conn, category, opts \\ []) do
    ip_address = get_client_ip(conn)
    identifier = "ip:#{ip_address}"
    RateLimiter.check_rate_limit(identifier, category, opts)
  end

  @doc """
  Rate limits based on a custom identifier.

  Useful for rate limiting by device ID, API key, or other custom identifiers.

  ## Parameters

  - `identifier` - Custom identifier string
  - `category` - Rate limiting category
  - `opts` - Optional overrides for window_ms and max_requests

  ## Examples

      # Device-based rate limiting
      rate_limit_custom("device:\#{device_id}", "uploads", max_requests: 10)
      #=> :ok

      # API key rate limiting
      rate_limit_custom("api_key:\#{api_key}", "api:premium", max_requests: 1000)
      #=> {:error, :rate_limited, 30000}
  """
  @spec rate_limit_custom(String.t(), String.t(), keyword()) ::
    :ok | {:error, :rate_limited, non_neg_integer()} | {:error, :disabled}
  @spec rate_limit_custom(term(), term(), term()) :: term()
  @doc """
  Executes rate limit custom.

    iex> PrismaticCore.Auth.RateLimiterHelpers.rate_limit_custom("id_1", arg_1, arg_1)
    result

    iex> PrismaticCore.Auth.RateLimiterHelpers.rate_limit_custom("id_2", arg_2, arg_2)
    result

    iex> PrismaticCore.Auth.RateLimiterHelpers.rate_limit_custom("id_3", arg_3, arg_3)
    result
  """
  def rate_limit_custom(identifier, category, opts \\ []) do
    RateLimiter.check_rate_limit(identifier, category, opts)
  end

  @doc """
  Comprehensive rate limiting for a request.

  Applies multiple rate limiting strategies and returns the most restrictive result.
  Checks both user-based and IP-based rate limiting.

  ## Parameters

  - `conn` - Phoenix connection
  - `category` - Rate limiting category
  - `opts` - Optional overrides and strategy configuration

  ## Options

  - `:max_requests` - Maximum requests per window
  - `:window_ms` - Window size in milliseconds
  - `:strategies` - List of strategies to apply (default: [:user, :ip])
  - `:user_multiplier` - Multiplier for user limits (default: 1.0)
  - `:ip_multiplier` - Multiplier for IP limits (default: 0.5)

  ## Examples

      # Default multi-strategy rate limiting
      rate_limit_request(conn, "api:general")
      #=> :ok

      # Custom strategy configuration
      rate_limit_request(conn, "mcp:exec",
        strategies: [:user, :ip],
        user_multiplier: 1.0,
        ip_multiplier: 0.3)
      #=> {:error, :rate_limited, 45000}

      # Only IP-based rate limiting
      rate_limit_request(conn, "public:search", strategies: [:ip])
      #=> :ok
  """
  @spec rate_limit_request(Plug.Conn.t(), String.t(), keyword()) ::
    :ok | {:error, :rate_limited, non_neg_integer()} | {:error, :disabled}
  @spec rate_limit_request(term(), term(), term()) :: term()
  @doc """
  Executes rate limit request.

    iex> PrismaticCore.Auth.RateLimiterHelpers.rate_limit_request(conn, arg_1, arg_1)
    result

    iex> PrismaticCore.Auth.RateLimiterHelpers.rate_limit_request(conn, arg_2, arg_2)
    result

    iex> PrismaticCore.Auth.RateLimiterHelpers.rate_limit_request(conn, arg_3, arg_3)
    result
  """
  def rate_limit_request(conn, category, opts \\ []) do
    strategies = Keyword.get(opts, :strategies, [:user, :ip])
    user_multiplier = Keyword.get(opts, :user_multiplier, 1.0)
    ip_multiplier = Keyword.get(opts, :ip_multiplier, 0.5)

    # Apply each strategy and return the most restrictive result
    strategies
    |> Enum.reduce_while(:ok, fn strategy, _acc ->
      result = case strategy do
        :user ->
          user_opts = apply_multiplier(opts, user_multiplier)
          rate_limit_user(conn, category, user_opts)
        :ip ->
          ip_opts = apply_multiplier(opts, ip_multiplier)
          rate_limit_ip(conn, category, ip_opts)
        custom_identifier when is_binary(custom_identifier) ->
          rate_limit_custom(custom_identifier, category, opts)
      end

      case result do
        :ok -> {:cont, :ok}
        {:error, :no_user} -> {:cont, :ok}  # Continue if user not available
        error -> {:halt, error}  # Stop on rate limit or other errors
      end
    end)
  end

  @doc """
  Gets the current rate limit status without incrementing counters.

  Useful for displaying rate limit information to users or in API responses.

  ## Parameters

  - `conn` - Phoenix connection
  - `category` - Rate limiting category
  - `strategy` - Strategy to check (`:user`, `:ip`, or custom identifier)

  ## Examples

      # Get user rate limit status
      get_rate_limit_status(conn, "api:general", :user)
      #=> {:ok, %{requests: 45, window_ms: 60000, max_requests: 60, reset_at: 1634567890000}}

      # Get IP rate limit status
      get_rate_limit_status(conn, "api:general", :ip)
      #=> {:ok, %{requests: 12, window_ms: 60000, max_requests: 30, reset_at: 1634567890000}}
  """
  @spec get_rate_limit_status(Plug.Conn.t(), String.t(), :user | :ip | String.t()) ::
    {:ok, map()} | {:error, :no_user} | {:error, :disabled}
  @spec get_rate_limit_status(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  @doc """
  Gets rate limit status given conn and given category and given strategy.

    iex> PrismaticCore.Auth.RateLimiterHelpers.get_rate_limit_status(conn, arg_1, arg_1)
    {:ok, result}

    iex> PrismaticCore.Auth.RateLimiterHelpers.get_rate_limit_status(conn, arg_2, arg_2)
    {:ok, result}

    iex> PrismaticCore.Auth.RateLimiterHelpers.get_rate_limit_status(conn, arg_3, arg_3)
    {:ok, result}
  """
  def get_rate_limit_status(conn, category, strategy) do
    identifier = case strategy do
      :user ->
        case get_user_id(conn) do
          {:ok, user_id} -> {:ok, "user:#{user_id}"}
          error -> error
        end
      :ip ->
        ip_address = get_client_ip(conn)
        {:ok, "ip:#{ip_address}"}
      custom when is_binary(custom) ->
        {:ok, custom}
    end

    case identifier do
      {:ok, id} -> RateLimiter.get_rate_limit_status(id, category)
      error -> error
    end
  end

  @doc """
  Creates rate limit headers for HTTP responses.

  Generates standard rate limiting headers that can be added to HTTP responses
  to inform clients about their current rate limit status.

  ## Parameters

  - `conn` - Phoenix connection
  - `category` - Rate limiting category
  - `strategy` - Strategy to check (default: `:user`)

  ## Returns

  Map of headers to add to the response, or empty map if unavailable.

  ## Examples

      headers = rate_limit_headers(conn, "api:general", :user)
      #=> %{
      #     "x-ratelimit-limit" => "60",
      #     "x-ratelimit-remaining" => "15",
      #     "x-ratelimit-reset" => "1634567890"
      #   }

      # Add headers to response
      conn
      |> merge_resp_headers(rate_limit_headers(conn, "api:general"))
      |> json(%{data: results})
  """
  @spec rate_limit_headers(Plug.Conn.t(), String.t(), :user | :ip | String.t()) :: map()
  @doc """
  Executes rate limit headers.

    iex> PrismaticCore.Auth.RateLimiterHelpers.rate_limit_headers(conn, arg_1, arg_1)
    result

    iex> PrismaticCore.Auth.RateLimiterHelpers.rate_limit_headers(conn, arg_2, arg_2)
    result

    iex> PrismaticCore.Auth.RateLimiterHelpers.rate_limit_headers(conn, arg_3, arg_3)
    result
  """
  def rate_limit_headers(conn, category, strategy \\ :user) do
    case get_rate_limit_status(conn, category, strategy) do
      {:ok, status} ->
        remaining = max(0, status.max_requests - status.requests)
        reset_timestamp = div(status.reset_at, 1000)

        %{
          "x-ratelimit-limit" => to_string(status.max_requests),
          "x-ratelimit-remaining" => to_string(remaining),
          "x-ratelimit-reset" => to_string(reset_timestamp),
          "x-ratelimit-window" => to_string(div(status.window_ms, 1000))
        }
      _ ->
        %{}
    end
  end

  @doc """
  Phoenix plug for automatic rate limiting.

  Can be used in Phoenix controllers or pipelines for automatic rate limiting.

  ## Options

  - `:category` - Rate limiting category (default: "api:general")
  - `:max_requests` - Maximum requests per window
  - `:window_ms` - Window size in milliseconds
  - `:strategies` - Rate limiting strategies (default: [:user, :ip])
  - `:on_rate_limit` - Custom function to call when rate limited

  ## Examples

      # In a controller
      defmodule MyApp.ApiController do
        use Phoenix.Controller
        import PrismaticCore.Auth.RateLimiterHelpers

        plug :rate_limit_plug, category: "api:general", max_requests: 100

        @spec index(term(), term()) :: term()
        def index(conn, _params) do
          # This action is automatically rate limited
          json(conn, %{data: []})
        end
      end

      # In a pipeline
      pipeline :api_rate_limited do
        plug PrismaticCore.Auth.RateLimiterHelpers, :rate_limit_plug,
          category: "api:premium",
          max_requests: 1000,
          window_ms: 3600_000
      end
  """
  @spec rate_limit_plug(Plug.Conn.t(), keyword()) :: Plug.Conn.t()
  @doc """
  Executes rate limit plug.

    iex> PrismaticCore.Auth.RateLimiterHelpers.rate_limit_plug(conn, [])
    result

    iex> PrismaticCore.Auth.RateLimiterHelpers.rate_limit_plug(conn, [])
    result

    iex> PrismaticCore.Auth.RateLimiterHelpers.rate_limit_plug(conn, [])
    result
  """
  def rate_limit_plug(conn, opts) do
    category = Keyword.get(opts, :category, "api:general")
    rate_limit_opts = Keyword.take(opts, [:max_requests, :window_ms, :strategies])
    on_rate_limit = Keyword.get(opts, :on_rate_limit, &default_rate_limit_response/3)

    case rate_limit_request(conn, category, rate_limit_opts) do
      :ok ->
        # Add rate limit headers to successful requests
        headers = rate_limit_headers(conn, category)
        merge_resp_headers(conn, headers)
      {:error, :rate_limited, retry_after_ms} ->
        on_rate_limit.(conn, category, retry_after_ms)
      {:error, :disabled} ->
        conn
    end
  end

  ## Private Helper Functions

  # Extracts user ID from Phoenix connection
  defp get_user_id(conn) do
    cond do
      Map.has_key?(conn.assigns, :current_user) and
      not is_nil(conn.assigns.current_user) and
      is_map(conn.assigns.current_user) and
      Map.has_key?(conn.assigns.current_user, :id) ->
        {:ok, conn.assigns.current_user.id}

      Map.has_key?(conn.assigns, :user_id) ->
        {:ok, conn.assigns.user_id}

      true ->
        {:error, :no_user}
    end
  end

  # Extracts client IP address from Phoenix connection
  defp get_client_ip(conn) do
    # Check for forwarded headers first (proxy/load balancer)
    forwarded_ip =
      get_req_header(conn, "x-forwarded-for") |> List.first() ||
      get_req_header(conn, "x-real-ip") |> List.first()

    if forwarded_ip do
      # Take first IP if multiple (comma-separated)
      forwarded_ip |> String.split(",") |> List.first() |> String.trim()
    else
      # Fall back to remote IP
      conn.remote_ip |> :inet.ntoa() |> to_string()
    end
  end

  # Applies multiplier to rate limit options
  defp apply_multiplier(opts, multiplier) when multiplier != 1.0 do
    opts
    |> Keyword.update(:max_requests, nil, fn
      nil -> nil
      requests -> round(requests * multiplier)
    end)
  end
  defp apply_multiplier(opts, _), do: opts

  # Default rate limit response
  defp default_rate_limit_response(conn, _category, retry_after_ms) do
    retry_after_seconds = div(retry_after_ms, 1000)

    response_body = %{
      error: "Rate limit exceeded",
      message: "Too many requests. Please try again later.",
      retry_after_seconds: retry_after_seconds
    }

    # Try Phoenix JSON response first, fall back to basic response
    try do
      # Use apply to avoid compile-time dependency on Phoenix
      conn_with_headers = conn
        |> Plug.Conn.put_status(:too_many_requests)
        |> Plug.Conn.put_resp_header("retry-after", to_string(retry_after_seconds))

      apply(Phoenix.Controller, :json, [conn_with_headers, response_body])
      |> Plug.Conn.halt()
    rescue
      UndefinedFunctionError ->
        # Fallback when Phoenix is not available
        conn
        |> Plug.Conn.put_status(:too_many_requests)
        |> Plug.Conn.put_resp_header("retry-after", to_string(retry_after_seconds))
        |> Plug.Conn.put_resp_header("content-type", "application/json")
        |> Plug.Conn.send_resp(:too_many_requests, Jason.encode!(response_body))
        |> Plug.Conn.halt()
    end
  end

  # Helper to get request headers
  defp get_req_header(conn, header) do
    Plug.Conn.get_req_header(conn, header)
  end

  # Helper to merge response headers
  defp merge_resp_headers(conn, headers) do
    Enum.reduce(headers, conn, fn {key, value}, acc ->
      Plug.Conn.put_resp_header(acc, key, value)
    end)
  end
end
