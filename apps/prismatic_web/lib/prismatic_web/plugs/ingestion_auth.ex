defmodule PrismaticWeb.Plugs.IngestionAuth do
  @moduledoc """
  Authentication plug for Visitor Intelligence Ingestion API (Issue #137)

  Supports dual authentication modes:
  1. HMAC-SHA256 signature verification (server-to-server)
  2. Bearer token authentication (SDK/client integration)

  ## HMAC-SHA256 Authentication

  Required headers:
  - `X-Signature-256`: HMAC-SHA256 signature with "sha256=" prefix
  - `X-Timestamp`: Unix timestamp in milliseconds

  Signature is computed as:
  ```
  HMAC-SHA256(secret, timestamp + "." + JSON(body))
  ```

  ## Bearer Token Authentication

  Required header:
  - `Authorization`: Bearer <api_key>

  ## Configuration

  Site secrets for HMAC authentication:
  ```elixir
  config :prismatic_visitor_intelligence, :site_secrets, %{
    "site_abc123" => "secret_key_here"
  }
  ```

  ## Usage in Router

  ```elixir
  pipeline :ingestion_api do
    plug :accepts, ["json"]
    plug PrismaticWeb.Plugs.IngestionAuth
  end

  scope "/api/v1/ingestion" do
    pipe_through :ingestion_api
    post "/events", IngestionController, :ingest
  end
  ```

  ## Telemetry

  Emits authentication telemetry:
  - `[:prismatic, :ingestion, :auth, :start]`
  - `[:prismatic, :ingestion, :auth, :success]`
  - `[:prismatic, :ingestion, :auth, :failure]`
  """

  import Phoenix.Controller, only: [json: 2]
  import Plug.Conn

  require Logger

  alias Prismatic.Auth.ApiKey

  @behaviour Plug

  # Timestamp tolerance: 5 minutes
  @timestamp_tolerance_ms 300_000

  @impl true
  def init(opts), do: opts

  @impl true
  def call(conn, opts) do
    start_time = System.monotonic_time(:millisecond)
    emit_telemetry(:start, 0, %{})

    # Check if authentication should be optional (for health endpoints)
    optional? = Keyword.get(opts, :optional, false)

    result =
      cond do
        has_hmac_signature?(conn) ->
          validate_hmac_auth(conn)

        has_bearer_token?(conn) ->
          validate_bearer_auth(conn)

        optional? ->
          {:ok, :anonymous}

        true ->
          {:error, :missing_auth}
      end

    case result do
      {:ok, auth_info} ->
        emit_telemetry(:success, start_time, %{method: auth_method(auth_info)})

        conn
        |> assign(:ingestion_auth, auth_info)
        |> assign_auth_details(auth_info)

      {:error, reason} ->
        emit_telemetry(:failure, start_time, %{reason: reason})

        conn
        |> put_status(:unauthorized)
        |> put_resp_header("www-authenticate", "HMAC-SHA256, Bearer")
        |> json(error_response(reason))
        |> halt()
    end
  end

  # ============================================================================
  # Authentication Detection
  # ============================================================================

  defp has_hmac_signature?(conn) do
    get_req_header(conn, "x-signature-256") != []
  end

  defp has_bearer_token?(conn) do
    case get_req_header(conn, "authorization") do
      ["Bearer " <> _] -> true
      _ -> false
    end
  end

  # ============================================================================
  # HMAC-SHA256 Authentication
  # ============================================================================

  defp validate_hmac_auth(conn) do
    signature = get_req_header(conn, "x-signature-256") |> List.first()
    timestamp = get_req_header(conn, "x-timestamp") |> List.first()

    # Get site_id from body params (requires body to be parsed)
    site_id = get_site_id(conn)

    with {:ok, secret} <- get_site_secret(site_id),
         :ok <- validate_timestamp(timestamp),
         :ok <- validate_signature(conn, timestamp, signature, secret) do
      {:ok, {:hmac, site_id}}
    else
      {:error, reason} ->
        Logger.debug("[IngestionAuth] HMAC auth failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp get_site_id(conn) do
    # Try body params first, then query params
    conn.body_params["site_id"] || conn.params["site_id"]
  end

  defp get_site_secret(nil) do
    Logger.debug("[IngestionAuth] Missing site_id")
    {:error, :missing_site_id}
  end

  defp get_site_secret(site_id) do
    secrets = Application.get_env(:prismatic_visitor_intelligence, :site_secrets, %{})

    case Map.get(secrets, site_id) do
      nil ->
        Logger.debug("[IngestionAuth] Unknown site: #{site_id}")
        {:error, :unknown_site}

      secret ->
        {:ok, secret}
    end
  end

  defp validate_timestamp(nil) do
    Logger.debug("[IngestionAuth] Missing timestamp header")
    {:error, :missing_timestamp}
  end

  defp validate_timestamp(timestamp_str) do
    case Integer.parse(timestamp_str) do
      {timestamp_ms, _} ->
        now_ms = System.system_time(:millisecond)

        if abs(now_ms - timestamp_ms) <= @timestamp_tolerance_ms do
          :ok
        else
          Logger.debug(
            "[IngestionAuth] Expired timestamp: #{timestamp_ms}, now: #{now_ms}, diff: #{abs(now_ms - timestamp_ms)}"
          )

          {:error, :expired_timestamp}
        end

      :error ->
        Logger.debug("[IngestionAuth] Invalid timestamp format: #{timestamp_str}")
        {:error, :invalid_timestamp}
    end
  end

  defp validate_signature(conn, timestamp, signature, secret) do
    # Compute expected signature
    body_json = Jason.encode!(conn.body_params)
    payload = "#{timestamp}.#{body_json}"
    expected = :crypto.mac(:hmac, :sha256, secret, payload) |> Base.encode16(case: :lower)
    expected_with_prefix = "sha256=#{expected}"

    if Plug.Crypto.secure_compare(expected_with_prefix, signature || "") do
      :ok
    else
      Logger.debug(
        "[IngestionAuth] Signature mismatch - expected: #{expected_with_prefix}, got: #{signature}"
      )

      {:error, :invalid_signature}
    end
  end

  # ============================================================================
  # Bearer Token Authentication
  # ============================================================================

  defp validate_bearer_auth(conn) do
    case get_req_header(conn, "authorization") do
      ["Bearer " <> api_key] ->
        case ApiKey.validate_key(api_key) do
          {:ok, api_key_record} ->
            {:ok, {:bearer, api_key_record}}

          {:error, _reason} ->
            Logger.debug("[IngestionAuth] Invalid API key")
            {:error, :invalid_api_key}
        end

      _ ->
        {:error, :missing_auth}
    end
  rescue
    error ->
      Logger.error("[IngestionAuth] API key validation error: #{inspect(error)}")
      {:error, :api_key_validation_failed}
  end

  # ============================================================================
  # Helpers
  # ============================================================================

  defp assign_auth_details(conn, :anonymous) do
    conn
    |> assign(:auth_method, :anonymous)
    |> assign(:site_id, nil)
    |> assign(:customer_id, nil)
  end

  defp assign_auth_details(conn, {:hmac, site_id}) do
    conn
    |> assign(:auth_method, :hmac)
    |> assign(:site_id, site_id)
    |> assign(:customer_id, site_id_to_customer_id(site_id))
  end

  defp assign_auth_details(conn, {:bearer, api_key_record}) do
    conn
    |> assign(:auth_method, :bearer)
    |> assign(:api_key, api_key_record)
    |> assign(:customer_id, api_key_record.customer_id)
    |> assign(:site_id, nil)
  end

  defp site_id_to_customer_id(site_id) do
    # Map site_id to customer_id (in production, this would be a DB lookup)
    site_mappings =
      Application.get_env(:prismatic_visitor_intelligence, :site_customer_mappings, %{})

    Map.get(site_mappings, site_id, site_id)
  end

  defp auth_method(:anonymous), do: :anonymous
  defp auth_method({:hmac, _}), do: :hmac
  defp auth_method({:bearer, _}), do: :bearer

  defp error_response(:missing_auth) do
    %{
      error: "Authentication required",
      code: "AUTH_REQUIRED",
      supported_methods: ["HMAC-SHA256", "Bearer token"],
      documentation: "/api/docs/authentication"
    }
  end

  defp error_response(:missing_site_id) do
    %{
      error: "Missing site_id in request body",
      code: "AUTH_MISSING_SITE_ID"
    }
  end

  defp error_response(:unknown_site) do
    %{
      error: "Unknown site_id",
      code: "AUTH_UNKNOWN_SITE"
    }
  end

  defp error_response(:missing_timestamp) do
    %{
      error: "Missing X-Timestamp header",
      code: "AUTH_MISSING_TIMESTAMP"
    }
  end

  defp error_response(:expired_timestamp) do
    %{
      error: "Request timestamp expired (must be within 5 minutes)",
      code: "AUTH_EXPIRED_TIMESTAMP"
    }
  end

  defp error_response(:invalid_timestamp) do
    %{
      error: "Invalid timestamp format (must be Unix milliseconds)",
      code: "AUTH_INVALID_TIMESTAMP"
    }
  end

  defp error_response(:invalid_signature) do
    %{
      error: "Invalid signature",
      code: "AUTH_INVALID_SIGNATURE"
    }
  end

  defp error_response(:invalid_api_key) do
    %{
      error: "Invalid API key",
      code: "AUTH_INVALID_API_KEY"
    }
  end

  defp error_response(:api_key_validation_failed) do
    %{
      error: "API key validation failed",
      code: "AUTH_VALIDATION_ERROR"
    }
  end

  defp error_response(reason) do
    %{
      error: "Authentication failed",
      code: "AUTH_FAILED",
      reason: inspect(reason)
    }
  end

  # ============================================================================
  # Telemetry
  # ============================================================================

  defp emit_telemetry(event_type, start_time, metadata) do
    duration_ms =
      if start_time > 0 do
        System.monotonic_time(:millisecond) - start_time
      else
        0
      end

    :telemetry.execute(
      [:prismatic, :ingestion, :auth, event_type],
      %{duration_ms: duration_ms},
      metadata
    )
  rescue
    _ -> :ok
  end
end
