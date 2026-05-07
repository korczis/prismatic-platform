defmodule SparklineWeb.Api.V1.BillingControllerProductMappingTest do
  use SparklineWeb.ConnCase
  alias Sparkline.Billing.LedgerIntegration
  alias Sparkline.Billing.ProviderProductMapping

  @moduletag :billing

  setup do
    # Create test workspace with credits
    workspace = workspace_fixture()

    # Initialize credit balance for workspace
    LedgerIntegration.initialize_account!(workspace.id)

    # Seed test product mappings
    seed_test_mappings()

    %{workspace: workspace}
  end

  describe "process_dodo_webhook with database product mapping" do
    test "processes payment.succeeded with database mapping", %{conn: conn} do
      # Create product mapping in database
      {:ok, mapping} =
        ProviderProductMapping.upsert_mapping(%{
          provider: "dodo",
          environment: "test",
          external_product_id: "pdt_database_test",
          internal_package_id: "starter",
          credits: 10,
          price_cents: 1500,
          currency: "USD"
        })

      payment_id = "pay_#{Ecto.UUID.generate()}"

      webhook_payload = %{
        "type" => "payment.succeeded",
        "data" => %{
          "payment_id" => payment_id,
          "product_cart" => [%{"product_id" => "pdt_database_test"}],
          "customer_id" => "cus_test_123",
          "metadata" => %{
            "workspace_id" => workspace_fixture().id
          }
        }
      }

      # Generate valid signature
      raw_body = Jason.encode!(webhook_payload)
      timestamp = System.system_time(:second)
      secret = "test_webhook_secret"
      signature = generate_webhook_signature(raw_body, timestamp, secret)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> put_req_header("webhook-id", "msg_test")
        |> put_req_header("webhook-timestamp", "#{timestamp}")
        |> put_req_header("webhook-signature", signature)
        |> assign(:raw_body, raw_body)
        |> post("/api/v1/billing/webhooks/dodo", webhook_payload)

      assert json_response(conn, 200)
      response = json_response(conn, 200)

      # Should have added 10 credits from database mapping
      assert response["credits_added"] == 10
      assert response["status"] == "success"
    end

    test "returns 422 for unknown product_id", %{conn: conn} do
      payment_id = "pay_#{Ecto.UUID.generate()}"

      webhook_payload = %{
        "type" => "payment.succeeded",
        "data" => %{
          "payment_id" => payment_id,
          "product_cart" => [%{"product_id" => "pdt_unknown_product"}],
          "customer_id" => "cus_test_123"
        }
      }

      raw_body = Jason.encode!(webhook_payload)
      timestamp = System.system_time(:second)
      secret = "test_webhook_secret"
      signature = generate_webhook_signature(raw_body, timestamp, secret)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> put_req_header("webhook-id", "msg_test")
        |> put_req_header("webhook-timestamp", "#{timestamp}")
        |> put_req_header("webhook-signature", signature)
        |> assign(:raw_body, raw_body)
        |> post("/api/v1/billing/webhooks/dodo", webhook_payload)

      assert json_response(conn, 422)
      response = json_response(conn, 422)

      assert response["error"]["code"] == "invalid_product"
      assert response["error"]["message"] =~ "Unknown product_id"
    end

    test "uses workspace-specific mapping when available", %{conn: conn} do
      workspace = workspace_fixture()

      # Create global mapping
      {:ok, _global} =
        ProviderProductMapping.upsert_mapping(%{
          provider: "dodo",
          environment: "test",
          external_product_id: "pdt_workspace_test",
          internal_package_id: "starter",
          credits: 5,
          price_cents: 1000
        })

      # Create workspace-specific mapping with more credits
      {:ok, _workspace_mapping} =
        ProviderProductMapping.upsert_mapping(%{
          provider: "dodo",
          environment: "test",
          external_product_id: "pdt_workspace_test",
          internal_package_id: "starter",
          credits: 20,
          price_cents: 2000,
          workspace_id: workspace.id
        })

      payment_id = "pay_#{Ecto.UUID.generate()}"

      webhook_payload = %{
        "type" => "payment.succeeded",
        "data" => %{
          "payment_id" => payment_id,
          "product_cart" => [%{"product_id" => "pdt_workspace_test"}],
          "customer_id" => workspace.id,
          "metadata" => %{
            "workspace_id" => workspace.id
          }
        }
      }

      raw_body = Jason.encode!(webhook_payload)
      timestamp = System.system_time(:second)
      secret = "test_webhook_secret"
      signature = generate_webhook_signature(raw_body, timestamp, secret)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> put_req_header("webhook-id", "msg_test")
        |> put_req_header("webhook-timestamp", "#{timestamp}")
        |> put_req_header("webhook-signature", signature)
        |> assign(:raw_body, raw_body)
        |> post("/api/v1/billing/webhooks/dodo", webhook_payload)

      assert json_response(conn, 200)
      response = json_response(conn, 200)

      # Should use workspace-specific mapping (20 credits)
      assert response["credits_added"] == 20
    end

    test "respects disabled mappings", %{conn: conn} do
      # Create disabled mapping
      {:ok, _mapping} =
        ProviderProductMapping.upsert_mapping(%{
          provider: "dodo",
          environment: "test",
          external_product_id: "pdt_disabled",
          internal_package_id: "starter",
          credits: 10,
          price_cents: 1500,
          enabled: false
        })

      payment_id = "pay_#{Ecto.UUID.generate()}"

      webhook_payload = %{
        "type" => "payment.succeeded",
        "data" => %{
          "payment_id" => payment_id,
          "product_cart" => [%{"product_id" => "pdt_disabled"}],
          "customer_id" => "cus_test_123"
        }
      }

      raw_body = Jason.encode!(webhook_payload)
      timestamp = System.system_time(:second)
      secret = "test_webhook_secret"
      signature = generate_webhook_signature(raw_body, timestamp, secret)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> put_req_header("webhook-id", "msg_test")
        |> put_req_header("webhook-timestamp", "#{timestamp}")
        |> put_req_header("webhook-signature", signature)
        |> assign(:raw_body, raw_body)
        |> post("/api/v1/billing/webhooks/dodo", webhook_payload)

      # Should return 422 since the mapping is disabled
      assert json_response(conn, 422)
      response = json_response(conn, 422)
      assert response["error"]["code"] == "invalid_product"
    end

    test "uses highest priority mapping when multiple exist", %{conn: conn} do
      # Create low priority mapping
      {:ok, _low} =
        ProviderProductMapping.upsert_mapping(%{
          provider: "dodo",
          environment: "test",
          external_product_id: "pdt_priority",
          internal_package_id: "starter",
          credits: 5,
          price_cents: 500,
          priority: 50
        })

      # Create high priority mapping
      {:ok, _high} =
        ProviderProductMapping.upsert_mapping(%{
          provider: "dodo",
          environment: "test",
          external_product_id: "pdt_priority",
          internal_package_id: "pro",
          credits: 30,
          price_cents: 3000,
          priority: 200
        })

      payment_id = "pay_#{Ecto.UUID.generate()}"
      workspace = workspace_fixture()

      webhook_payload = %{
        "type" => "payment.succeeded",
        "data" => %{
          "payment_id" => payment_id,
          "product_cart" => [%{"product_id" => "pdt_priority"}],
          "metadata" => %{
            "workspace_id" => workspace.id
          }
        }
      }

      raw_body = Jason.encode!(webhook_payload)
      timestamp = System.system_time(:second)
      secret = "test_webhook_secret"
      signature = generate_webhook_signature(raw_body, timestamp, secret)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> put_req_header("webhook-id", "msg_test")
        |> put_req_header("webhook-timestamp", "#{timestamp}")
        |> put_req_header("webhook-signature", signature)
        |> assign(:raw_body, raw_body)
        |> post("/api/v1/billing/webhooks/dodo", webhook_payload)

      assert json_response(conn, 200)
      response = json_response(conn, 200)

      # Should use high priority mapping (30 credits)
      assert response["credits_added"] == 30
    end
  end

  describe "backward compatibility" do
    test "falls back to hardcoded mappings if database empty", %{conn: conn} do
      # Clear all database mappings
      Sparkline.Repo.delete_all(ProviderProductMapping)

      payment_id = "pay_#{Ecto.UUID.generate()}"
      workspace = workspace_fixture()

      # Use the known hardcoded test product ID
      webhook_payload = %{
        "type" => "payment.succeeded",
        "data" => %{
          "payment_id" => payment_id,
          # Hardcoded starter
          "product_cart" => [%{"product_id" => "pdt_0NVgfw3xekACXtEBDfnWf"}],
          "metadata" => %{
            "workspace_id" => workspace.id
          }
        }
      }

      raw_body = Jason.encode!(webhook_payload)
      timestamp = System.system_time(:second)
      secret = "test_webhook_secret"
      signature = generate_webhook_signature(raw_body, timestamp, secret)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> put_req_header("webhook-id", "msg_test")
        |> put_req_header("webhook-timestamp", "#{timestamp}")
        |> put_req_header("webhook-signature", signature)
        |> assign(:raw_body, raw_body)
        |> post("/api/v1/billing/webhooks/dodo", webhook_payload)

      assert json_response(conn, 200)
      response = json_response(conn, 200)

      # Should fall back to hardcoded 6 credits for starter
      assert response["credits_added"] == 6
    end
  end

  # Helper functions

  defp seed_test_mappings do
    mappings = [
      %{
        provider: "dodo",
        environment: "test",
        external_product_id: "pdt_test_starter",
        internal_package_id: "starter",
        credits: 6,
        price_cents: 1000
      },
      %{
        provider: "dodo",
        environment: "test",
        external_product_id: "pdt_test_pro",
        internal_package_id: "pro",
        credits: 25,
        price_cents: 3000
      }
    ]

    Enum.each(mappings, &ProviderProductMapping.upsert_mapping/1)
  end

  defp generate_webhook_signature(payload, timestamp, secret) do
    # Simplified signature for testing
    # Real implementation would use the Dodo webhook verification module
    signed_content = "#{timestamp}.#{payload}"

    signature =
      :crypto.mac(:hmac, :sha256, secret, signed_content)
      |> Base.encode16(case: :lower)

    "v1=#{signature}"
  end

  defp workspace_fixture(attrs \\ %{}) do
    {:ok, workspace} =
      attrs
      |> Enum.into(%{
        name: "Test Workspace #{System.unique_integer()}",
        slug: "test-#{System.unique_integer([:positive])}",
        settings: %{}
      })
      |> Sparkline.Workspace.create_workspace()

    workspace
  end
end
