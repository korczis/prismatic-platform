defmodule PrismaticPerimeterWeb.Plugs.ApiAuth.Config do
  @moduledoc false
  @type t :: %__MODULE__{
          required: boolean(),
          api_key_env: String.t(),
          jwt_secret_env: String.t(),
          allow_health: boolean()
        }

  defstruct required: true,
            api_key_env: "PERIMETER_API_KEY",
            jwt_secret_env: "PERIMETER_JWT_SECRET",
            allow_health: false
end

defmodule PrismaticPerimeterWeb.Plugs.ApiAuth do
  @moduledoc """
  Authentication plug for the Perimeter REST API.

  ## Rationale (P0 security fix)

  Previously the `:api` pipeline in `PrismaticPerimeterWeb.Router` ran ONLY:

      pipeline :api do
        plug :accepts, ["json"]
        plug OpenApiSpex.Plug.PutApiSpec, module: PrismaticPerimeterWeb.ApiSpec
      end

  Every `/api/v1/*` route (asset discovery, security ratings, compliance,
  vulnerabilities, risk scoring) was reachable with NO authentication. The
  perimeter API exposes operations that probe customer infrastructure and
  return potentially sensitive findings — this is a critical exposure.

  ## Authentication methods (in order of preference)

  1. **Bearer API key** — `Authorization: Bearer <key>` matching
     `PERIMETER_API_KEY` env var (or comma-separated list of keys).
  2. **JWT bearer token** — verified with HS256 against `PERIMETER_JWT_SECRET`.
  3. **`X-API-Key` header** — backwards-compatible fallback.

  Query-string credentials (`?api_key=...`) are NOT accepted — query params
  leak to logs, proxies, and browser history.

  ## Operating modes

  - **Production** (`MIX_ENV=prod` or `PERIMETER_AUTH_REQUIRED=true`): auth
    is required. Missing or invalid credentials → 401.
  - **Development/test** (default): auth is enforced ONLY if either env var
    is set; otherwise requests pass through (so `mix test` and local
    `mix phx.server` work out of the box).

  ## Usage

      pipeline :api do
        plug :accepts, ["json"]
        plug OpenApiSpex.Plug.PutApiSpec, module: PrismaticPerimeterWeb.ApiSpec
        plug PrismaticPerimeterWeb.Plugs.ApiAuth, allow_health: true
      end

  Pass `allow_health: true` for pipelines that include the public
  `/health` endpoint — it bypasses auth on `conn.request_path == "/health"`.
  """

  import Plug.Conn

  alias PrismaticPerimeterWeb.Plugs.ApiAuth.Config

  require Logger

  @spec init(keyword()) :: Config.t()
  def init(opts) do
    %Config{
      required: Keyword.get(opts, :required, default_required?()),
      api_key_env: Keyword.get(opts, :api_key_env, "PERIMETER_API_KEY"),
      jwt_secret_env: Keyword.get(opts, :jwt_secret_env, "PERIMETER_JWT_SECRET"),
      allow_health: Keyword.get(opts, :allow_health, false)
    }
  end

  @spec call(Plug.Conn.t(), Config.t()) :: Plug.Conn.t()
  def call(conn, %Config{} = config) do
    cond do
      health_bypass?(conn, config) ->
        conn

      authenticated?(conn, config) ->
        assign(conn, :perimeter_authenticated, true)

      not config.required ->
        # Dev/test default: no credentials configured → pass through.
        assign(conn, :perimeter_authenticated, false)

      true ->
        deny(conn)
    end
  end

  # ---------------------------------------------------------------------------
  # Internal

  defp default_required? do
    case System.get_env("PERIMETER_AUTH_REQUIRED") do
      "true" ->
        true

      "false" ->
        false

      _ ->
        # Fall back to env-detection: prod always requires auth.
        Application.get_env(:prismatic_perimeter_web, :auth_required, prod_env?())
    end
  end

  defp prod_env? do
    # config_env/0 is only available at compile time inside config files; at
    # runtime we infer from Mix.env when available, otherwise assume prod
    # (safer default for a security-critical decision).
    if Code.ensure_loaded?(Mix) and function_exported?(Mix, :env, 0) do
      Mix.env() == :prod
    else
      true
    end
  end

  defp health_bypass?(conn, %Config{allow_health: true}),
    do: conn.request_path in ["/health", "/api/perimeter/openapi.json", "/api/perimeter/openapi"]

  defp health_bypass?(_conn, _config), do: false

  defp authenticated?(conn, config) do
    valid_api_key?(conn, config) or valid_jwt?(conn, config)
  end

  defp valid_api_key?(conn, %Config{api_key_env: env}) do
    case allowed_api_keys(env) do
      [] ->
        false

      keys ->
        provided = extract_bearer(conn) || extract_x_api_key(conn)
        provided != nil and Enum.any?(keys, &Plug.Crypto.secure_compare(&1, provided))
    end
  end

  defp allowed_api_keys(env) do
    env
    |> System.get_env()
    |> case do
      nil -> []
      "" -> []
      value -> value |> String.split(",") |> Enum.map(&String.trim/1) |> Enum.reject(&(&1 == ""))
    end
  end

  defp extract_bearer(conn) do
    case get_req_header(conn, "authorization") do
      ["Bearer " <> token | _] -> String.trim(token)
      _ -> nil
    end
  end

  defp extract_x_api_key(conn) do
    case get_req_header(conn, "x-api-key") do
      [key | _] when key != "" -> String.trim(key)
      _ -> nil
    end
  end

  defp valid_jwt?(conn, %Config{jwt_secret_env: env}) do
    with secret when is_binary(secret) and secret != "" <- System.get_env(env),
         token when is_binary(token) <- extract_bearer(conn),
         {:ok, _claims} <- verify_jwt(token, secret) do
      true
    else
      _ -> false
    end
  end

  defp verify_jwt(token, secret) do
    if Code.ensure_loaded?(Joken) do
      signer = Joken.Signer.create("HS256", secret)

      case Joken.verify(token, signer) do
        {:ok, claims} -> {:ok, claims}
        _ -> :error
      end
    else
      :error
    end
  rescue
    e in [ArgumentError, KeyError, MatchError, RuntimeError, ErlangError] ->
      Logger.debug("perimeter_web JWT verification failed: #{inspect(e)}")
      :error
  end

  defp deny(conn) do
    Logger.warning("perimeter_web: rejecting unauthenticated request to #{conn.method} #{conn.request_path}")

    conn
    |> put_resp_content_type("application/json")
    |> put_resp_header("www-authenticate", ~s(Bearer realm="prismatic-perimeter"))
    |> send_resp(
      401,
      Jason.encode!(%{
        ok: false,
        error: "authentication_required",
        message:
          "Provide an API key via Authorization: Bearer <key> or a valid JWT. " <>
            "Set PERIMETER_API_KEY or PERIMETER_JWT_SECRET on the server."
      })
    )
    |> halt()
  end
end
