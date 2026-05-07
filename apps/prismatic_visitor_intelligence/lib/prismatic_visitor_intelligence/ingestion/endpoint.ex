defmodule PrismaticVisitorIntelligence.Ingestion.Endpoint do
  @moduledoc """
  Phoenix-compatible ingestion endpoint for visitor events.

  ## Authentication

  Uses HMAC-SHA256 for request authentication:
  - Signature header: `X-Signature-256`
  - Timestamp header: `X-Timestamp` (for replay protection)

  ## Rate Limiting

  - Per-tenant: 50,000 events/minute (aggregated across all sites)
  - Per-site: 10,000 events/minute
  - Per-IP: 100 events/minute
  - Burst: Up to 1,000 events in single batch

  ## Brute-Force Protection

  - Max failed signature attempts: 5 per IP/site combination
  - Block duration: 5 minutes (300 seconds)
  - Automatic unblock after duration expires
  - Successful validation clears failure count

  ## Event Format

  ```json
  {
    "site_id": "site_abc123",
    "events": [
      {
        "type": "pageview",
        "url": "https://example.com/pricing",
        "timestamp": "2024-01-15T10:30:00Z",
        "visitor_id": "visitor_xyz",
        "session_id": "session_123",
        "user_agent": "Mozilla/5.0...",
        "referrer": "https://google.com",
        "ip_address": "203.0.113.42"
      }
    ]
  }
  ```

  ## Usage in Phoenix Router

  ```elixir
  scope "/api/v1" do
    pipe_through :api

    post "/events", PrismaticVisitorIntelligence.Ingestion.Endpoint, :ingest
    post "/events/batch", PrismaticVisitorIntelligence.Ingestion.Endpoint, :ingest_batch
  end
  ```

  """

  require Logger

  alias PrismaticVisitorIntelligence.Pipeline.BroadwayPipeline
  alias PrismaticVisitorIntelligence.Cache
  alias PrismaticVisitorIntelligence.Compliance.{ConsentManager, DecisionEngine}
  alias PrismaticVisitorIntelligence.GDPR.SuppressionList

  @max_batch_size 1000
  @rate_limit_window_ms 60_000
  @rate_limit_per_site 10_000
  @rate_limit_per_ip 100
  @rate_limit_per_tenant 50_000
  # Brute-force protection: max failed signature attempts before temporary block
  @max_signature_failures 5
  @signature_block_duration_ms 300_000

  @doc """
  Ingest a single event.

  GDPR COMPLIANCE: Consent is checked BEFORE any data processing to ensure
  we never accept data from visitors who haven't provided valid consent.
  """
  @spec ingest(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def ingest(conn, params) do
    with :ok <- validate_hmac(conn, params),
         :ok <- check_rate_limit(conn, params),
         :ok <- check_pre_collection_consent(conn, params),
         {:ok, event} <- validate_event(params),
         {:ok, _} <- check_compliance(event) do
      # Push to Broadway pipeline
      BroadwayPipeline.push_event(event)

      conn
      |> put_status(202)
      |> json(%{status: "accepted", event_id: Map.get(event, :event_id)})
    else
      {:error, :invalid_signature} ->
        conn |> put_status(401) |> json(%{error: "Invalid signature"})

      {:error, :temporarily_blocked} ->
        conn
        |> put_status(403)
        |> json(%{
          error: "Temporarily blocked",
          code: "SECURITY_BLOCK",
          message: "Too many failed authentication attempts. Try again later.",
          retry_after: div(@signature_block_duration_ms, 1000)
        })

      {:error, :rate_limited} ->
        conn |> put_status(429) |> json(%{error: "Rate limit exceeded"})

      {:error, :consent_not_granted} ->
        conn
        |> put_status(451)
        |> json(%{
          error: "gdpr_compliance_required",
          code: "GDPR_NO_CONSENT",
          message: "Valid consent required before data collection",
          consent_endpoint: "/api/v1/gdpr/consent"
        })

      {:error, :consent_revoked} ->
        conn
        |> put_status(451)
        |> json(%{
          error: "gdpr_compliance_required",
          code: "GDPR_REVOKED",
          message: "Consent has been revoked for this visitor",
          consent_endpoint: "/api/v1/gdpr/consent"
        })

      {:error, :suppressed} ->
        conn
        |> put_status(451)
        |> json(%{
          error: "gdpr_compliance_required",
          code: "GDPR_SUPPRESSED",
          message: "Visitor is on suppression list",
          contact: "/api/v1/gdpr/support"
        })

      {:error, :invalid_event, reason} ->
        conn |> put_status(400) |> json(%{error: "Invalid event", details: reason})

      {:error, :consent_required} ->
        conn |> put_status(451) |> json(%{error: "Consent required for processing"})

      {:error, reason} ->
        Logger.warning("[Ingestion] Event rejected: #{inspect(reason)}")
        conn |> put_status(400) |> json(%{error: inspect(reason)})
    end
  end

  @doc """
  Ingest a batch of events.
  """
  @spec ingest_batch(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def ingest_batch(conn, params) do
    with :ok <- validate_hmac(conn, params),
         :ok <- check_rate_limit(conn, params),
         {:ok, events} <- validate_batch(params) do
      # Filter events by compliance
      {allowed, denied} = partition_by_compliance(events)

      if allowed != [] do
        BroadwayPipeline.push_events(allowed)
      end

      conn
      |> put_status(202)
      |> json(%{
        status: "accepted",
        accepted: length(allowed),
        denied: length(denied),
        total: length(events)
      })
    else
      {:error, :invalid_signature} ->
        conn |> put_status(401) |> json(%{error: "Invalid signature"})

      {:error, :temporarily_blocked} ->
        conn
        |> put_status(403)
        |> json(%{
          error: "Temporarily blocked",
          code: "SECURITY_BLOCK",
          message: "Too many failed authentication attempts. Try again later.",
          retry_after: div(@signature_block_duration_ms, 1000)
        })

      {:error, :rate_limited} ->
        conn |> put_status(429) |> json(%{error: "Rate limit exceeded"})

      {:error, :batch_too_large} ->
        conn |> put_status(413) |> json(%{error: "Batch too large", max_size: @max_batch_size})

      {:error, :invalid_batch, reason} ->
        conn |> put_status(400) |> json(%{error: "Invalid batch", details: reason})

      {:error, reason} ->
        Logger.warning("[Ingestion] Batch rejected: #{inspect(reason)}")
        conn |> put_status(400) |> json(%{error: inspect(reason)})
    end
  end

  @doc """
  Health check endpoint.
  """
  @spec health(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def health(conn, _params) do
    status = %{
      status: "healthy",
      pipeline: check_pipeline_health(),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }

    conn
    |> put_status(200)
    |> json(status)
  end

  # HMAC Validation

  defp validate_hmac(conn, params) do
    site_id = params["site_id"]
    ip_address = get_client_ip(conn)
    secret = get_site_secret(site_id)
    signature = get_req_header(conn, "x-signature-256") |> List.first()
    timestamp = get_req_header(conn, "x-timestamp") |> List.first()

    # Check brute-force protection first
    case check_signature_block(ip_address, site_id) do
      {:error, :blocked} ->
        Logger.warning("[Security] Blocked signature attempt from #{ip_address} for site #{site_id}")
        {:error, :temporarily_blocked}

      :ok ->
        cond do
          is_nil(secret) ->
            {:error, :unknown_site}

          is_nil(signature) ->
            {:error, :missing_signature}

          is_nil(timestamp) ->
            {:error, :missing_timestamp}

          timestamp_expired?(timestamp) ->
            {:error, :expired_timestamp}

          not valid_signature?(conn.body_params, timestamp, signature, secret) ->
            # Track failed attempt for brute-force protection
            track_signature_failure(ip_address, site_id)
            {:error, :invalid_signature}

          true ->
            # Clear failure count on successful validation
            clear_signature_failures(ip_address, site_id)
            :ok
        end
    end
  end

  defp get_site_secret(nil), do: nil
  defp get_site_secret(site_id) do
    # In production, look up from database or config
    Application.get_env(:prismatic_visitor_intelligence, :site_secrets, %{})
    |> Map.get(site_id)
  end

  defp timestamp_expired?(timestamp_str) do
    case Integer.parse(timestamp_str) do
      {timestamp_ms, _} ->
        now_ms = System.system_time(:millisecond)
        # Allow 5 minute window
        abs(now_ms - timestamp_ms) > 300_000

      :error ->
        true
    end
  end

  defp valid_signature?(body, timestamp, signature, secret) do
    payload = "#{timestamp}.#{Jason.encode!(body)}"
    expected = :crypto.mac(:hmac, :sha256, secret, payload) |> Base.encode16(case: :lower)
    Plug.Crypto.secure_compare("sha256=#{expected}", signature)
  end

  # Brute-force Protection

  @spec check_signature_block(String.t(), String.t() | nil) :: :ok | {:error, :blocked}
  defp check_signature_block(ip_address, site_id) do
    block_key = "sig_block:#{ip_address}:#{site_id || "unknown"}"

    case Cache.get(:visitor_rate_limits, block_key) do
      {:ok, :blocked} -> {:error, :blocked}
      _ -> :ok
    end
  end

  @spec track_signature_failure(String.t(), String.t() | nil) :: :ok
  defp track_signature_failure(ip_address, site_id) do
    failure_key = "sig_fail:#{ip_address}:#{site_id || "unknown"}"
    block_key = "sig_block:#{ip_address}:#{site_id || "unknown"}"

    count =
      case Cache.get(:visitor_rate_limits, failure_key) do
        {:ok, current} -> current + 1
        {:error, :not_found} -> 1
      end

    Cache.put(:visitor_rate_limits, failure_key, count, ttl: @signature_block_duration_ms)

    # Block if exceeded threshold
    if count >= @max_signature_failures do
      Cache.put(:visitor_rate_limits, block_key, :blocked, ttl: @signature_block_duration_ms)
      Logger.warning("[Security] IP #{ip_address} blocked for site #{site_id || "unknown"} after #{count} failed signature attempts")
    end

    :ok
  end

  @spec clear_signature_failures(String.t(), String.t() | nil) :: :ok
  defp clear_signature_failures(ip_address, site_id) do
    failure_key = "sig_fail:#{ip_address}:#{site_id || "unknown"}"
    Cache.delete(:visitor_rate_limits, failure_key)
    :ok
  end

  # Rate Limiting

  defp check_rate_limit(conn, params) do
    site_id = params["site_id"]
    tenant_id = params["tenant_id"] || get_tenant_from_site(site_id)
    ip_address = get_client_ip(conn)

    site_key = "rate:site:#{site_id}"
    ip_key = "rate:ip:#{ip_address}"
    tenant_key = "rate:tenant:#{tenant_id}"

    with :ok <- check_limit(tenant_key, @rate_limit_per_tenant),
         :ok <- check_limit(site_key, @rate_limit_per_site),
         :ok <- check_limit(ip_key, @rate_limit_per_ip) do
      increment_counters([site_key, ip_key, tenant_key])
      :ok
    end
  end

  # Get tenant_id from site configuration
  @spec get_tenant_from_site(String.t() | nil) :: String.t()
  defp get_tenant_from_site(nil), do: "unknown"
  defp get_tenant_from_site(site_id) do
    # In production, look up tenant from site configuration
    Application.get_env(:prismatic_visitor_intelligence, :site_tenants, %{})
    |> Map.get(site_id, "default_tenant")
  end

  defp check_limit(key, limit) do
    case Cache.get(:visitor_rate_limits, key) do
      {:ok, count} when count >= limit -> {:error, :rate_limited}
      _ -> :ok
    end
  end

  defp increment_counters(keys) do
    Enum.each(keys, fn key ->
      case Cache.get(:visitor_rate_limits, key) do
        {:ok, count} ->
          Cache.put(:visitor_rate_limits, key, count + 1, ttl: @rate_limit_window_ms)
        {:error, :not_found} ->
          Cache.put(:visitor_rate_limits, key, 1, ttl: @rate_limit_window_ms)
      end
    end)
  end

  defp get_client_ip(conn) do
    # Check X-Forwarded-For header first (for proxied requests)
    case get_req_header(conn, "x-forwarded-for") |> List.first() do
      nil ->
        conn.remote_ip |> :inet.ntoa() |> to_string()

      forwarded ->
        forwarded |> String.split(",") |> List.first() |> String.trim()
    end
  end

  # Event Validation

  defp validate_event(params) do
    required_fields = ["type", "url", "timestamp"]

    missing = Enum.filter(required_fields, &(not Map.has_key?(params, &1)))

    case missing do
      [_ | _] ->
        {:error, :invalid_event, "Missing fields: #{Enum.join(missing, ", ")}"}

      [] ->
        event = normalize_event(params)
        {:ok, event}
    end
  end

  defp validate_batch(%{"events" => events}) when is_list(events) do
    if length(events) > @max_batch_size do
      {:error, :batch_too_large}
    else
      validated = Enum.map(events, &validate_event/1)
      errors = Enum.filter(validated, &match?({:error, _, _}, &1))

      case errors do
        [_ | _] ->
          {:error, :invalid_batch, "#{length(errors)} invalid events in batch"}

        [] ->
          events = Enum.map(validated, fn {:ok, event} -> event end)
          {:ok, events}
      end
    end
  end

  defp validate_batch(%{"events" => _}), do: {:error, :invalid_batch, "events must be an array"}
  defp validate_batch(_), do: {:error, :invalid_batch, "missing events field"}

  defp normalize_event(params) do
    %{
      event_id: params["event_id"] || generate_event_id(),
      type: params["type"],
      page_url: params["url"] || params["page_url"],
      timestamp: parse_timestamp(params["timestamp"]),
      visitor_id: params["visitor_id"],
      session_id: params["session_id"],
      user_agent: params["user_agent"],
      referrer: params["referrer"],
      ip_address: params["ip_address"],
      site_id: params["site_id"],
      headers: params["headers"] || %{},
      utm_params: extract_utm_params(params),
      custom_data: params["custom_data"] || %{}
    }
  end

  defp generate_event_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end

  defp parse_timestamp(nil), do: DateTime.utc_now() |> DateTime.truncate(:second)
  defp parse_timestamp(ts) when is_binary(ts) do
    case DateTime.from_iso8601(ts) do
      {:ok, dt, _} -> DateTime.truncate(dt, :second)
      _ -> DateTime.utc_now() |> DateTime.truncate(:second)
    end
  end
  defp parse_timestamp(ts) when is_integer(ts) do
    DateTime.from_unix!(ts, :millisecond) |> DateTime.truncate(:second)
  end
  defp parse_timestamp(_), do: DateTime.utc_now() |> DateTime.truncate(:second)

  defp extract_utm_params(params) do
    %{
      utm_source: params["utm_source"],
      utm_medium: params["utm_medium"],
      utm_campaign: params["utm_campaign"],
      utm_term: params["utm_term"],
      utm_content: params["utm_content"]
    }
    |> Enum.filter(fn {_k, v} -> not is_nil(v) end)
    |> Map.new()
  end

  # GDPR Compliance

  @spec check_pre_collection_consent(Plug.Conn.t(), map()) :: :ok | {:error, atom()}
  defp check_pre_collection_consent(conn, params) do
    # Extract visitor identification without processing full event
    ip_address = get_client_ip(conn)
    user_agent = get_req_header(conn, "user-agent") |> List.first()

    # Generate fingerprint for consent lookup
    fingerprint = generate_visitor_fingerprint(ip_address, user_agent)

    # Check for tracking consent requirement
    action = Map.get(params, "action", "track")

    cond do
      # Non-tracking actions (like consent grant) are always allowed
      action not in ["track", "pageview", "event", "identify"] ->
        :ok

      # Check suppression list first (if visitor requested erasure)
      suppression_list_contains?(fingerprint) ->
        Logger.info("Blocked suppressed visitor: #{fingerprint}")
        {:error, :suppressed}

      # Check if consent was explicitly revoked
      consent_explicitly_revoked?(fingerprint) ->
        Logger.info("Blocked visitor with revoked consent: #{fingerprint}")
        {:error, :consent_revoked}

      # Check if valid consent exists
      not has_valid_consent?(fingerprint) ->
        Logger.info("Blocked visitor without consent: #{fingerprint}")
        {:error, :consent_not_granted}

      true ->
        :ok
    end
  end

  @spec generate_visitor_fingerprint(String.t() | nil, String.t() | nil) :: String.t()
  defp generate_visitor_fingerprint(ip, user_agent) do
    ip = ip || "unknown"
    ua = user_agent || ""

    :crypto.hash(:sha256, "#{ip}:#{ua}")
    |> Base.encode16(case: :lower)
    |> binary_part(0, 16)
  end

  # GDPR compliance helper functions
  @spec suppression_list_contains?(String.t()) :: boolean()
  defp suppression_list_contains?(fingerprint) do
    SuppressionList.suppressed?(fingerprint)
  end

  @spec consent_explicitly_revoked?(String.t()) :: boolean()
  defp consent_explicitly_revoked?(fingerprint) do
    # Check both suppression list (erasure requested) and explicit consent revocation.
    # Suppression list is the definitive indicator -- if a visitor requested data erasure,
    # they are always considered revoked regardless of any subsequent consent signals.
    SuppressionList.suppressed?(fingerprint) or
      ConsentManager.consent_revoked?(fingerprint)
  end

  @spec has_valid_consent?(String.t()) :: boolean()
  defp has_valid_consent?(fingerprint) do
    ConsentManager.has_consent?(fingerprint)
  end

  defp check_compliance(event) do
    case DecisionEngine.check_consent(event) do
      {:ok, :allowed} -> {:ok, :allowed}
      {:error, _} -> {:error, :consent_required}
    end
  end

  defp partition_by_compliance(events) do
    Enum.split_with(events, fn event ->
      case DecisionEngine.check_consent(event) do
        {:ok, :allowed} -> true
        _ -> false
      end
    end)
  end

  # Health Check

  defp check_pipeline_health do
    if Process.whereis(BroadwayPipeline) do
      "running"
    else
      "stopped"
    end
  end

  # Plug helpers

  defp get_req_header(conn, header) do
    Plug.Conn.get_req_header(conn, header)
  end

  defp put_status(conn, status) do
    Plug.Conn.put_status(conn, status)
  end

  defp json(conn, data) do
    conn
    |> Plug.Conn.put_resp_content_type("application/json")
    |> Plug.Conn.send_resp(conn.status || 200, Jason.encode!(data))
  end
end
