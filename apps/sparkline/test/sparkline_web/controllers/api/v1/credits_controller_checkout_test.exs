defmodule SparklineWeb.Api.V1.CreditsControllerCheckoutTest do
  use SparklineWeb.ConnCase
  import Sparkline.CanonicalFixtures

  alias Sparkline.Billing.Providers.Dodo.ProductMapping

  describe "POST /api/v1/credits/purchase - Checkout Flow" do
    setup do
      # Use the correct function from CanonicalFixtures
      api_key = create_api_key_with_workspace()
      # Get the workspace from the api_key's workspace_id
      workspace = Sparkline.Repo.get!(Sparkline.Workspace.Workspace, api_key.workspace_id)

      %{workspace: workspace, api_key: api_key}
    end

    test "creates checkout session for starter package", %{api_key: api_key} do
      # Debug: Check the api_key structure
      IO.inspect(api_key, label: "API Key")
      IO.inspect(Map.get(api_key, :key), label: "API Key.key")

      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/credits/purchase", %{"package_id" => "starter"})

      assert json_response(conn, 200)
      response = json_response(conn, 200)

      # Verify response structure
      assert response["checkout_url"]
      assert response["session_id"]
      assert response["product_id"] == "pdt_0NVgfw3xekACXtEBDfnWf"
      assert response["package_id"] == "starter"
      assert response["credits"] == 6
      assert response["price_cents"] == 1000

      # Verify checkout URL format
      assert String.contains?(response["checkout_url"], "test.checkout.dodopayments.com")
      assert String.contains?(response["checkout_url"], "/buy/pdt_0NVgfw3xekACXtEBDfnWf")
      assert String.contains?(response["checkout_url"], "session=sess_")
      refute String.contains?(response["checkout_url"], "checkout.dodo.com")
    end

    test "creates checkout session for pro package", %{api_key: api_key} do
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/credits/purchase", %{"package_id" => "pro"})

      assert json_response(conn, 200)
      response = json_response(conn, 200)

      # Verify response structure
      assert response["checkout_url"]
      assert response["session_id"]
      assert response["product_id"] == "pdt_0NW0UkePdYk623AZeRwpZ"
      assert response["package_id"] == "pro"
      assert response["credits"] == 25
      assert response["price_cents"] == 3000

      # Verify checkout URL format
      assert String.contains?(response["checkout_url"], "test.checkout.dodopayments.com")
      assert String.contains?(response["checkout_url"], "/buy/pdt_0NW0UkePdYk623AZeRwpZ")
      assert String.contains?(response["checkout_url"], "session=sess_")
    end

    test "returns error for invalid package_id", %{api_key: api_key} do
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/credits/purchase", %{"package_id" => "invalid"})

      assert json_response(conn, 400)
      response = json_response(conn, 400)

      assert response["error"]["code"] == "invalid_package"
      assert response["error"]["message"] == "Invalid package identifier"
      assert response["error"]["details"]["available_packages"] == ["starter", "pro"]
      assert response["error"]["details"]["requested_package"] == "invalid"
    end

    test "backward compatibility: accepts 'package' parameter", %{api_key: api_key} do
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/credits/purchase", %{"package" => "starter"})

      assert json_response(conn, 200)
      response = json_response(conn, 200)

      # Should work the same as package_id
      assert response["product_id"] == "pdt_0NVgfw3xekACXtEBDfnWf"
      assert response["package_id"] == "starter"
    end

    test "returns error when package_id is missing", %{api_key: api_key} do
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/credits/purchase", %{})

      assert json_response(conn, 400)
      response = json_response(conn, 400)

      assert response["error"]["code"] == "invalid_package"
      assert response["error"]["message"] == "Package must be specified"
      assert response["error"]["details"]["parameter_name"] == "package_id"
    end

    test "accepts custom success and cancel URLs", %{api_key: api_key} do
      custom_success = "https://example.com/success"
      custom_cancel = "https://example.com/cancel"

      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/credits/purchase", %{
          "package_id" => "starter",
          "success_url" => custom_success,
          "cancel_url" => custom_cancel
        })

      assert json_response(conn, 200)
      response = json_response(conn, 200)

      # The checkout URL should be created (success/cancel URLs are handled by provider)
      assert response["checkout_url"]
      assert response["session_id"]
    end

    test "requires authentication", %{} do
      conn =
        build_conn()
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/credits/purchase", %{"package_id" => "starter"})

      assert json_response(conn, 401)
    end
  end

  describe "ProductMapping validation" do
    test "product mapping returns correct details for starter" do
      details = ProductMapping.get_package_details("starter")

      assert details.product_id == "pdt_0NVgfw3xekACXtEBDfnWf"
      assert details.credits == 6
      assert Decimal.eq?(details.price, Decimal.new("10.00"))
      assert details.name == "Starter Package"
      assert details.currency == "USD"
    end

    test "product mapping returns correct details for pro" do
      details = ProductMapping.get_package_details("pro")

      assert details.product_id == "pdt_0NW0UkePdYk623AZeRwpZ"
      assert details.credits == 25
      assert Decimal.eq?(details.price, Decimal.new("30.00"))
      assert details.name == "Pro Package"
      assert details.currency == "USD"
    end

    test "product mapping returns nil for invalid package" do
      assert ProductMapping.get_package_details("invalid") == nil
    end
  end
end
