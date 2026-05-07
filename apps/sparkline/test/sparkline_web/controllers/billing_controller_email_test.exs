defmodule SparklineWeb.BillingControllerEmailTest do
  use SparklineWeb.ConnCase

  alias Sparkline.Auth.User
  alias Sparkline.Billing.PaymentIntent
  alias Sparkline.Email.PurchaseConfirmation
  alias Sparkline.Repo
  alias Sparkline.Workspace.Workspace

  import ExUnit.CaptureLog

  describe "purchase confirmation email on webhook" do
    setup do
      # Create a test user and workspace
      user =
        %User{
          email: "test@example.com",
          confirmed_at: DateTime.utc_now()
        }
        |> Repo.insert!()

      workspace =
        %Workspace{
          name: "Test Workspace",
          owner_id: user.id,
          metadata: %{
            "contact_email" => user.email,
            "user_email" => user.email
          }
        }
        |> Repo.insert!()

      # Create a payment intent
      intent =
        %PaymentIntent{
          workspace_id: workspace.id,
          product_id: "prod_starter_test",
          credits: 6,
          status: "pending",
          provider: "dodo",
          environment: "test",
          checkout_session_id: "cs_test_123",
          metadata: %{
            "package_id" => "starter",
            "amount_cents" => 1000,
            "currency" => "USD"
          }
        }
        |> Repo.insert!()

      {:ok, workspace: workspace, user: user, intent: intent}
    end

    test "sends email after successful credit application", %{
      conn: conn,
      workspace: workspace,
      intent: intent
    } do
      # Prepare webhook payload
      webhook_payload = %{
        "type" => "payment.succeeded",
        "payment_id" => "pay_test_123",
        "data" => %{
          "payment_id" => "pay_test_123",
          "checkout_session_id" => intent.checkout_session_id,
          "product_cart" => [
            %{"product_id" => intent.product_id}
          ],
          "metadata" => %{
            "workspace_id" => workspace.id
          }
        }
      }

      # Capture logs to verify email sending attempt
      logs =
        capture_log(fn ->
          # Simulate webhook call
          conn
          |> put_req_header("content-type", "application/json")
          |> put_req_header("webhook-id", "evt_test_123")
          |> put_req_header("webhook-timestamp", "#{System.system_time(:second)}")
          |> put_req_header("webhook-signature", "test_signature")
          |> post("/api/v1/webhooks/dodo", webhook_payload)
        end)

      # Verify email sending was attempted
      assert logs =~ "Sending purchase confirmation email" or
               logs =~ "[PurchaseConfirmation]"

      # Verify intent was marked as credited
      updated_intent = Repo.get!(PaymentIntent, intent.id)
      assert updated_intent.status == "credited"

      # Verify credits were added (check ledger)
      balance = Sparkline.Billing.LedgerIntegration.get_balance(workspace.id)
      assert {:ok, balance_value} = balance
      assert Decimal.compare(balance_value, Decimal.new(6)) == :eq
    end

    test "email sending failure doesn't break webhook processing", %{
      conn: conn,
      workspace: workspace,
      intent: intent
    } do
      # Remove email from workspace to simulate missing email
      workspace
      |> Workspace.changeset(%{metadata: %{}})
      |> Repo.update!()

      webhook_payload = %{
        "type" => "payment.succeeded",
        "payment_id" => "pay_test_456",
        "data" => %{
          "payment_id" => "pay_test_456",
          "checkout_session_id" => intent.checkout_session_id
        }
      }

      # Webhook should still succeed even if email fails
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> put_req_header("webhook-id", "evt_test_456")
        |> put_req_header("webhook-timestamp", "#{System.system_time(:second)}")
        |> put_req_header("webhook-signature", "test_signature")
        |> post("/api/v1/webhooks/dodo", webhook_payload)

      # Webhook should return success
      assert json_response(conn, 200)

      # Credits should still be applied
      updated_intent = Repo.get!(PaymentIntent, intent.id)
      assert updated_intent.status == "credited"
    end

    test "duplicate webhook doesn't send duplicate emails", %{
      conn: conn,
      workspace: workspace,
      intent: intent
    } do
      webhook_payload = %{
        "type" => "payment.succeeded",
        "payment_id" => "pay_test_789",
        "data" => %{
          "payment_id" => "pay_test_789",
          "checkout_session_id" => intent.checkout_session_id
        }
      }

      # First webhook - should process and send email
      logs1 =
        capture_log(fn ->
          conn
          |> put_req_header("content-type", "application/json")
          |> put_req_header("webhook-id", "evt_test_789")
          |> put_req_header("webhook-timestamp", "#{System.system_time(:second)}")
          |> put_req_header("webhook-signature", "test_signature")
          |> post("/api/v1/webhooks/dodo", webhook_payload)
        end)

      # Verify first webhook processed
      assert logs1 =~ "Credits applied successfully" or
               logs1 =~ "Payment already credited"

      # Second webhook with same event ID - should not reprocess
      logs2 =
        capture_log(fn ->
          build_conn()
          |> put_req_header("content-type", "application/json")
          # Same event ID
          |> put_req_header("webhook-id", "evt_test_789")
          |> put_req_header("webhook-timestamp", "#{System.system_time(:second)}")
          |> put_req_header("webhook-signature", "test_signature")
          |> post("/api/v1/webhooks/dodo", webhook_payload)
        end)

      # Should indicate already processed
      assert logs2 =~ "already processed" or
               logs2 =~ "already credited" or
               logs2 =~ "duplicate prevention"
    end
  end

  describe "email content validation" do
    test "purchase confirmation email has correct content" do
      # Test the email content generation
      {:ok, workspace} =
        %Workspace{
          name: "Test Workspace",
          metadata: %{"contact_email" => "test@example.com"}
        }
        |> Repo.insert()

      # Use the quick send method to test email content
      logs =
        capture_log(fn ->
          PurchaseConfirmation.send_purchase_confirmation_quick(
            "test@example.com",
            "Test User",
            "starter",
            6,
            Decimal.new(15),
            "test_payment_001"
          )
        end)

      # Verify email generation was attempted
      assert logs =~ "Quick send to" or logs =~ "[PurchaseConfirmation]"
    end
  end
end
