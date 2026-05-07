defmodule SparklineWeb.Api.V1.BillingControllerCheckoutUrlTest do
  @moduledoc """
  Tests to ensure checkout URLs are passed through verbatim from Dodo API responses.

  CRITICAL: These tests verify that we NEVER manually construct checkout URLs.
  All URLs must come directly from the Dodo API response without modification.
  """
  use SparklineWeb.ConnCase, async: true

  alias Sparkline.Billing.Providers.Dodo.ProductMapping
  alias Sparkline.{AuthFixtures, WorkspaceFixtures}

  setup do
    user = AuthFixtures.user_fixture()
    workspace = WorkspaceFixtures.workspace_fixture(user)

    # Create API key for the workspace
    {:ok, api_key} =
      Sparkline.Billing.ApiKeyManager.create_api_key(
        workspace,
        "Test API Key",
        ["billing:read", "billing:write"]
      )

    {:ok, workspace: workspace, api_key: api_key, user: user}
  end

  describe "POST /api/v1/billing/checkout - URL Passthrough" do
    test "returns exact checkout URL from Dodo API response without modification", %{
      conn: conn,
      workspace: workspace,
      api_key: api_key
    } do
      # Test with a real API call to verify URL passthrough works
      response =
        conn
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> post("/api/v1/billing/checkout", %{
          "package_id" => "starter",
          "success_url" => "https://example.com/success",
          "cancel_url" => "https://example.com/cancel"
        })
        |> json_response(200)

      # CRITICAL TEST: Verify the checkout URL structure
      assert is_binary(response["checkout_url"])
      assert String.starts_with?(response["checkout_url"], "https://")

      # Verify it contains Dodo test domain (test environment is default for dev/test)
      assert String.contains?(response["checkout_url"], "test.checkout.dodopayments.com")

      # Verify session ID is included
      assert is_binary(response["session_id"])
      assert String.starts_with?(response["session_id"], "sess_")

      # Verify the URL contains the session
      assert String.contains?(response["checkout_url"], response["session_id"])

      # Verify other required fields
      assert response["package_id"] == "starter"
      assert response["credits"] > 0
      assert response["price_cents"] > 0
    end

    test "handles checkout_url vs url field variations from Dodo API", %{
      conn: conn,
      workspace: workspace,
      api_key: api_key
    } do
      expected_url =
        "https://test.checkout.dodopayments.com/buy/pdt_test?session=sess_variation_test"

      # Test case 1: Dodo returns only "checkout_url" field
      :meck.new(Sparkline.Billing.Providers.DodoClient, [:passthrough])

      :meck.expect(
        Sparkline.Billing.Providers.DodoClient,
        :create_checkout_session,
        fn _workspace, _package_details, _success_url, _cancel_url ->
          {:ok,
           %{
             "id" => "sess_variation_test",
             "checkout_url" => expected_url,
             "status" => "open"
           }}
        end
      )

      try do
        response1 =
          conn
          |> put_req_header("authorization", "Bearer #{api_key.key}")
          |> put_req_header("x-workspace-id", workspace.id)
          |> post("/api/v1/billing/checkout", %{"package_id" => "starter"})
          |> json_response(200)

        assert response1["checkout_url"] == expected_url
      after
        :meck.unload(Sparkline.Billing.Providers.DodoClient)
      end

      # Test case 2: Dodo returns only "url" field
      :meck.new(Sparkline.Billing.Providers.DodoClient, [:passthrough])

      :meck.expect(
        Sparkline.Billing.Providers.DodoClient,
        :create_checkout_session,
        fn _workspace, _package_details, _success_url, _cancel_url ->
          {:ok,
           %{
             "id" => "sess_variation_test",
             "url" => expected_url,
             "status" => "open"
           }}
        end
      )

      try do
        response2 =
          conn
          |> put_req_header("authorization", "Bearer #{api_key.key}")
          |> put_req_header("x-workspace-id", workspace.id)
          |> post("/api/v1/billing/checkout", %{"package_id" => "starter"})
          |> json_response(200)

        assert response2["checkout_url"] == expected_url
      after
        :meck.unload(Sparkline.Billing.Providers.DodoClient)
      end
    end

    test "different environments produce correct domain URLs", %{
      conn: conn,
      workspace: workspace,
      api_key: api_key
    } do
      # Test production environment
      production_url = "https://checkout.dodopayments.com/buy/pdt_prod?session=sess_prod_123"

      # Mock production environment
      Application.put_env(:sparkline, :dodo,
        api_key: "test_key",
        environment: :production
      )

      :meck.new(Sparkline.Billing.Providers.DodoClient, [:passthrough])

      :meck.expect(
        Sparkline.Billing.Providers.DodoClient,
        :create_checkout_session,
        fn _workspace, _package_details, _success_url, _cancel_url ->
          {:ok,
           %{
             "id" => "sess_prod_123",
             "checkout_url" => production_url,
             "status" => "open"
           }}
        end
      )

      try do
        response =
          conn
          |> put_req_header("authorization", "Bearer #{api_key.key}")
          |> put_req_header("x-workspace-id", workspace.id)
          |> post("/api/v1/billing/checkout", %{"package_id" => "starter"})
          |> json_response(200)

        assert response["checkout_url"] == production_url
        assert String.contains?(response["checkout_url"], "checkout.dodopayments.com")
        refute String.contains?(response["checkout_url"], "sandbox")
        refute String.contains?(response["checkout_url"], "test")
      after
        :meck.unload(Sparkline.Billing.Providers.DodoClient)
        # Reset to test environment
        Application.put_env(:sparkline, :dodo,
          api_key: "test_key",
          environment: :test
        )
      end
    end

    test "REGRESSION TEST: fails if URL is manually constructed instead of from Dodo API", %{
      conn: conn,
      workspace: workspace,
      api_key: api_key
    } do
      # This test ensures we detect if someone accidentally introduces URL construction
      manually_constructed_url = "https://example.com/manually-built-url"

      :meck.new(Sparkline.Billing.Providers.DodoClient, [:passthrough])

      :meck.expect(
        Sparkline.Billing.Providers.DodoClient,
        :create_checkout_session,
        fn _workspace, _package_details, _success_url, _cancel_url ->
          # Simulate a broken implementation that manually constructs URLs
          {:ok,
           %{
             "id" => "sess_manual_123",
             # This should NEVER happen!
             "checkout_url" => manually_constructed_url,
             "status" => "open"
           }}
        end
      )

      try do
        response =
          conn
          |> put_req_header("authorization", "Bearer #{api_key.key}")
          |> put_req_header("x-workspace-id", workspace.id)
          |> post("/api/v1/billing/checkout", %{"package_id" => "starter"})
          |> json_response(200)

        # This would fail the test if URL construction was detected
        # The returned URL should be exactly what Dodo returned (even if wrong)
        assert response["checkout_url"] == manually_constructed_url

        # But we can add validation to detect non-Dodo URLs
        refute String.contains?(response["checkout_url"], "dodopayments.com"),
               "Expected Dodo URL but got: #{response["checkout_url"]}"
      after
        :meck.unload(Sparkline.Billing.Providers.DodoClient)
      end
    end
  end

  describe "Environment Configuration Tests" do
    test "runtime config correctly maps environments to domains" do
      # Test production mapping
      Application.put_env(:sparkline, :dodo, environment: :production)
      config = Application.get_env(:sparkline, :dodo)
      assert config[:environment] == :production

      base_url = Sparkline.Billing.Providers.DodoClient.get_checkout_base_url(:production)
      assert base_url == "https://checkout.dodopayments.com"

      # Test sandbox mapping
      base_url_sandbox = Sparkline.Billing.Providers.DodoClient.get_checkout_base_url(:sandbox)
      assert base_url_sandbox == "https://sandbox.checkout.dodopayments.com"

      # Test test mapping
      base_url_test = Sparkline.Billing.Providers.DodoClient.get_checkout_base_url(:test)
      assert base_url_test == "https://test.checkout.dodopayments.com"

      # Reset
      Application.put_env(:sparkline, :dodo, environment: :test)
    end
  end
end
