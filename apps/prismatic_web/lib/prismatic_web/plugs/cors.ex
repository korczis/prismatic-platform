defmodule PrismaticWeb.Plugs.CORS do
  @moduledoc """
  Cross-Origin Resource Sharing (CORS) middleware for secure API access.

  Handles preflight OPTIONS requests and sets appropriate CORS headers
  for cross-domain requests while maintaining security.

  Features:
  - Configurable allowed origins
  - Support for preflight requests
  - Credential handling
  - Method and header validation
  - Environment-based configuration
  """

  @behaviour Plug

  import Plug.Conn

  require Logger

  # Default configuration
  # 24 hours in seconds
  @default_max_age 86_400
  @default_methods ["GET", "POST", "PUT", "DELETE", "OPTIONS", "HEAD", "PATCH"]
  @default_headers [
    "accept",
    "accept-language",
    "content-language",
    "content-type",
    "authorization",
    "x-csrf-token",
    "x-requested-with",
    "x-api-key",
    "cache-control"
  ]

  @impl true
  def init(opts) do
    %{
      origins: get_allowed_origins(opts),
      max_age: Keyword.get(opts, :max_age, @default_max_age),
      methods: Keyword.get(opts, :methods, @default_methods),
      headers: Keyword.get(opts, :headers, @default_headers),
      credentials: Keyword.get(opts, :credentials, true),
      expose_headers: Keyword.get(opts, :expose_headers, [])
    }
  end

  @spec call(term(), term()) :: term()
  @impl true
  def call(conn, opts) do
    origin = conn |> get_req_header("origin") |> List.first()

    conn
    |> handle_cors_request(origin, opts)
    |> maybe_handle_preflight(opts)
  end

  defp handle_cors_request(conn, origin, opts) do
    cond do
      is_nil(origin) ->
        # No origin header - likely same-origin request
        conn

      origin_allowed?(origin, opts.origins) ->
        conn
        |> put_cors_headers(origin, opts)
        |> log_cors_request(origin, :allowed)

      true ->
        log_cors_request(conn, origin, :blocked)
    end
  end

  defp maybe_handle_preflight(%{method: "OPTIONS"} = conn, opts) do
    requested_method = conn |> get_req_header("access-control-request-method") |> List.first()
    requested_headers = conn |> get_req_header("access-control-request-headers") |> List.first()

    if preflight_valid?(requested_method, requested_headers, opts) do
      conn
      |> put_preflight_headers(opts)
      |> send_resp(200, "")
      |> halt()
    else
      conn
      |> put_status(:forbidden)
      |> send_resp(403, "CORS preflight failed")
      |> halt()
    end
  end

  defp maybe_handle_preflight(conn, _opts), do: conn

  defp put_cors_headers(conn, origin, opts) do
    conn
    |> put_resp_header("access-control-allow-origin", origin)
    |> put_resp_header("access-control-allow-credentials", to_string(opts.credentials))
    |> put_resp_header("vary", "Origin")
    |> maybe_put_expose_headers(opts.expose_headers)
  end

  defp put_preflight_headers(conn, opts) do
    conn
    |> put_resp_header("access-control-allow-methods", Enum.join(opts.methods, ", "))
    |> put_resp_header("access-control-allow-headers", Enum.join(opts.headers, ", "))
    |> put_resp_header("access-control-max-age", to_string(opts.max_age))
  end

  defp maybe_put_expose_headers(conn, []), do: conn

  defp maybe_put_expose_headers(conn, headers) do
    put_resp_header(conn, "access-control-expose-headers", Enum.join(headers, ", "))
  end

  defp origin_allowed?(_origin, :all), do: true

  defp origin_allowed?(origin, origins) when is_list(origins) do
    origin in origins or wildcard_match?(origin, origins)
  end

  defp wildcard_match?(origin, origins) do
    Enum.any?(origins, fn pattern ->
      case String.split(pattern, "*") do
        [prefix, suffix] ->
          String.starts_with?(origin, prefix) and String.ends_with?(origin, suffix)

        _ ->
          false
      end
    end)
  end

  defp preflight_valid?(requested_method, requested_headers, opts) do
    method_valid = is_nil(requested_method) or requested_method in opts.methods
    headers_valid = headers_allowed?(requested_headers, opts.headers)

    method_valid and headers_valid
  end

  defp headers_allowed?(nil, _allowed_headers), do: true

  defp headers_allowed?(requested_headers, allowed_headers) do
    requested_list =
      requested_headers
      |> String.split(",")
      |> Enum.map(&String.trim/1)
      |> Enum.map(&String.downcase/1)

    allowed_set = MapSet.new(Enum.map(allowed_headers, &String.downcase/1))

    Enum.all?(requested_list, &MapSet.member?(allowed_set, &1))
  end

  defp get_allowed_origins(opts) do
    case Keyword.get(opts, :origins) do
      nil -> get_env_origins()
      origins -> origins
    end
  end

  defp get_env_origins do
    case Application.get_env(:prismatic_web, :cors_origins) do
      nil -> get_default_origins()
      :all -> :all
      origins when is_list(origins) -> origins
      origins when is_binary(origins) -> String.split(origins, ",", trim: true)
    end
  end

  defp get_default_origins do
    env = System.get_env("MIX_ENV") || "dev"

    case env do
      "prod" ->
        # Production: derive origins from environment variables
        fly_app = System.get_env("FLY_APP_NAME", "prismatic-prod")
        phx_host = System.get_env("PHX_HOST")
        cors_origins = System.get_env("CORS_ALLOWED_ORIGINS")

        base_domains =
          case cors_origins do
            nil ->
              [
                "#{fly_app}.fly.dev",
                System.get_env("PRISMATIC_DOMAIN", "prismatic-reality.com"),
                "www.#{System.get_env("PRISMATIC_DOMAIN", "prismatic-reality.com")}"
              ]

            origins ->
              String.split(origins, ",", trim: true)
          end

        # Generate both https:// and protocol-relative origins
        prod_origins =
          Enum.flat_map(base_domains, fn domain ->
            ["https://#{domain}", "//#{domain}"]
          end)

        case phx_host do
          nil -> prod_origins
          host -> ["https://#{host}", "//#{host}" | prod_origins]
        end

      "test" ->
        ["http://localhost:4002", "http://127.0.0.1:4002"]

      _ ->
        # Development defaults
        [
          "http://localhost:4000",
          "http://localhost:4001",
          "http://localhost:4002",
          "http://127.0.0.1:4000",
          "http://127.0.0.1:4001",
          "http://127.0.0.1:4002",
          "http://localhost:3000",
          "http://localhost:8000",
          "http://localhost:8080"
        ]
    end
  end

  defp log_cors_request(conn, origin, status) do
    level = if status == :allowed, do: :debug, else: :warning

    Logger.log(level, "CORS request #{status}",
      origin: origin,
      method: conn.method,
      path: conn.request_path,
      status: status
    )

    conn
  end
end
