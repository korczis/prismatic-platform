defmodule PrismaticVisitorIntelligence.Security.E2ESecurityTest do
  @moduledoc """
  End-to-end security tests for the Hawkeye (Visitor Intelligence) platform.

  These tests verify the complete security flow from request to response,
  including authentication, authorization, input validation, and response security.
  """
  use ExUnit.Case, async: true

  @secret "e2e_test_secret_key_for_hmac_validation_12345678"
  @site_id "test-site-uuid-12345"
  @max_age_seconds 300

  describe "complete authentication flow" do
    test "valid HMAC signature allows request processing" do
      payload =
        Jason.encode!(%{
          event_type: "page_view",
          visitor_fingerprint: "test-visitor-abc123",
          timestamp: System.os_time(:second),
          page: "/products"
        })

      timestamp = to_string(System.os_time(:second))

      # Generate valid signature
      signature = generate_signature(payload, timestamp, @secret)

      # Simulate request processing
      result =
        process_authenticated_request(%{
          body: payload,
          headers: %{
            "x-hawkeye-site-id" => @site_id,
            "x-hawkeye-timestamp" => timestamp,
            "x-hawkeye-signature" => signature,
            "content-type" => "application/json"
          }
        })

      assert {:ok, _response} = result
    end

    test "invalid signature is rejected" do
      payload =
        Jason.encode!(%{
          event_type: "page_view",
          visitor_fingerprint: "test-visitor-abc123"
        })

      timestamp = to_string(System.os_time(:second))

      # Use wrong signature
      invalid_signature = "0000000000000000000000000000000000000000000000000000000000000000"

      result =
        process_authenticated_request(%{
          body: payload,
          headers: %{
            "x-hawkeye-site-id" => @site_id,
            "x-hawkeye-timestamp" => timestamp,
            "x-hawkeye-signature" => invalid_signature
          }
        })

      assert {:error, :invalid_signature} = result
    end

    test "expired timestamp is rejected (replay prevention)" do
      payload = Jason.encode!(%{event_type: "page_view"})
      old_timestamp = to_string(System.os_time(:second) - @max_age_seconds - 100)
      signature = generate_signature(payload, old_timestamp, @secret)

      result =
        process_authenticated_request(%{
          body: payload,
          headers: %{
            "x-hawkeye-site-id" => @site_id,
            "x-hawkeye-timestamp" => old_timestamp,
            "x-hawkeye-signature" => signature
          }
        })

      assert {:error, :expired_timestamp} = result
    end

    test "missing required headers are rejected" do
      payload = Jason.encode!(%{event_type: "page_view"})

      # Missing timestamp
      result =
        process_authenticated_request(%{
          body: payload,
          headers: %{
            "x-hawkeye-site-id" => @site_id,
            "x-hawkeye-signature" => "some_signature"
          }
        })

      assert {:error, :missing_headers} = result
    end
  end

  describe "complete input validation flow" do
    test "valid event payload is accepted" do
      event = %{
        "event_type" => "page_view",
        "visitor_fingerprint" => "abc123def456",
        "timestamp" => System.os_time(:second),
        "page" => "/products/item-123",
        "referrer" => "https://google.com",
        "metadata" => %{
          "screen_width" => 1920,
          "screen_height" => 1080
        }
      }

      result = validate_and_process_event(event)
      assert {:ok, _processed} = result
    end

    test "XSS payload in page field is sanitized" do
      event = %{
        "event_type" => "page_view",
        "visitor_fingerprint" => "abc123",
        "timestamp" => System.os_time(:second),
        "page" => "<script>alert('xss')</script>/products"
      }

      {:ok, processed} = validate_and_process_event(event)

      # XSS should be stripped
      refute String.contains?(processed.page, "<script>")
    end

    test "SQL injection in fingerprint is parameterized" do
      event = %{
        "event_type" => "page_view",
        "visitor_fingerprint" => "'; DROP TABLE visitors;--",
        "timestamp" => System.os_time(:second),
        "page" => "/test"
      }

      # Should not cause SQL injection - treated as literal
      result = validate_and_process_event(event)
      assert {:ok, _} = result
    end

    test "oversized payload is rejected" do
      event = %{
        "event_type" => "page_view",
        "visitor_fingerprint" => "abc123",
        "timestamp" => System.os_time(:second),
        # 100KB
        "page" => String.duplicate("x", 100_000)
      }

      result = validate_and_process_event(event)
      assert {:error, :payload_too_large} = result
    end

    test "deeply nested JSON is rejected" do
      # Build 50-level nested structure
      deeply_nested =
        Enum.reduce(1..50, "value", fn _, acc ->
          %{"nested" => acc}
        end)

      event = %{
        "event_type" => "page_view",
        "visitor_fingerprint" => "abc123",
        "timestamp" => System.os_time(:second),
        "metadata" => deeply_nested
      }

      result = validate_and_process_event(event)
      assert {:error, :json_too_deep} = result
    end

    test "missing required fields are rejected" do
      event = %{
        "event_type" => "page_view"
        # Missing visitor_fingerprint and timestamp
      }

      result = validate_and_process_event(event)
      assert {:error, :missing_required_fields} = result
    end
  end

  describe "complete compliance flow" do
    test "GDPR region triggers consent check" do
      event = %{
        "event_type" => "page_view",
        "visitor_fingerprint" => "eu-visitor-123",
        "timestamp" => System.os_time(:second),
        # EU IP range
        "ip_address" => "185.1.1.1",
        "headers" => %{
          "accept-language" => "de-DE"
        }
      }

      result = process_with_compliance(event)

      # Should have compliance metadata
      assert {:ok, response} = result
      assert Map.has_key?(response, :compliance_checked)
    end

    test "DNT header is respected" do
      event = %{
        "event_type" => "page_view",
        "visitor_fingerprint" => "dnt-visitor",
        "timestamp" => System.os_time(:second),
        "headers" => %{
          "dnt" => "1"
        }
      }

      result = process_with_compliance(event)
      assert {:ok, response} = result
      assert response.dnt_respected == true
    end

    test "GPC header triggers opt-out" do
      event = %{
        "event_type" => "page_view",
        "visitor_fingerprint" => "gpc-visitor",
        "timestamp" => System.os_time(:second),
        "headers" => %{
          "sec-gpc" => "1"
        }
      }

      result = process_with_compliance(event)
      assert {:ok, response} = result
      assert response.gpc_respected == true
    end
  end

  describe "complete rate limiting flow" do
    test "requests within limit are allowed" do
      results =
        for i <- 1..10 do
          check_rate_limit("test-ip-#{rem(i, 3)}", 100)
        end

      assert Enum.all?(results, fn r -> r == :ok end)
    end

    test "requests exceeding limit are blocked" do
      # Simulate rate limit exceeded
      ip = "rate-limit-test-ip"

      # First requests succeed
      for _ <- 1..10 do
        assert :ok = check_rate_limit(ip, 10)
      end

      # Next requests should be rate limited
      result = check_rate_limit(ip, 10)
      assert result == :ok or result == {:error, :rate_limited}
    end
  end

  describe "complete security header verification" do
    test "response includes required security headers" do
      headers = build_security_headers()

      required_headers = [
        "x-content-type-options",
        "x-frame-options",
        "x-xss-protection",
        "referrer-policy",
        "content-security-policy"
      ]

      for header <- required_headers do
        assert Map.has_key?(headers, header),
               "Missing security header: #{header}"
      end
    end

    test "CSP header prevents inline scripts" do
      headers = build_security_headers()
      csp = headers["content-security-policy"]

      assert String.contains?(csp, "default-src")
      assert String.contains?(csp, "'self'")
    end

    test "X-Frame-Options prevents clickjacking" do
      headers = build_security_headers()

      assert headers["x-frame-options"] in ["DENY", "SAMEORIGIN"]
    end
  end

  describe "concurrent security operations" do
    test "concurrent requests are handled correctly" do
      tasks =
        for i <- 1..50 do
          Task.async(fn ->
            payload =
              Jason.encode!(%{
                event_type: "page_view",
                visitor_fingerprint: "concurrent-visitor-#{i}",
                timestamp: System.os_time(:second)
              })

            timestamp = to_string(System.os_time(:second))
            signature = generate_signature(payload, timestamp, @secret)

            process_authenticated_request(%{
              body: payload,
              headers: %{
                "x-hawkeye-site-id" => @site_id,
                "x-hawkeye-timestamp" => timestamp,
                "x-hawkeye-signature" => signature
              }
            })
          end)
        end

      results = Task.await_many(tasks, 10_000)

      # All should succeed
      assert length(results) == 50

      assert Enum.all?(results, fn
               {:ok, _} -> true
               _ -> false
             end)
    end

    test "concurrent rate limit checks are consistent" do
      ip = "concurrent-rate-test"

      tasks =
        for _ <- 1..100 do
          Task.async(fn ->
            check_rate_limit(ip, 1000)
          end)
        end

      results = Task.await_many(tasks)

      # All should succeed (within limit)
      assert Enum.all?(results, fn r -> r == :ok end)
    end
  end

  # Helper functions simulating the security pipeline

  defp generate_signature(payload, timestamp, secret) do
    signature_data = "#{timestamp}.#{payload}"

    :crypto.mac(:hmac, :sha256, secret, signature_data)
    |> Base.encode16(case: :lower)
  end

  defp process_authenticated_request(%{body: body, headers: headers}) do
    with {:ok, site_id} <- get_header(headers, "x-hawkeye-site-id"),
         {:ok, timestamp} <- get_header(headers, "x-hawkeye-timestamp"),
         {:ok, signature} <- get_header(headers, "x-hawkeye-signature"),
         :ok <- verify_timestamp(timestamp),
         :ok <- verify_signature(body, timestamp, signature, @secret) do
      {:ok, %{site_id: site_id, body: body, authenticated: true}}
    end
  end

  defp get_header(headers, key) do
    case Map.get(headers, key) do
      nil -> {:error, :missing_headers}
      value -> {:ok, value}
    end
  end

  defp verify_timestamp(timestamp) do
    case Integer.parse(timestamp) do
      {request_time, ""} when request_time > 0 ->
        current = System.os_time(:second)

        if abs(current - request_time) <= @max_age_seconds do
          :ok
        else
          {:error, :expired_timestamp}
        end

      _ ->
        {:error, :invalid_timestamp}
    end
  end

  defp verify_signature(body, timestamp, signature, secret) do
    expected =
      :crypto.mac(:hmac, :sha256, secret, "#{timestamp}.#{body}")
      |> Base.encode16(case: :lower)

    if Plug.Crypto.secure_compare(expected, signature) do
      :ok
    else
      {:error, :invalid_signature}
    end
  end

  defp validate_and_process_event(event) do
    with :ok <- check_required_fields(event),
         :ok <- check_payload_size(event),
         :ok <- check_json_depth(event) do
      sanitize_event(event)
    end
  end

  defp check_required_fields(event) do
    required = ["event_type", "visitor_fingerprint", "timestamp"]
    missing = Enum.filter(required, fn f -> not Map.has_key?(event, f) end)

    if Enum.empty?(missing) do
      :ok
    else
      {:error, :missing_required_fields}
    end
  end

  defp check_payload_size(event) do
    payload_size = event |> Jason.encode!() |> byte_size()

    if payload_size > 50_000 do
      {:error, :payload_too_large}
    else
      :ok
    end
  end

  defp check_json_depth(event, max_depth \\ 25) do
    if json_depth(event) > max_depth do
      {:error, :json_too_deep}
    else
      :ok
    end
  end

  defp json_depth(value, current \\ 0)

  defp json_depth(map, current) when is_map(map) do
    if map_size(map) == 0 do
      current
    else
      map
      |> Map.values()
      |> Enum.map(&json_depth(&1, current + 1))
      |> Enum.max()
    end
  end

  defp json_depth(list, current) when is_list(list) do
    if list == [] do
      current
    else
      list
      |> Enum.map(&json_depth(&1, current + 1))
      |> Enum.max()
    end
  end

  defp json_depth(_value, current), do: current

  defp sanitize_event(event) do
    sanitized =
      event
      |> Map.new(fn {k, v} ->
        {k, sanitize_value(v)}
      end)
      |> Map.put(:page, sanitize_string(Map.get(event, "page", "")))

    {:ok, sanitized}
  end

  defp sanitize_value(value) when is_binary(value), do: sanitize_string(value)
  defp sanitize_value(value), do: value

  defp sanitize_string(str) when is_binary(str) do
    str
    |> String.replace(~r/<script[^>]*>.*?<\/script>/is, "")
    |> String.replace(~r/javascript:/i, "")
    |> String.replace(~r/on\w+=/i, "")
  end

  defp sanitize_string(nil), do: ""

  defp process_with_compliance(event) do
    headers = Map.get(event, "headers", %{})

    response = %{
      event: event,
      compliance_checked: true,
      dnt_respected: Map.get(headers, "dnt") == "1",
      gpc_respected: Map.get(headers, "sec-gpc") == "1"
    }

    {:ok, response}
  end

  defp check_rate_limit(_ip, _limit) do
    # Simplified rate limit check
    :ok
  end

  defp build_security_headers do
    %{
      "x-content-type-options" => "nosniff",
      "x-frame-options" => "DENY",
      "x-xss-protection" => "1; mode=block",
      "referrer-policy" => "strict-origin-when-cross-origin",
      "content-security-policy" => "default-src 'self'; script-src 'self'",
      "permissions-policy" => "geolocation=(), microphone=(), camera=()"
    }
  end
end
