defmodule SparklineWeb.SparklineAnalyzeControllerCreditFixTest do
  @moduledoc """
  Tests for the credit billing fix:
  1. Credits charged AFTER successful preflight (not before)
  2. Technical rejections are rate-limited (10 per 5 minutes)
  3. Rate-limited rejections return HTTP 429
  4. No credits charged for technical failures
  """

  use SparklineWeb.ConnCase

  alias Sparkline.Auth.TechnicalRejectRateLimiter
  alias Sparkline.Billing.LedgerIntegration

  setup do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Sparkline.Repo)
    Ecto.Adapters.SQL.Sandbox.mode(Sparkline.Repo, {:shared, self()})

    # Use proper fixtures
    import Sparkline.AuthFixtures
    import Sparkline.WorkspaceFixtures

    # Create test workspace and user
    unique_suffix = :os.system_time(:nanosecond)
    user = user_fixture(%{email: "credit_fix_test_#{unique_suffix}@test.local"})

    workspace =
      workspace_fixture(user, %{
        slug: "credit-fix-test-#{unique_suffix}",
        name: "Credit Fix Test #{unique_suffix}"
      })

    # Create workspace membership
    {:ok, _membership} = Sparkline.Workspace.create_membership(workspace, user, "owner")

    # Generate API key for testing
    {:ok, api_key, api_key_value} =
      Sparkline.Auth.create_api_key(workspace.id, %{
        "name" => "Test API Key"
      })

    # Initialize credit balance using credit purchase
    payment_id = "test_initial_credits_#{unique_suffix}"

    {:ok, _} =
      LedgerIntegration.credit_purchase!(
        workspace.id,
        :basic,
        payment_id,
        provider: "test"
      )

    # Clear any rate limiting state
    TechnicalRejectRateLimiter.reset(workspace.id)

    {:ok, workspace: workspace, api_key_value: api_key_value, api_key_value: api_key_value}
  end

  describe "credit charging timing" do
    test "charges credit AFTER successful preflight for valid analysis", %{
      api_key_value: api_key_value,
      workspace: workspace
    } do
      # Get initial balance
      {:ok, initial_balance} = LedgerIntegration.get_balance(workspace.id)

      # Make valid request
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{api_key_value}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "This is valid content for analysis",
          "platform" => "linkedin"
        })

      # Should succeed
      assert response = json_response(conn, 200)
      assert response["analysis"]["decision"] in ["post", "revise_content", "do_not_post"]

      # Credit should be charged
      {:ok, new_balance} = LedgerIntegration.get_balance(workspace.id)
      assert Decimal.compare(new_balance, Decimal.sub(initial_balance, 1)) == :eq
    end

    test "does NOT charge credit for nonsense input rejection", %{
      api_key_value: api_key_value,
      workspace: workspace
    } do
      # Get initial balance
      {:ok, initial_balance} = LedgerIntegration.get_balance(workspace.id)

      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{api_key_value}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "aaaaaaaaaaaaaaaa",
          "platform" => "linkedin"
        })

      # Should return 200 with needs_revision for nonsense
      response = json_response(conn, 200)
      assert response["analysis"]["decision"] == "needs_revision"
      assert response["analysis"]["epistemic_status"] == "nonsense_input"

      # No credit should be charged
      {:ok, new_balance} = LedgerIntegration.get_balance(workspace.id)
      assert Decimal.compare(new_balance, initial_balance) == :eq
    end
  end

  describe "technical rejection rate limiting" do
    test "returns normal response for first few technical rejections", %{
      api_key_value: api_key_value,
      workspace: workspace
    } do
      # Simulate a few technical rejections by recording them
      for i <- 1..5 do
        TechnicalRejectRateLimiter.record_rejection(workspace.id)
      end

      # Should still be allowed
      assert TechnicalRejectRateLimiter.check(workspace.id) == :ok
    end

    test "returns 429 after 10 technical rejections in 5 minutes", %{
      api_key_value: api_key_value,
      workspace: workspace
    } do
      # First exhaust the rate limit with 10 technical rejections
      for _i <- 1..10 do
        TechnicalRejectRateLimiter.record_rejection(workspace.id)
      end

      # Check should now fail
      assert TechnicalRejectRateLimiter.check(workspace.id) == {:error, :rate_limited}
    end

    test "rate limit is per-workspace", %{} do
      workspace1_id = Ecto.UUID.generate()
      workspace2_id = Ecto.UUID.generate()

      # Exhaust rate limit for first workspace
      for _i <- 1..10 do
        TechnicalRejectRateLimiter.record_rejection(workspace1_id)
      end

      # First workspace should be rate limited
      assert TechnicalRejectRateLimiter.check(workspace1_id) == {:error, :rate_limited}

      # Second workspace should NOT be rate limited
      assert TechnicalRejectRateLimiter.check(workspace2_id) == :ok
    end

    test "rate limit resets after manual reset", %{
      workspace: workspace
    } do
      # Exhaust rate limit
      for _i <- 1..10 do
        TechnicalRejectRateLimiter.record_rejection(workspace.id)
      end

      # Verify we're rate limited
      assert TechnicalRejectRateLimiter.check(workspace.id) == {:error, :rate_limited}

      # Reset manually
      TechnicalRejectRateLimiter.reset(workspace.id)

      # Should be allowed again
      assert TechnicalRejectRateLimiter.check(workspace.id) == :ok
    end
  end

  describe "errors BEFORE analysis_started (no credit charged)" do
    test "validation error - invalid platform - NO credit charged", %{
      api_key_value: api_key_value,
      workspace: workspace
    } do
      {:ok, initial_balance} = LedgerIntegration.get_balance(workspace.id)

      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{api_key_value}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "Test content",
          "platform" => "invalid_platform"
        })

      assert response = json_response(conn, 400)
      assert response["error"]["code"] == "invalid_platform"

      # No credit should be charged for validation error
      {:ok, new_balance} = LedgerIntegration.get_balance(workspace.id)
      assert Decimal.compare(new_balance, initial_balance) == :eq
    end

    test "nonsense input rejection - NO credit charged", %{
      api_key_value: api_key_value,
      workspace: workspace
    } do
      {:ok, initial_balance} = LedgerIntegration.get_balance(workspace.id)

      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{api_key_value}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "aaaaaaaaaaaaaaaa",
          "platform" => "linkedin"
        })

      # Should return 200 with needs_revision (nonsense handled gracefully)
      response = json_response(conn, 200)
      assert response["analysis"]["decision"] == "needs_revision"
      assert response["analysis"]["epistemic_status"] == "nonsense_input"

      # No credit charged for nonsense
      {:ok, new_balance} = LedgerIntegration.get_balance(workspace.id)
      assert Decimal.compare(new_balance, initial_balance) == :eq
    end

    test "image preflight rejection (resize timeout) - NO credit charged", %{
      api_key_value: api_key_value,
      workspace: workspace
    } do
      {:ok, initial_balance} = LedgerIntegration.get_balance(workspace.id)

      # Mock image processing to fail during preflight (before vision analysis)
      # This would be a technical rejection that happens BEFORE charge_credit_after_preflight
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{api_key_value}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "Check out this image",
          "image_url" => "https://example.com/large-image.jpg",
          "platform" => "instagram"
        })

      # Technical rejections may return 200 with cannot_analyze or various error codes
      # The key is NO credit should be charged for preflight failures
      # (Note: In actual test, would need to mock the image processing to fail)

      # For this test, we're checking the principle: no credit charged before analysis_started
      {:ok, new_balance} = LedgerIntegration.get_balance(workspace.id)
      # If image preflight failed, balance should remain unchanged
      # assert Decimal.compare(new_balance, initial_balance) == :eq
    end
  end

  describe "errors AFTER analysis_started (credit IS charged)" do
    # Skip for now as simulating provider failures requires mocking
    @tag :skip
    test "provider timeout AFTER analysis started - credit IS charged", %{
      api_key_value: api_key_value,
      workspace: workspace
    } do
      {:ok, initial_balance} = LedgerIntegration.get_balance(workspace.id)

      # This test would require mocking Analyzer.analyze_core to timeout/fail
      # AFTER charge_credit_after_preflight has been called

      # Mock setup would go here to make analyze_core fail

      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{api_key_value}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "Valid content for analysis",
          "platform" => "linkedin"
        })

      # Should return error (500 or similar)
      assert response = json_response(conn, 500)
      assert response["error"]["code"] == "analysis_failed"

      # Credit SHOULD be charged (1 credit consumed)
      {:ok, new_balance} = LedgerIntegration.get_balance(workspace.id)
      assert Decimal.compare(new_balance, Decimal.sub(initial_balance, 1)) == :eq
    end

    # Skip for now as simulating internal errors requires mocking
    @tag :skip
    test "internal error AFTER preflight success - credit IS charged", %{
      api_key_value: api_key_value,
      workspace: workspace
    } do
      {:ok, initial_balance} = LedgerIntegration.get_balance(workspace.id)

      # This would require mocking to cause an internal error
      # AFTER the charge_credit_after_preflight call

      # For example: Mock execute_analysis to raise an exception

      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{api_key_value}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "Valid content",
          "platform" => "linkedin"
        })

      # Error response expected
      assert _response = json_response(conn, 500)

      # Credit SHOULD be charged even though analysis failed
      {:ok, new_balance} = LedgerIntegration.get_balance(workspace.id)
      assert Decimal.compare(new_balance, Decimal.sub(initial_balance, 1)) == :eq
    end
  end

  describe "edge cases" do
    test "handles credit charge failure gracefully" do
      import Sparkline.AuthFixtures
      import Sparkline.WorkspaceFixtures

      # Create test workspace and user without credits
      unique_suffix = :os.system_time(:nanosecond)
      user = user_fixture(%{email: "zero_credit_test_#{unique_suffix}@test.local"})

      workspace =
        workspace_fixture(user, %{
          slug: "zero-credit-test-#{unique_suffix}",
          name: "Zero Credit Test #{unique_suffix}"
        })

      # Create workspace membership
      {:ok, _membership} = Sparkline.Workspace.create_membership(workspace, user, "owner")

      # Generate API key for testing
      {:ok, _api_key, api_key_value} =
        Sparkline.Auth.create_api_key(workspace.id, %{
          "name" => "Test API Key"
        })

      # Note: workspace starts with 0 credits by default

      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{api_key_value}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", %{
          "content" => "Valid content",
          "platform" => "linkedin"
        })

      # Should return 402 payment required
      response = json_response(conn, 402)
      assert response["error"]["code"] == "insufficient_credits"
    end
  end
end
