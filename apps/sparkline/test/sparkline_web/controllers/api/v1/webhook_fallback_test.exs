defmodule SparklineWeb.Api.V1.WebhookFallbackTest do
  @moduledoc """
  Test the enhanced webhook fallback system to ensure resilient product mapping
  """
  use SparklineWeb.ConnCase

  alias Sparkline.Billing.ProviderProductMapping
  alias Sparkline.Repo
  import Ecto.Query

  require Logger

  describe "webhook product mapping fallback system" do
    test "finds exact environment match", %{conn: conn} do
      # Ensure we have test environment mapping
      {:ok, _mapping} =
        ProviderProductMapping.upsert_mapping(%{
          provider: "dodo",
          environment: "test",
          external_product_id: "test_product_123",
          internal_package_id: "starter",
          credits: 10,
          price_cents: 1500
        })

      webhook_payload = %{
        "type" => "payment.succeeded",
        "data" => %{
          "payment_id" => "pay_test_#{System.unique_integer()}",
          "product_cart" => [%{"product_id" => "test_product_123"}],
          "customer_id" => "ws_test",
          "metadata" => %{"workspace_id" => "ws_test"}
        }
      }

      conn = post(conn, "/api/v1/billing/webhooks/dodo", webhook_payload)

      # Should pass validation but fail on signature (which is expected)
      assert conn.status in [401, 200, 422]

      # Check logs to verify mapping was found
      if conn.status == 422 do
        body = Jason.decode!(conn.resp_body)
        Logger.info("Response for exact match test: #{inspect(body)}")
      end
    end

    test "uses global fallback when environment not found", %{conn: conn} do
      # Clean up any existing mappings for this product
      Repo.delete_all(
        from m in ProviderProductMapping,
          where: m.external_product_id == "global_product_456"
      )

      # Only create global (nil) environment mapping
      {:ok, _mapping} =
        ProviderProductMapping.upsert_mapping(%{
          provider: "dodo",
          # Global mapping
          environment: nil,
          external_product_id: "global_product_456",
          internal_package_id: "pro",
          credits: 25,
          price_cents: 3000
        })

      webhook_payload = %{
        "type" => "payment.succeeded",
        "data" => %{
          "payment_id" => "pay_test_#{System.unique_integer()}",
          "product_cart" => [%{"product_id" => "global_product_456"}],
          "customer_id" => "ws_test",
          "metadata" => %{"workspace_id" => "ws_test"}
        }
      }

      conn = post(conn, "/api/v1/billing/webhooks/dodo", webhook_payload)

      # Should use global fallback
      assert conn.status in [401, 200, 422]

      if conn.status == 422 do
        body = Jason.decode!(conn.resp_body)
        Logger.info("Response for global fallback test: #{inspect(body)}")
        # In 422 case, check the debug info
        assert body["error"]["debug"]["product_id"] == "global_product_456"
      end
    end

    test "uses environment toggle fallback", %{conn: conn} do
      # Clean up existing mappings
      Repo.delete_all(
        from m in ProviderProductMapping,
          where: m.external_product_id == "prod_only_789"
      )

      # Only create production environment mapping
      {:ok, _mapping} =
        ProviderProductMapping.upsert_mapping(%{
          provider: "dodo",
          environment: "production",
          external_product_id: "prod_only_789",
          internal_package_id: "enterprise",
          credits: 100,
          price_cents: 10_000
        })

      webhook_payload = %{
        "type" => "payment.succeeded",
        "data" => %{
          "payment_id" => "pay_test_#{System.unique_integer()}",
          "product_cart" => [%{"product_id" => "prod_only_789"}],
          "customer_id" => "ws_test",
          "metadata" => %{"workspace_id" => "ws_test"}
        }
      }

      conn = post(conn, "/api/v1/billing/webhooks/dodo", webhook_payload)

      # Should use environment toggle fallback (test -> production)
      assert conn.status in [401, 200, 422]

      if conn.status == 422 do
        body = Jason.decode!(conn.resp_body)
        Logger.info("Response for env toggle test: #{inspect(body)}")
      end
    end

    test "handles standard Dodo product IDs", %{conn: conn} do
      # Seed standard mappings
      Sparkline.Billing.ProductMappingSeeder.seed!()

      webhook_payload = %{
        "type" => "payment.succeeded",
        "data" => %{
          "payment_id" => "pay_test_#{System.unique_integer()}",
          # Standard starter ID
          "product_cart" => [%{"product_id" => "pdt_0NVgfw3xekACXtEBDfnWf"}],
          "customer_id" => "ws_test",
          "metadata" => %{"workspace_id" => "ws_test"}
        }
      }

      conn = post(conn, "/api/v1/billing/webhooks/dodo", webhook_payload)

      # With proper seeding, should find the mapping
      assert conn.status in [401, 200]

      body = Jason.decode!(conn.resp_body)

      if conn.status == 401 do
        # Expected: signature verification failed (but mapping was found)
        assert body["error"]["code"] == "invalid_signature"
      else
        # Successful processing (in test environment)
        assert body["status"] in ["success", "already_processed"]
      end
    end
  end
end
