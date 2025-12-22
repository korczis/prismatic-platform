defmodule PrismaticWeb.API.BeaconController do
  @moduledoc """
  HAWKEYE-2 Beacon Ingestion Controller

  Handles visitor data collection from JavaScript beacon:
  - POST /api/v1/beacon - Ingests beacon data
  - GET /api/v1/beacon.js - Serves beacon JavaScript
  - GET /api/v1/beacon/pixel - 1x1 tracking pixel fallback

  All endpoints are public (no authentication) for cross-domain tracking.
  Data is validated and forwarded to Broadway pipeline for processing.
  """

  use PrismaticWeb, :controller

  alias Prismatic.VisitorIntelligence.Ingest

  require Logger

  # Action for POST /api/v1/beacon
  @doc """
  Ingests beacon data from JavaScript tracker.

  Expected payload:
  ```json
  {
    "session_id": "sess_abc123",
    "page_url": "https://example.com/page",
    "timestamp": "2025-12-16T10:00:00Z",
    "user_agent": "Mozilla/5.0...",
    "screen_width": 1920,
    "screen_height": 1080,
    "referrer": "https://google.com",
    ...
  }
  ```

  Returns 200 OK immediately (non-blocking).
  """
  def beacon(conn, params) do
    # Add request metadata
    enriched_params =
      params
      |> normalize_beacon_data()
      |> add_request_metadata(conn)
      |> add_event_id()

    # Validate required fields
    case validate_beacon_data(enriched_params) do
      :ok ->
        # Forward to Broadway pipeline (async)
        spawn(fn ->
          process_beacon_async(enriched_params)
        end)

        # Return immediate response with CORS headers
        conn
        |> put_resp_header("cache-control", "no-cache, no-store, must-revalidate")
        |> put_resp_header("access-control-allow-origin", "*")
        |> put_resp_header("access-control-allow-methods", "POST, OPTIONS")
        |> put_resp_header("access-control-allow-headers", "content-type")
        |> json(%{status: "ok", event_id: enriched_params["event_id"]})

      {:error, errors} ->
        Logger.warning("Invalid beacon data: #{inspect(errors)}")

        conn
        |> put_status(:bad_request)
        |> put_resp_header("access-control-allow-origin", "*")
        |> json(%{status: "error", errors: errors})
    end
  end

  # Action for GET /api/v1/beacon.js
  @doc """
  Serves the beacon JavaScript file with proper CORS headers.
  """
  def script(conn, _params) do
    # Read beacon.js from static files
    beacon_path = Path.join([:code.priv_dir(:prismatic_web), "static", "beacon.js"])

    case File.read(beacon_path) do
      {:ok, content} ->
        conn
        |> put_resp_content_type("application/javascript")
        |> put_resp_header("cache-control", "public, max-age=3600")
        |> put_resp_header("access-control-allow-origin", "*")
        |> send_resp(200, content)

      {:error, reason} ->
        Logger.error("Failed to read beacon.js: #{inspect(reason)}")

        conn
        |> put_status(:internal_server_error)
        |> json(%{error: "Script not available"})
    end
  end

  # Action for OPTIONS /api/v1/beacon - CORS preflight
  @doc """
  Handles CORS preflight requests for the beacon endpoint.
  """
  def options(conn, _params) do
    conn
    |> put_resp_header("access-control-allow-origin", "*")
    |> put_resp_header("access-control-allow-methods", "POST, OPTIONS")
    |> put_resp_header("access-control-allow-headers", "content-type")
    |> put_resp_header("access-control-max-age", "86400")
    |> send_resp(204, "")
  end

  # Action for GET /api/v1/beacon/pixel
  @doc """
  1x1 transparent pixel endpoint for fallback tracking.
  Useful for email opens or environments where JavaScript is disabled.
  """
  def pixel(conn, params) do
    # Extract basic tracking data from query params
    enriched_params =
      %{
        "session_id" => params["sid"] || generate_session_id(),
        "page_url" => params["url"] || get_referer(conn),
        "timestamp" => DateTime.to_iso8601(DateTime.utc_now()),
        "event_type" => "pixel",
        "referrer" => params["ref"] || get_referer(conn)
      }
      |> add_request_metadata(conn)
      |> add_event_id()

    # Forward to Broadway pipeline (async)
    spawn(fn ->
      process_beacon_async(enriched_params)
    end)

    # Return 1x1 transparent GIF
    transparent_gif = Base.decode64!("R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7")

    conn
    |> put_resp_content_type("image/gif")
    |> put_resp_header("cache-control", "no-cache, no-store, must-revalidate")
    |> put_resp_header("access-control-allow-origin", "*")
    |> send_resp(200, transparent_gif)
  end

  # Action for GET /api/v1/beacon-test
  @doc """
  Serves the beacon test page for development and testing.
  Only available in development/staging environments.
  """
  def test_page(conn, _params) do
    # Only allow in dev/staging
    if Mix.env() in [:dev, :test] do
      test_page_path = Path.join([:code.priv_dir(:prismatic_web), "static", "beacon-test.html"])

      case File.read(test_page_path) do
        {:ok, content} ->
          conn
          |> put_resp_content_type("text/html")
          |> send_resp(200, content)

        {:error, reason} ->
          Logger.error("Failed to read beacon-test.html: #{inspect(reason)}")

          conn
          |> put_status(:internal_server_error)
          |> json(%{error: "Test page not available"})
      end
    else
      conn
      |> put_status(:not_found)
      |> json(%{error: "Not available in production"})
    end
  end

  # Private functions

  defp normalize_beacon_data(params) do
    params
    |> ensure_timestamp()
    |> normalize_event_type()
    |> extract_utm_params()
    |> clean_metadata()
  end

  defp ensure_timestamp(params) do
    case Map.get(params, "timestamp") do
      nil ->
        Map.put(params, "timestamp", DateTime.to_iso8601(DateTime.utc_now()))

      timestamp when is_binary(timestamp) ->
        # Validate and normalize timestamp format
        case DateTime.from_iso8601(timestamp) do
          {:ok, dt, _} ->
            Map.put(params, "timestamp", DateTime.to_iso8601(dt))

          _ ->
            Map.put(params, "timestamp", DateTime.to_iso8601(DateTime.utc_now()))
        end

      _ ->
        Map.put(params, "timestamp", DateTime.to_iso8601(DateTime.utc_now()))
    end
  end

  defp normalize_event_type(params) do
    event_type = Map.get(params, "event_type", "pageview")

    # Ensure it's a valid event type
    valid_types = ["pageview", "click", "scroll", "page_hide", "page_unload", "pixel", "custom"]

    if event_type in valid_types do
      params
    else
      Map.put(params, "event_type", "custom")
    end
  end

  defp extract_utm_params(params) do
    # UTM params might come from the beacon or need extraction from page_url
    utm_keys = ["utm_source", "utm_medium", "utm_campaign", "utm_term", "utm_content"]

    # Check if they're already in params
    has_utm = Enum.any?(utm_keys, &Map.has_key?(params, &1))

    if has_utm do
      params
    else
      # Try to extract from page_url
      case Map.get(params, "page_url") do
        url when is_binary(url) ->
          uri = URI.parse(url)
          query_params = URI.decode_query(uri.query || "")

          Enum.reduce(utm_keys, params, fn key, acc ->
            case Map.get(query_params, key) do
              nil -> acc
              value -> Map.put(acc, key, value)
            end
          end)

        _ ->
          params
      end
    end
  end

  defp clean_metadata(params) do
    # Ensure metadata is a map
    case Map.get(params, "metadata") do
      nil ->
        Map.put(params, "metadata", %{})

      metadata when is_map(metadata) ->
        params

      _ ->
        Map.put(params, "metadata", %{})
    end
  end

  defp add_request_metadata(params, conn) do
    # Add server-side collected metadata
    params
    |> Map.put("ip_address", get_client_ip(conn))
    |> Map.put("server_timestamp", DateTime.to_iso8601(DateTime.utc_now()))
    |> Map.put_new("user_agent", conn |> get_req_header("user-agent") |> List.first())
    |> Map.put("origin", conn |> get_req_header("origin") |> List.first())
  end

  defp add_event_id(params) do
    Map.put_new(params, "event_id", generate_event_id())
  end

  defp validate_beacon_data(params) do
    errors = []

    # Check required fields
    errors =
      errors
      |> validate_required(params, "session_id", "Session ID is required")
      |> validate_required(params, "page_url", "Page URL is required")
      |> validate_required(params, "timestamp", "Timestamp is required")

    # Validate session_id format
    errors =
      case Map.get(params, "session_id") do
        nil ->
          errors

        session_id when is_binary(session_id) ->
          if String.length(session_id) >= 10 do
            errors
          else
            ["Session ID is too short" | errors]
          end

        _ ->
          ["Session ID must be a string" | errors]
      end

    # Validate URL format
    errors =
      case Map.get(params, "page_url") do
        nil ->
          errors

        url when is_binary(url) ->
          case URI.parse(url) do
            %URI{scheme: scheme} when scheme in ["http", "https"] ->
              errors

            _ ->
              ["Invalid page URL format" | errors]
          end

        _ ->
          ["Page URL must be a string" | errors]
      end

    if errors == [] do
      :ok
    else
      {:error, errors}
    end
  end

  defp validate_required(errors, params, field, error_message) do
    case Map.get(params, field) do
      nil -> [error_message | errors]
      "" -> [error_message | errors]
      _ -> errors
    end
  end

  defp process_beacon_async(params) do
    # Extract workspace_id for session namespacing (same logic as before)
    workspace_id = get_in(params, ["metadata", "workspace_id"]) ||
                   params["workspace_id"] ||
                   "default"

    # Prepare ingest params - keep only essential fields for Ingest contract
    ingest_params = %{
      "session_id" => params["session_id"],
      "event_type" => params["event_type"] || "pageview",
      "timestamp" => params["timestamp"],
      "page_url" => params["page_url"],
      "page_title" => params["page_title"],
      "referrer" => params["referrer"],
      "user_agent" => params["user_agent"],
      "ip_address" => params["ip_address"],
      "metadata" => params["metadata"] || %{}
    }
    |> Enum.reject(fn {_, v} -> is_nil(v) end)
    |> Map.new()

    # Delegate to unified ingest
    case Ingest.process_event(workspace_id, ingest_params) do
      :ok ->
        Logger.debug("Beacon event processed via ingest", workspace_id: workspace_id, event_type: ingest_params["event_type"])

      {:error, :enqueue_failed, reason} ->
        Logger.error("Failed to enqueue beacon event: #{inspect(reason)}")

      {:error, :invalid_payload, reason} ->
        Logger.warning("Invalid beacon payload: #{inspect(reason)}")

      {:error, reason} ->
        Logger.error("Beacon ingest error: #{inspect(reason)}")
    end
  rescue
    error ->
      Logger.error("Beacon processing error: #{inspect(error)}")
  end

  # Helper functions for beacon processing

  defp get_client_ip(conn) do
    # Check for forwarded IP headers (in order of preference)
    forwarded_for =
      conn
      |> get_req_header("x-forwarded-for")
      |> List.first()

    real_ip =
      conn
      |> get_req_header("x-real-ip")
      |> List.first()

    # Parse the first IP from x-forwarded-for if present
    ip =
      cond do
        forwarded_for ->
          forwarded_for
          |> String.split(",")
          |> List.first()
          |> String.trim()

        real_ip ->
          real_ip

        true ->
          # Fall back to connection IP
          case conn.remote_ip do
            {a, b, c, d} -> "#{a}.#{b}.#{c}.#{d}"
            {a, b, c, d, e, f, g, h} -> "#{a}:#{b}:#{c}:#{d}:#{e}:#{f}:#{g}:#{h}"
            _ -> "unknown"
          end
      end

    ip
  end

  defp get_referer(conn) do
    conn |> get_req_header("referer") |> List.first()
  end

  defp generate_event_id do
    "evt_" <> Base.encode32(:crypto.strong_rand_bytes(12), padding: false, case: :lower)
  end

  defp generate_session_id do
    "sess_" <> Base.encode32(:crypto.strong_rand_bytes(12), padding: false, case: :lower)
  end
end
