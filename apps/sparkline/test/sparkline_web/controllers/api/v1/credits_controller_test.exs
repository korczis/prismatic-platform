defmodule SparklineWeb.Api.V1.CreditsControllerTest do
  use SparklineWeb.ConnCase
  import Sparkline.AuthFixtures
  import Sparkline.WorkspaceFixtures

  alias Sparkline.Billing.LedgerIntegration

  setup %{conn: conn} do
    user = user_fixture()
    workspace = workspace_fixture(user)

    # Create workspace membership so LoadWorkspace can find it
    {:ok, _membership} =
      Sparkline.Workspace.create_membership(workspace, user, "owner")

    # Create a JWT token for authentication using Guardian
    {:ok, access_token, _refresh_token} = Sparkline.Auth.Guardian.generate_tokens(user)

    conn =
      conn
      |> put_req_header("authorization", "Bearer #{access_token}")
      |> put_req_header("x-workspace-id", workspace.id)
      |> put_req_header("content-type", "application/json")

    {:ok, conn: conn, user: user, workspace: workspace}
  end

  describe "GET /api/v1/credits/packages" do
    test "returns available credit packages", %{conn: conn} do
      conn = get(conn, "/api/v1/credits/packages")

      assert json = json_response(conn, 200)
      assert data = json["data"]
      assert packages = data["packages"]
      assert is_list(packages)

      # Should have starter and pro packages
      package_ids = Enum.map(packages, & &1["id"])
      assert "starter" in package_ids
      assert "pro" in package_ids

      starter = Enum.find(packages, &(&1["id"] == "starter"))
      assert starter["name"] == "Starter Package"
      # Basic plan has 6 credits
      assert starter["credits"] == 6
      # Basic plan is 1000 cents ($10)
      assert starter["price_cents"] == 1000
    end
  end

  describe "POST /api/v1/credits/purchase" do
    test "creates checkout session for valid package", %{conn: conn} do
      conn =
        post(conn, "/api/v1/credits/purchase", %{
          "package" => "starter",
          "success_url" => "https://example.com/success",
          "cancel_url" => "https://example.com/cancel"
        })

      assert json = json_response(conn, 200)
      assert data = json["data"]
      assert data["checkout_url"]
      assert data["session_id"]
      assert data["package_id"] == "starter"
      assert data["expires_at"]
    end

    test "returns error for invalid package", %{conn: conn} do
      conn =
        post(conn, "/api/v1/credits/purchase", %{
          "package" => "invalid_package"
        })

      assert json = json_response(conn, 400)
      assert json["error"]["code"] == "invalid_package"
      assert json["error"]["details"]["available_packages"] == ["starter", "pro"]
    end

    test "returns error when package not specified", %{conn: conn} do
      conn = post(conn, "/api/v1/credits/purchase", %{})

      assert json = json_response(conn, 400)
      assert json["error"]["code"] == "invalid_package"
      assert json["error"]["message"] == "Package must be specified"
    end
  end

  describe "GET /api/v1/credits/balance" do
    test "returns current credit balance", %{conn: conn, workspace: workspace} do
      # Add some credits first
      {:ok, _} =
        LedgerIntegration.credit_purchase!(
          workspace.id,
          :basic,
          "test_payment_#{System.unique_integer()}",
          provider: "test"
        )

      conn = get(conn, "/api/v1/credits/balance")

      assert json = json_response(conn, 200)
      assert data = json["data"]
      assert data["balance"] >= 0
      assert data["workspace_id"] == workspace.id
      # Last transaction may or may not be present
      assert Map.has_key?(data, "last_transaction")
    end
  end

  # Webhook tests don't use authentication setup
  describe "POST /api/v1/credits/webhooks/credits" do
    @tag :skip_setup
    test "processes successful payment webhook" do
      user = user_fixture()
      workspace = workspace_fixture(user)

      conn =
        build_conn()
        |> put_req_header("content-type", "application/json")

      payment_id = "test_payment_#{System.unique_integer()}"

      conn =
        post(conn, "/api/v1/credits/webhooks/credits", %{
          "event" => "checkout.session.completed",
          "data" => %{
            "workspace_id" => workspace.id,
            "plan_id" => "starter",
            "payment_id" => payment_id,
            "amount" => 10.0
          }
        })

      assert json = json_response(conn, 200)
      assert data = json["data"]
      assert data["status"] == "processed"
      assert data["message"] == "Credits applied successfully"
      # Basic/starter plan has 6 credits
      assert data["credits_added"] == 6
    end

    test "handles idempotent webhook calls" do
      user = user_fixture()
      workspace = workspace_fixture(user)

      conn =
        build_conn()
        |> put_req_header("content-type", "application/json")

      payment_id = "test_payment_#{System.unique_integer()}"

      # First call
      conn1 =
        post(conn, "/api/v1/credits/webhooks/credits", %{
          "event" => "checkout.session.completed",
          "data" => %{
            "workspace_id" => workspace.id,
            "plan_id" => "starter",
            "payment_id" => payment_id,
            "amount" => 10.0
          }
        })

      assert json1 = json_response(conn1, 200)
      assert data1 = json1["data"]
      assert data1["status"] == "processed"

      # Second call with same payment_id (should be idempotent)
      conn2 =
        post(build_conn(), "/api/v1/credits/webhooks/credits", %{
          "event" => "checkout.session.completed",
          "data" => %{
            "workspace_id" => workspace.id,
            "plan_id" => "starter",
            "payment_id" => payment_id,
            "amount" => 10.0
          }
        })

      assert json2 = json_response(conn2, 200)
      assert data2 = json2["data"]
      assert data2["status"] == "processed"
      assert data2["message"] =~ "idempotent"
    end

    test "returns error for invalid webhook payload" do
      conn =
        build_conn()
        |> put_req_header("content-type", "application/json")

      conn =
        post(conn, "/api/v1/credits/webhooks/credits", %{
          "invalid" => "payload"
        })

      assert json = json_response(conn, 400)
      assert json["error"]["code"] == "webhook_error"
    end
  end
end
