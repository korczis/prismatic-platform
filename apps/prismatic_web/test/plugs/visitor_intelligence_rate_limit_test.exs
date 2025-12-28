defmodule PrismaticWebTest.Plugs.VisitorIntelligenceRateLimitTest do
  use ExUnit.Case, async: false
  use Plug.Test

  alias Prismatic.FeatureFlags
  alias PrismaticWeb.Plugs.VisitorIntelligenceRateLimit

  # Test configuration with stricter limits for faster testing
  @test_config %{
    per_ip_limit: 5,
    per_workspace_limit: 20,
    # 1 second window for fast tests
    window_size_ms: 1000,
    exempt_workspaces: ["internal", "pilot"],
    exempt_ips: ["127.0.0.1"],
    # No random cleanup during tests
    cleanup_probability: 0.0,
    ets_table: :test_vi_rate_limits,
    enabled: true
  }

  setup do
    # Initialize feature flags ETS table
    FeatureFlags.init_table()

    # Clean up any existing flags
    :ets.delete_all_objects(FeatureFlags)

    # Clean up rate limiting table
    try do
      :ets.delete(@test_config.ets_table)
    rescue
      ArgumentError -> :ok
    end

    # Create fresh test table
    :ets.new(@test_config.ets_table, [
      :set,
      :public,
      :named_table,
      read_concurrency: true,
      write_concurrency: true
    ])

    :ok
  end

  describe "init/1" do
    test "merges provided options with defaults" do
      opts = VisitorIntelligenceRateLimit.init(per_ip_limit: 50)
      assert Keyword.get(opts, :per_ip_limit) == 50
    end

    test "creates ETS table if it doesn't exist" do
      table_name = :test_init_table

      # Ensure table doesn't exist
      try do
        :ets.delete(table_name)
      rescue
        ArgumentError -> :ok
      end

      opts = VisitorIntelligenceRateLimit.init(ets_table: table_name)

      # Table should now exist
      info = :ets.info(table_name)
      assert info != :undefined

      # Cleanup
      :ets.delete(table_name)
    end
  end

  describe "call/2 with disabled flag" do
    test "allows request when rate limiting is disabled" do
      opts = Enum.to_list(Map.put(@test_config, :enabled, false))

      conn = make_conn(%{})
      result = VisitorIntelligenceRateLimit.call(conn, opts)

      assert result == conn
    end
  end

  describe "call/2 with feature flags disabled" do
    test "allows request when vi_enabled is false (default)" do
      opts = Enum.to_list(@test_config)

      # vi_enabled defaults to false
      conn = make_conn(%{"workspace_id" => "test_workspace"})
      result = VisitorIntelligenceRateLimit.call(conn, opts)

      assert result == conn
    end

    test "allows request when vi_enabled is true but vi_rate_limiting_enabled is false" do
      opts = Enum.to_list(@test_config)

      # Enable VI but not rate limiting
      FeatureFlags.enable(:vi_enabled)
      # vi_rate_limiting_enabled defaults to false

      conn = make_conn(%{"workspace_id" => "test_workspace"})
      result = VisitorIntelligenceRateLimit.call(conn, opts)

      assert result == conn
    end
  end

  describe "call/2 with exemptions" do
    test "exempt workspace always passes even when over limit" do
      opts = Enum.to_list(@test_config)

      # Enable flags
      FeatureFlags.enable(:vi_enabled)
      FeatureFlags.enable(:vi_rate_limiting_enabled)

      # Generate requests over the limit for exempt workspace
      for _ <- 1..10 do
        conn = make_conn(%{"workspace_id" => "internal"})
        result = VisitorIntelligenceRateLimit.call(conn, opts)
        assert result == conn
      end
    end

    test "exempt IP always passes even when over limit" do
      opts = Enum.to_list(@test_config)

      # Enable flags
      FeatureFlags.enable(:vi_enabled)
      FeatureFlags.enable(:vi_rate_limiting_enabled)

      # Generate requests over the limit from exempt IP
      for _ <- 1..10 do
        conn = make_conn(%{}, remote_ip: {127, 0, 0, 1})
        result = VisitorIntelligenceRateLimit.call(conn, opts)
        assert result == conn
      end
    end
  end

  describe "call/2 with per-IP rate limiting" do
    test "allows requests within IP limit" do
      opts = Enum.to_list(@test_config)

      # Enable flags for unknown workspace (triggers strict IP limiting)
      FeatureFlags.enable(:vi_enabled, percentage: 100)
      FeatureFlags.enable(:vi_rate_limiting_enabled, percentage: 100)

      # Make requests up to limit
      for _ <- 1..@test_config.per_ip_limit do
        conn = make_conn(%{}, remote_ip: {192, 168, 1, 100})
        result = VisitorIntelligenceRateLimit.call(conn, opts)
        assert result == conn
      end
    end

    test "returns 429 when IP limit exceeded" do
      opts = Enum.to_list(@test_config)

      # Enable flags
      FeatureFlags.enable(:vi_enabled, percentage: 100)
      FeatureFlags.enable(:vi_rate_limiting_enabled, percentage: 100)

      ip = {192, 168, 1, 101}

      # Fill up to limit
      for _ <- 1..@test_config.per_ip_limit do
        conn = make_conn(%{}, remote_ip: ip)
        result = VisitorIntelligenceRateLimit.call(conn, opts)
        assert result == conn
      end

      # Next request should be rate limited
      conn = make_conn(%{}, remote_ip: ip)
      result = VisitorIntelligenceRateLimit.call(conn, opts)

      assert result.status == 429
      assert get_resp_header(result, "retry-after") != []
      assert result.halted == true
    end
  end

  describe "call/2 with per-workspace rate limiting" do
    test "allows requests within workspace limit" do
      opts = Enum.to_list(@test_config)

      # Enable flags for specific workspace
      FeatureFlags.enable(:vi_enabled, percentage: 0, users: ["test_workspace"])
      FeatureFlags.enable(:vi_rate_limiting_enabled, percentage: 0, users: ["test_workspace"])

      # Make requests up to limit
      for i <- 1..@test_config.per_workspace_limit do
        # Use different IPs to avoid IP limit
        ip = {192, 168, 1, rem(i, 254) + 1}
        conn = make_conn(%{"workspace_id" => "test_workspace"}, remote_ip: ip)
        result = VisitorIntelligenceRateLimit.call(conn, opts)
        assert result == conn
      end
    end

    test "returns 429 when workspace limit exceeded" do
      opts = Enum.to_list(@test_config)

      # Enable flags for specific workspace
      FeatureFlags.enable(:vi_enabled, percentage: 0, users: ["test_workspace"])
      FeatureFlags.enable(:vi_rate_limiting_enabled, percentage: 0, users: ["test_workspace"])

      # Fill up to workspace limit
      for i <- 1..@test_config.per_workspace_limit do
        # Use different IPs to avoid IP limit
        ip = {192, 168, 1, rem(i, 254) + 1}
        conn = make_conn(%{"workspace_id" => "test_workspace"}, remote_ip: ip)
        result = VisitorIntelligenceRateLimit.call(conn, opts)
        assert result == conn
      end

      # Next request should be rate limited
      conn = make_conn(%{"workspace_id" => "test_workspace"}, remote_ip: {10, 0, 0, 1})
      result = VisitorIntelligenceRateLimit.call(conn, opts)

      assert result.status == 429
      assert get_resp_header(result, "retry-after") != []
      assert result.halted == true
    end
  end

  describe "call/2 with batch endpoint weighted cost" do
    test "batch endpoint consumes cost based on event count" do
      opts = Enum.to_list(@test_config)

      # Enable flags
      FeatureFlags.enable(:vi_enabled, percentage: 100)
      FeatureFlags.enable(:vi_rate_limiting_enabled, percentage: 100)

      # Single request with 3 events should consume 3 cost
      conn =
        :post
        |> conn("/api/beacon/batch")
        |> put_remote_ip({192, 168, 1, 200})
        |> put_req_header("content-type", "application/json")
        |> assign(:body_params, %{"events" => [%{}, %{}, %{}]})

      result = VisitorIntelligenceRateLimit.call(conn, opts)
      assert result == conn

      # Now we should only have 2 more slots available (5 - 3 = 2)
      # Send 2 more single events
      for _ <- 1..2 do
        conn = make_conn(%{}, remote_ip: {192, 168, 1, 200})
        result = VisitorIntelligenceRateLimit.call(conn, opts)
        assert result == conn
      end

      # Next request should be rate limited
      conn = make_conn(%{}, remote_ip: {192, 168, 1, 200})
      result = VisitorIntelligenceRateLimit.call(conn, opts)

      assert result.status == 429
    end
  end

  describe "call/2 with unknown workspace" do
    test "unknown workspace gets strict IP limiting" do
      opts = Enum.to_list(@test_config)

      # Enable flags globally
      FeatureFlags.enable(:vi_enabled, percentage: 100)
      FeatureFlags.enable(:vi_rate_limiting_enabled, percentage: 100)

      ip = {192, 168, 1, 201}

      # Fill up to IP limit for unknown workspace
      for _ <- 1..@test_config.per_ip_limit do
        # No workspace_id param
        conn = make_conn(%{}, remote_ip: ip)
        result = VisitorIntelligenceRateLimit.call(conn, opts)
        assert result == conn
      end

      # Next request should be rate limited
      conn = make_conn(%{}, remote_ip: ip)
      result = VisitorIntelligenceRateLimit.call(conn, opts)

      assert result.status == 429
    end
  end

  describe "call/2 with fail-open behavior" do
    test "fails open when ETS table missing" do
      opts = Enum.to_list(Map.put(@test_config, :ets_table, :nonexistent_table))

      # Enable flags
      FeatureFlags.enable(:vi_enabled, percentage: 100)
      FeatureFlags.enable(:vi_rate_limiting_enabled, percentage: 100)

      # Should not fail even with missing table
      conn = make_conn(%{"workspace_id" => "test"})
      result = VisitorIntelligenceRateLimit.call(conn, opts)

      assert result == conn
    end

    test "fails open when feature flag check fails" do
      opts = Enum.to_list(@test_config)

      # Delete the feature flags table to simulate failure
      :ets.delete(FeatureFlags)

      conn = make_conn(%{"workspace_id" => "test"})
      result = VisitorIntelligenceRateLimit.call(conn, opts)

      # Should fail open and allow request
      assert result == conn
    end
  end

  describe "response formats" do
    test "pixel endpoint returns 1x1 GIF when rate limited" do
      opts = Enum.to_list(@test_config)

      # Enable flags
      FeatureFlags.enable(:vi_enabled, percentage: 100)
      FeatureFlags.enable(:vi_rate_limiting_enabled, percentage: 100)

      ip = {192, 168, 1, 202}

      # Fill up to limit
      for _ <- 1..@test_config.per_ip_limit do
        conn = make_conn(%{}, remote_ip: ip, path: "/api/beacon/pixel")
        result = VisitorIntelligenceRateLimit.call(conn, opts)
        assert result == conn
      end

      # Next request should return GIF
      conn = make_conn(%{}, remote_ip: ip, path: "/api/beacon/pixel")
      result = VisitorIntelligenceRateLimit.call(conn, opts)

      assert result.status == 429
      assert get_resp_header(result, "content-type") == ["image/gif"]
      assert result.halted == true
    end

    test "API endpoint returns JSON error when rate limited" do
      opts = Enum.to_list(@test_config)

      # Enable flags
      FeatureFlags.enable(:vi_enabled, percentage: 100)
      FeatureFlags.enable(:vi_rate_limiting_enabled, percentage: 100)

      ip = {192, 168, 1, 203}

      # Fill up to limit
      for _ <- 1..@test_config.per_ip_limit do
        conn = make_conn(%{}, remote_ip: ip, path: "/api/beacon")
        result = VisitorIntelligenceRateLimit.call(conn, opts)
        assert result == conn
      end

      # Next request should return JSON error
      conn = make_conn(%{}, remote_ip: ip, path: "/api/beacon")
      result = VisitorIntelligenceRateLimit.call(conn, opts)

      assert result.status == 429
      assert get_resp_header(result, "content-type") == ["application/json; charset=utf-8"]

      body = Jason.decode!(result.resp_body)
      assert body["error"] == "Rate limit exceeded"
      assert body["code"] == "RATE_LIMITED"
      assert result.halted == true
    end
  end

  describe "workspace extraction" do
    test "extracts workspace_id from params" do
      opts = Enum.to_list(@test_config)

      # Enable flags for specific workspace
      FeatureFlags.enable(:vi_enabled, percentage: 0, users: ["param_workspace"])
      FeatureFlags.enable(:vi_rate_limiting_enabled, percentage: 0, users: ["param_workspace"])

      conn = make_conn(%{"workspace_id" => "param_workspace"})
      result = VisitorIntelligenceRateLimit.call(conn, opts)

      # Should not be rate limited (workspace gets high limit)
      assert result == conn
    end

    test "extracts workspace_id from X-Workspace-Id header" do
      opts = Enum.to_list(@test_config)

      # Enable flags for specific workspace
      FeatureFlags.enable(:vi_enabled, percentage: 0, users: ["header_workspace"])
      FeatureFlags.enable(:vi_rate_limiting_enabled, percentage: 0, users: ["header_workspace"])

      conn =
        :post
        |> conn("/api/beacon")
        |> put_req_header("x-workspace-id", "header_workspace")
        |> put_remote_ip({192, 168, 1, 210})

      result = VisitorIntelligenceRateLimit.call(conn, opts)

      # Should not be rate limited (workspace gets high limit)
      assert result == conn
    end

    test "falls back to unknown when no workspace found" do
      opts = Enum.to_list(@test_config)

      # Enable flags globally but not for "unknown"
      FeatureFlags.enable(:vi_enabled, percentage: 100)
      FeatureFlags.enable(:vi_rate_limiting_enabled, percentage: 100)

      # No workspace_id in params or headers
      conn = make_conn(%{})
      result = VisitorIntelligenceRateLimit.call(conn, opts)

      # Should be allowed (unknown workspace gets strict IP limiting)
      assert result == conn
    end
  end

  # Helper functions

  defp make_conn(params \\ %{}, opts \\ []) do
    remote_ip = Keyword.get(opts, :remote_ip, {192, 168, 1, 1})
    path = Keyword.get(opts, :path, "/api/beacon")

    :post
    |> conn(path)
    |> put_remote_ip(remote_ip)
    |> put_req_header("content-type", "application/json")
    |> assign(:params, params)
    |> assign(:body_params, %{})
  end

  defp put_remote_ip(conn, ip) do
    %{conn | remote_ip: ip}
  end
end
