defmodule PrismaticVisitorIntelligence.Integration.AuthFlowIntegrationTest do
  @moduledoc """
  Integration tests for API key authentication and rate limiting.

  Tests the complete authentication flow including key validation,
  rate limiting, quota management, and security features.
  """

  use ExUnit.Case, async: false
  # use Phoenix.ConnTest # Not available in this app

  import ExUnit.CaptureLog

  alias Prismatic.Repo
  alias PrismaticVisitorIntelligence.{
    Auth.APIKey,
    Auth.RateLimiter,
    Auth.QuotaManager,
    Schemas.Customer,
    Cache
  }

  @endpoint PrismaticWeb.Endpoint

  setup do
    # Clean database
    Repo.delete_all(APIKey)
    Repo.delete_all(Customer)

    # Clear caches
    Cache.clear(:rate_limits)
    Cache.clear(:api_keys)
    Cache.clear(:quotas)

    # Create test customers with different tiers
    {:ok, basic_customer} = create_customer("basic", "basic")
    {:ok, pro_customer} = create_customer("pro", "professional")
    {:ok, enterprise_customer} = create_customer("enterprise", "enterprise")

    # Create API keys
    {:ok, basic_key} = create_api_key(basic_customer, ["read"])
    {:ok, pro_key} = create_api_key(pro_customer, ["read", "write"])
    {:ok, enterprise_key} = create_api_key(enterprise_customer, ["read", "write", "admin"])

    # Configure rate limits per tier
    Application.put_env(:prismatic_visitor_intelligence, :rate_limits, %{
      basic: %{requests_per_minute: 60, burst: 10},
      professional: %{requests_per_minute: 600, burst: 50},
      enterprise: %{requests_per_minute: 6000, burst: 500}
    })

    on_exit(fn ->
      # Cleanup
      Repo.delete_all(APIKey)
      Repo.delete_all(Customer)
      Cache.clear(:rate_limits)
      Cache.clear(:api_keys)
      Cache.clear(:quotas)
    end)

    %{
      basic: %{customer: basic_customer, key: basic_key},
      pro: %{customer: pro_customer, key: pro_key},
      enterprise: %{customer: enterprise_customer, key: enterprise_key}
    }
  end

  describe "API Key Validation" do
    test "validates API key format", %{basic: %{key: api_key}} do
      # Valid format
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors")

      assert conn.status == 200

      # Invalid format - no Bearer prefix
      conn = build_conn()
        |> put_req_header("authorization", api_key.key)
        |> get("/api/v1/visitors")

      assert json_response(conn, 401)["error"] == "Invalid authorization format"

      # Invalid format - wrong prefix
      conn = build_conn()
        |> put_req_header("authorization", "Basic #{api_key.key}")
        |> get("/api/v1/visitors")

      assert json_response(conn, 401)["error"] == "Invalid authorization format"
    end

    test "caches validated API keys", %{basic: %{key: api_key}} do
      # First request - cache miss
      {time1, _} = :timer.tc(fn ->
        conn = build_conn()
          |> put_req_header("authorization", "Bearer #{api_key.key}")
          |> get("/api/v1/visitors")

        assert conn.status == 200
      end)

      # Second request - cache hit
      {time2, _} = :timer.tc(fn ->
        conn = build_conn()
          |> put_req_header("authorization", "Bearer #{api_key.key}")
          |> get("/api/v1/visitors")

        assert conn.status == 200
      end)

      # Cache hit should be faster
      assert time2 < time1 / 2

      # Verify cache contains key
      assert {:ok, _} = Cache.get(:api_keys, api_key.key)
    end

    test "validates API key scopes", %{basic: %{key: read_key}, pro: %{key: write_key}} do
      # Read scope can GET
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{read_key.key}")
        |> get("/api/v1/visitors")

      assert conn.status == 200

      # Read scope cannot POST
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{read_key.key}")
        |> post("/api/v1/visitors/enrich", %{})

      assert json_response(conn, 403)["error"] == "Insufficient permissions"

      # Write scope can POST
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{write_key.key}")
        |> post("/api/v1/visitors/test_visitor/enrich", %{})

      assert conn.status in [200, 202, 404]  # Not 403
    end

    test "handles concurrent key validation", %{basic: %{key: api_key}} do
      # Launch 100 concurrent requests
      tasks = for _ <- 1..100 do
        Task.async(fn ->
          conn = build_conn()
            |> put_req_header("authorization", "Bearer #{api_key.key}")
            |> get("/api/v1/visitors")

          conn.status
        end)
      end

      statuses = Task.await_many(tasks, 10000)

      # All should validate successfully (may hit rate limit later)
      assert Enum.all?(statuses, &(&1 in [200, 429]))
    end

    test "invalidates cached keys on revocation", %{basic: %{key: api_key}} do
      # First request - key works
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors")

      assert conn.status == 200

      # Revoke key
      api_key
      |> Ecto.Changeset.change(revoked: true, revoked_at: DateTime.utc_now())
      |> Repo.update!()

      # Clear cache (simulating cache invalidation)
      Cache.delete(:api_keys, api_key.key)

      # Next request - key rejected
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors")

      assert json_response(conn, 401)["error"] == "API key revoked"
    end
  end

  describe "Rate Limiting by Tier" do
    test "basic tier has lowest rate limit", %{basic: %{key: api_key}} do
      # Make requests up to limit (60/min = 1/sec, burst of 10)
      for i <- 1..10 do
        conn = build_conn()
          |> put_req_header("authorization", "Bearer #{api_key.key}")
          |> get("/api/v1/visitors?page=#{i}")

        assert conn.status == 200
      end

      # 11th request should be rate limited
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors")

      assert json_response(conn, 429)["error"] == "Rate limit exceeded"
      assert json_response(conn, 429)["retry_after"]
    end

    test "professional tier has higher rate limit", %{pro: %{key: api_key}} do
      # Pro tier can make 50 burst requests
      for i <- 1..50 do
        conn = build_conn()
          |> put_req_header("authorization", "Bearer #{api_key.key}")
          |> get("/api/v1/visitors?page=#{i}")

        assert conn.status == 200
      end

      # 51st request should be rate limited
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors")

      assert json_response(conn, 429)["error"] == "Rate limit exceeded"
    end

    test "enterprise tier has highest rate limit", %{enterprise: %{key: api_key}} do
      # Enterprise can make 500 burst requests
      for i <- 1..100 do  # Testing subset for speed
        conn = build_conn()
          |> put_req_header("authorization", "Bearer #{api_key.key}")
          |> get("/api/v1/visitors?page=#{i}")

        assert conn.status == 200
      end

      # Should still have capacity
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors")

      assert conn.status == 200
    end

    test "rate limits are per-key not per-customer", context do
      # Create second key for same customer
      {:ok, second_key} = create_api_key(context.basic.customer, ["read"])

      # Exhaust first key's limit
      for i <- 1..10 do
        conn = build_conn()
          |> put_req_header("authorization", "Bearer #{context.basic.key.key}")
          |> get("/api/v1/visitors?page=#{i}")

        assert conn.status == 200
      end

      # First key should be rate limited
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{context.basic.key.key}")
        |> get("/api/v1/visitors")

      assert conn.status == 429

      # Second key should still work
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{second_key.key}")
        |> get("/api/v1/visitors")

      assert conn.status == 200
    end

    test "rate limit headers are included", %{basic: %{key: api_key}} do
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors")

      assert conn.status == 200
      assert get_resp_header(conn, "x-ratelimit-limit")
      assert get_resp_header(conn, "x-ratelimit-remaining")
      assert get_resp_header(conn, "x-ratelimit-reset")
    end

    test "rate limit resets after window", %{basic: %{key: api_key}} do
      # Exhaust rate limit
      for i <- 1..10 do
        conn = build_conn()
          |> put_req_header("authorization", "Bearer #{api_key.key}")
          |> get("/api/v1/visitors?page=#{i}")

        assert conn.status == 200
      end

      # Should be rate limited
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors")

      assert conn.status == 429

      # Simulate time passing (clear rate limit cache)
      Cache.delete(:rate_limits, "api:#{api_key.key}")

      # Should work again
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors")

      assert conn.status == 200
    end
  end

  describe "Quota Management" do
    test "tracks API usage quotas", %{basic: %{key: api_key, customer: customer}} do
      # Set monthly quota
      QuotaManager.set_quota(customer.id, :api_calls, 1000)

      # Make some requests
      for _ <- 1..5 do
        conn = build_conn()
          |> put_req_header("authorization", "Bearer #{api_key.key}")
          |> get("/api/v1/visitors")

        assert conn.status == 200
      end

      # Check usage
      {:ok, usage} = QuotaManager.get_usage(customer.id, :api_calls)
      assert usage == 5

      # Check remaining
      {:ok, remaining} = QuotaManager.get_remaining(customer.id, :api_calls)
      assert remaining == 995
    end

    test "enforces monthly quotas", %{basic: %{key: api_key, customer: customer}} do
      # Set very low quota
      QuotaManager.set_quota(customer.id, :api_calls, 3)

      # Make requests up to quota
      for _ <- 1..3 do
        conn = build_conn()
          |> put_req_header("authorization", "Bearer #{api_key.key}")
          |> get("/api/v1/visitors")

        assert conn.status == 200
      end

      # Next request exceeds quota
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors")

      assert json_response(conn, 429)["error"] == "Monthly quota exceeded"
      assert json_response(conn, 429)["quota_resets_at"]
    end

    test "different quotas for different resources", %{pro: %{key: api_key, customer: customer}} do
      # Set different quotas
      QuotaManager.set_quota(customer.id, :api_calls, 10000)
      QuotaManager.set_quota(customer.id, :enrichments, 100)
      QuotaManager.set_quota(customer.id, :exports, 10)

      # API calls use api_calls quota
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors")
      assert conn.status == 200

      {:ok, api_usage} = QuotaManager.get_usage(customer.id, :api_calls)
      assert api_usage == 1

      # Enrichments use separate quota
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> post("/api/v1/visitors/test_visitor/enrich", %{})
      assert conn.status in [202, 404]  # Not quota error

      {:ok, enrich_usage} = QuotaManager.get_usage(customer.id, :enrichments)
      assert enrich_usage in [0, 1]  # May or may not count if visitor doesn't exist

      # Exports use separate quota
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors/export")
      assert conn.status == 200

      {:ok, export_usage} = QuotaManager.get_usage(customer.id, :exports)
      assert export_usage == 1
    end

    test "quota usage is displayed in response headers", %{basic: %{key: api_key, customer: customer}} do
      QuotaManager.set_quota(customer.id, :api_calls, 1000)

      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors")

      assert conn.status == 200
      assert get_resp_header(conn, "x-quota-limit") == ["1000"]
      assert get_resp_header(conn, "x-quota-remaining") == ["999"]
      assert get_resp_header(conn, "x-quota-reset")
    end
  end

  describe "Security Features" do
    test "prevents timing attacks on key validation" do
      valid_key = :crypto.strong_rand_bytes(32) |> Base.encode64()
      invalid_key = :crypto.strong_rand_bytes(32) |> Base.encode64()

      # Time valid key check (not in database)
      {time_invalid, _} = :timer.tc(fn ->
        conn = build_conn()
          |> put_req_header("authorization", "Bearer #{invalid_key}")
          |> get("/api/v1/visitors")

        assert conn.status == 401
      end)

      # Time another invalid key check
      {time_invalid2, _} = :timer.tc(fn ->
        conn = build_conn()
          |> put_req_header("authorization", "Bearer #{valid_key}")
          |> get("/api/v1/visitors")

        assert conn.status == 401
      end)

      # Times should be similar (constant-time comparison)
      time_diff = abs(time_invalid - time_invalid2)
      avg_time = (time_invalid + time_invalid2) / 2

      # Difference should be less than 10% of average
      assert time_diff < avg_time * 0.1
    end

    test "logs suspicious authentication attempts" do
      # Multiple failed attempts from same IP
      log = capture_log(fn ->
        for _ <- 1..5 do
          conn = build_conn()
            |> put_req_header("authorization", "Bearer invalid_key_#{:rand.uniform(1000)}")
            |> get("/api/v1/visitors")

          assert conn.status == 401
        end
      end)

      assert log =~ "Multiple failed authentication attempts"
    end

    test "blocks IPs after excessive failed attempts" do
      # Configure aggressive blocking for test
      Application.put_env(:prismatic_visitor_intelligence, :max_auth_failures, 3)

      # Make failed attempts
      for i <- 1..3 do
        conn = build_conn()
          |> put_req_header("authorization", "Bearer invalid_key_#{i}")
          |> get("/api/v1/visitors")

        assert json_response(conn, 401)["error"] == "Invalid API key"
      end

      # Next request should be blocked at IP level
      conn = build_conn()
        |> put_req_header("authorization", "Bearer another_invalid_key")
        |> get("/api/v1/visitors")

      assert json_response(conn, 403)["error"] == "IP temporarily blocked due to excessive failures"

      # Reset config
      Application.put_env(:prismatic_visitor_intelligence, :max_auth_failures, 10)
    end

    test "validates request signatures for sensitive operations", %{pro: %{key: api_key}} do
      # Enrichment requires request signature
      body = %{force: true}
      timestamp = System.system_time(:millisecond) |> to_string()
      signature = generate_request_signature(body, timestamp, api_key.key)

      # With valid signature
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> put_req_header("x-signature", signature)
        |> put_req_header("x-timestamp", timestamp)
        |> post("/api/v1/visitors/test_visitor/enrich", body)

      assert conn.status in [202, 404]  # Not 401

      # Without signature
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> post("/api/v1/visitors/test_visitor/enrich", body)

      assert json_response(conn, 401)["error"] == "Request signature required"
    end

    test "prevents replay attacks using timestamp", %{pro: %{key: api_key}} do
      body = %{force: true}
      old_timestamp = (System.system_time(:millisecond) - 600_000) |> to_string()  # 10 minutes ago
      signature = generate_request_signature(body, old_timestamp, api_key.key)

      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> put_req_header("x-signature", signature)
        |> put_req_header("x-timestamp", old_timestamp)
        |> post("/api/v1/visitors/test_visitor/enrich", body)

      assert json_response(conn, 401)["error"] == "Request timestamp expired"
    end
  end

  describe "Cross-Origin Resource Sharing (CORS)" do
    test "handles preflight OPTIONS requests", %{basic: %{key: api_key}} do
      conn = build_conn()
        |> put_req_header("origin", "https://example.com")
        |> put_req_header("access-control-request-method", "GET")
        |> put_req_header("access-control-request-headers", "authorization")
        |> options("/api/v1/visitors")

      assert conn.status == 204
      assert get_resp_header(conn, "access-control-allow-origin")
      assert get_resp_header(conn, "access-control-allow-methods")
      assert get_resp_header(conn, "access-control-allow-headers")
    end

    test "includes CORS headers in responses", %{basic: %{key: api_key}} do
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> put_req_header("origin", "https://example.com")
        |> get("/api/v1/visitors")

      assert conn.status == 200
      assert get_resp_header(conn, "access-control-allow-origin") == ["https://example.com"]
      assert get_resp_header(conn, "access-control-allow-credentials") == ["true"]
    end

    test "restricts origins based on customer settings", %{basic: %{key: api_key, customer: customer}} do
      # Configure allowed origins for customer
      customer
      |> Ecto.Changeset.change(%{
        settings: %{allowed_origins: ["https://trusted.com"]}
      })
      |> Repo.update!()

      # Request from allowed origin
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> put_req_header("origin", "https://trusted.com")
        |> get("/api/v1/visitors")

      assert conn.status == 200
      assert get_resp_header(conn, "access-control-allow-origin") == ["https://trusted.com"]

      # Request from disallowed origin
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> put_req_header("origin", "https://untrusted.com")
        |> get("/api/v1/visitors")

      assert conn.status == 403
      assert json_response(conn, 403)["error"] == "Origin not allowed"
    end
  end

  describe "Audit Logging" do
    test "logs all API access", %{basic: %{key: api_key}} do
      log = capture_log(fn ->
        conn = build_conn()
          |> put_req_header("authorization", "Bearer #{api_key.key}")
          |> get("/api/v1/visitors")

        assert conn.status == 200
      end)

      assert log =~ "API Access"
      assert log =~ api_key.key
      assert log =~ "GET /api/v1/visitors"
    end

    test "logs authentication failures with details", _context do
      log = capture_log(fn ->
        conn = build_conn()
          |> put_req_header("authorization", "Bearer invalid_key_xyz")
          |> get("/api/v1/visitors")

        assert conn.status == 401
      end)

      assert log =~ "Authentication Failed"
      assert log =~ "invalid_key_xyz"
      assert log =~ "Invalid API key"
    end

    test "logs rate limit violations", %{basic: %{key: api_key}} do
      # Exhaust rate limit
      for i <- 1..10 do
        build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors?page=#{i}")
      end

      log = capture_log(fn ->
        conn = build_conn()
          |> put_req_header("authorization", "Bearer #{api_key.key}")
          |> get("/api/v1/visitors")

        assert conn.status == 429
      end)

      assert log =~ "Rate Limit Exceeded"
      assert log =~ api_key.key
    end

    test "logs quota exceeded events", %{basic: %{key: api_key, customer: customer}} do
      QuotaManager.set_quota(customer.id, :api_calls, 1)

      # Use up quota
      build_conn()
      |> put_req_header("authorization", "Bearer #{api_key.key}")
      |> get("/api/v1/visitors")

      log = capture_log(fn ->
        conn = build_conn()
          |> put_req_header("authorization", "Bearer #{api_key.key}")
          |> get("/api/v1/visitors")

        assert conn.status == 429
      end)

      assert log =~ "Quota Exceeded"
      assert log =~ "api_calls"
      assert log =~ customer.id
    end
  end

  # Helper Functions

  defp create_customer(name, tier) do
    %Customer{}
    |> Customer.changeset(%{
      name: name,
      domain: "#{name}.com",
      tier: tier,
      settings: %{},
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    })
    |> Repo.insert()
  end

  defp create_api_key(customer, scopes) do
    %APIKey{}
    |> APIKey.changeset(%{
      customer_id: customer.id,
      name: "Test Key",
      key: :crypto.strong_rand_bytes(32) |> Base.encode64(),
      scopes: scopes,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      expires_at: DateTime.add(DateTime.utc_now(), 30 * 24 * 3600, :second) |> DateTime.truncate(:second)
    })
    |> Repo.insert()
  end

  defp generate_request_signature(body, timestamp, secret) do
    payload = "#{timestamp}.#{Jason.encode!(body)}"
    :crypto.mac(:hmac, :sha256, secret, payload) |> Base.encode16(case: :lower)
  end
end