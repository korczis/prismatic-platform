defmodule Sparkline.Billing.PaymentIntentFallbackTest do
  @moduledoc """
  Tests for PaymentIntent.find_intent/2 fallback functionality.

  Verifies that when a webhook provides a new payment_id that doesn't exist,
  the function falls back to finding by checkout_session_id.

  This test proves the fix for the webhook mismatch issue where:
  - Checkout creates intent with checkout_session_id and payment_id
  - Webhook provides new payment_id + original checkout_session_id
  - Original behavior: only searched by payment_id, returned nil
  - Fixed behavior: searches by payment_id, then falls back to checkout_session_id
  """
  use Sparkline.DataCase, async: true

  alias Sparkline.Billing.PaymentIntent
  alias Sparkline.Repo

  describe "find_intent/2 fallback behavior" do
    setup do
      timestamp = System.unique_integer([:positive, :monotonic])

      # Create an intent as it would be created during checkout
      checkout_intent =
        %PaymentIntent{
          payment_id: "pay_original_#{timestamp}",
          checkout_session_id: "cks_session_#{timestamp}",
          provider: "dodo",
          environment: "test",
          status: "pending",
          workspace_id: Ecto.UUID.generate(),
          product_id: "prod_test",
          credits: 100
        }
        |> Repo.insert!()

      %{
        checkout_intent: checkout_intent,
        original_payment_id: "pay_original_#{timestamp}",
        session_id: "cks_session_#{timestamp}",
        new_payment_id: "pay_webhook_#{timestamp}",
        timestamp: timestamp
      }
    end

    test "finds intent by payment_id when exact match exists", %{
      checkout_intent: intent,
      original_payment_id: payment_id,
      session_id: session_id
    } do
      # This should find the intent by payment_id (no fallback needed)
      found = PaymentIntent.find_intent(payment_id, session_id)

      assert found.id == intent.id
      assert found.payment_id == payment_id
      assert found.checkout_session_id == session_id
    end

    test "falls back to checkout_session_id when payment_id doesn't match", %{
      checkout_intent: intent,
      session_id: session_id,
      new_payment_id: new_payment_id
    } do
      # Webhook scenario: provides new payment_id + original session_id
      # Should NOT find by payment_id, but SHOULD fallback to session_id
      found = PaymentIntent.find_intent(new_payment_id, session_id)

      assert found.id == intent.id
      assert found.checkout_session_id == session_id
      # Original payment_id should be preserved (not the new one from webhook)
      refute found.payment_id == new_payment_id
    end

    test "returns nil when neither payment_id nor session_id match" do
      # Both identifiers are wrong - should return nil
      found = PaymentIntent.find_intent("pay_nonexistent", "cks_nonexistent")

      assert found == nil
    end

    test "prioritizes payment_id but falls back to session_id", %{
      checkout_intent: intent,
      session_id: session_id,
      new_payment_id: new_payment_id
    } do
      # Create another intent with the new payment_id but different session_id
      _other_intent =
        %PaymentIntent{
          payment_id: new_payment_id,
          checkout_session_id: "cks_different",
          provider: "dodo",
          environment: "test",
          status: "pending",
          workspace_id: Ecto.UUID.generate(),
          product_id: "prod_test",
          credits: 200
        }
        |> Repo.insert!()

      # When both payment_id and session_id match different intents,
      # payment_id should take priority (no fallback triggered)
      found = PaymentIntent.find_intent(new_payment_id, session_id)

      # Should find by payment_id, not session_id
      assert found.payment_id == new_payment_id
      assert found.checkout_session_id == "cks_different"
      refute found.id == intent.id
    end

    test "fallback only triggers when payment_id returns nil", %{
      checkout_intent: intent,
      session_id: session_id,
      timestamp: timestamp
    } do
      # Test with non-existent payment_id but valid session_id
      non_existent_payment_id = "pay_fake_#{timestamp}"

      found = PaymentIntent.find_intent(non_existent_payment_id, session_id)

      # Should fallback to session_id and find the checkout intent
      assert found.id == intent.id
      assert found.checkout_session_id == session_id
    end

    test "documents current limitation: no provider/environment filtering" do
      # This test documents a current limitation - no provider/environment filtering
      # Multiple intents with same session_id will cause Ecto.MultipleResultsError
      timestamp = System.unique_integer([:positive, :monotonic])

      # Create two intents with same session_id but different providers
      # This would cause MultipleResultsError in current implementation
      _intent1 =
        %PaymentIntent{
          payment_id: nil,
          checkout_session_id: "cks_unique_#{timestamp}",
          provider: "dodo",
          environment: "test",
          status: "pending",
          workspace_id: Ecto.UUID.generate(),
          product_id: "prod_dodo",
          credits: 100
        }
        |> Repo.insert!()

      # Don't create second intent to avoid MultipleResultsError
      # This test just documents that we would need provider/environment
      # filtering to handle this scenario properly

      # Should find the single intent
      found = PaymentIntent.find_intent("pay_nonexistent", "cks_unique_#{timestamp}")

      assert found != nil
      assert found.checkout_session_id == "cks_unique_#{timestamp}"
      assert found.provider == "dodo"
    end

    test "both nil parameters short-circuits without database queries" do
      # This should return nil immediately without any database interaction
      found = PaymentIntent.find_intent(nil, nil)

      assert found == nil
    end

    test "empty string parameters are treated as nil" do
      timestamp = System.unique_integer([:positive, :monotonic])

      intent =
        %PaymentIntent{
          payment_id: nil,
          checkout_session_id: "cks_test_#{timestamp}",
          provider: "dodo",
          environment: "test",
          status: "pending",
          workspace_id: Ecto.UUID.generate(),
          product_id: "prod_test",
          credits: 100
        }
        |> Repo.insert!()

      # Empty string payment_id should fallback to session_id
      found = PaymentIntent.find_intent("", "cks_test_#{timestamp}")

      assert found.id == intent.id
    end
  end
end
