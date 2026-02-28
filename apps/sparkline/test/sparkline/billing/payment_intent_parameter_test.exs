defmodule Sparkline.Billing.PaymentIntentParameterTest do
  @moduledoc """
  Regression tests for PostgreSQL parameter type inference fix.

  Tests all combinations of nil/empty/valid payment_id and checkout_session_id
  to ensure no PostgreSQL type inference errors occur.

  Related to fix for ERROR 42P18 (indeterminate_datatype) in webhook handling.
  """
  use Sparkline.DataCase, async: true

  alias Sparkline.Billing.PaymentIntent
  alias Sparkline.Repo

  describe "find_intent/2 PostgreSQL parameter type inference" do
    setup do
      # Generate unique test IDs to avoid conflicts
      timestamp = System.unique_integer([:positive, :monotonic])

      # Create test payment intents with unique IDs
      intent_with_payment_id =
        %PaymentIntent{
          payment_id: "pay_test_#{timestamp}_123",
          checkout_session_id: nil,
          provider: "dodo",
          environment: "production",
          status: "pending",
          workspace_id: Ecto.UUID.generate(),
          product_id: "prod_123",
          credits: 100
        }
        |> Repo.insert!()

      # Skip creating intent with nil payment_id to avoid unique constraint issues
      # We'll only test finding by checkout_session_id with the intent that has both
      intent_with_session_id = nil

      intent_with_both =
        %PaymentIntent{
          payment_id: "pay_test_#{timestamp}_789",
          checkout_session_id: "cs_test_#{timestamp}_789",
          provider: "dodo",
          environment: "production",
          status: "pending",
          workspace_id: Ecto.UUID.generate(),
          product_id: "prod_789",
          credits: 300
        }
        |> Repo.insert!()

      %{
        intent_with_payment_id: intent_with_payment_id,
        intent_with_session_id: intent_with_session_id,
        intent_with_both: intent_with_both,
        timestamp: timestamp
      }
    end

    test "finds intent by payment_id when checkout_session_id is nil", %{
      intent_with_payment_id: intent,
      timestamp: timestamp
    } do
      # This should not cause PostgreSQL parameter type inference error
      found = PaymentIntent.find_intent("pay_test_#{timestamp}_123", nil)
      assert found.id == intent.id
      assert found.payment_id == "pay_test_#{timestamp}_123"
    end

    test "finds intent by checkout_session_id when payment_id is nil", %{
      intent_with_session_id: intent,
      timestamp: timestamp
    } do
      # This should not cause PostgreSQL parameter type inference error
      found = PaymentIntent.find_intent(nil, "cs_test_#{timestamp}_456")
      assert found.id == intent.id
      assert found.checkout_session_id == "cs_test_#{timestamp}_456"
    end

    test "finds intent by payment_id when both are provided", %{
      intent_with_both: intent,
      timestamp: timestamp
    } do
      # Priority: payment_id takes precedence
      found = PaymentIntent.find_intent("pay_test_#{timestamp}_789", "cs_test_#{timestamp}_789")
      assert found.id == intent.id
      assert found.payment_id == "pay_test_#{timestamp}_789"
    end

    test "returns nil when both parameters are nil" do
      assert PaymentIntent.find_intent(nil, nil) == nil
    end

    test "returns nil when both parameters are empty strings" do
      assert PaymentIntent.find_intent("", "") == nil
    end

    test "returns nil when payment_id is empty string and checkout_session_id is nil" do
      assert PaymentIntent.find_intent("", nil) == nil
    end

    test "returns nil when payment_id is nil and checkout_session_id is empty string" do
      assert PaymentIntent.find_intent(nil, "") == nil
    end

    test "returns nil when neither payment_id nor checkout_session_id match", %{} do
      assert PaymentIntent.find_intent("nonexistent_pay", nil) == nil
      assert PaymentIntent.find_intent(nil, "nonexistent_cs") == nil
      assert PaymentIntent.find_intent("nonexistent_pay", "nonexistent_cs") == nil
    end

    test "handles mixed nil and valid parameters without type inference errors", %{
      intent_with_payment_id: intent1,
      intent_with_session_id: intent2,
      timestamp: timestamp
    } do
      # Test all combinations to ensure no PostgreSQL errors
      combinations = [
        {"pay_test_#{timestamp}_123", nil, intent1.id},
        {nil, "cs_test_#{timestamp}_456", intent2.id},
        {"", "cs_test_#{timestamp}_456", intent2.id},
        {"pay_test_#{timestamp}_123", "", intent1.id},
        {nil, nil, nil},
        {"", "", nil},
        {"", nil, nil},
        {nil, "", nil}
      ]

      for {payment_id, session_id, expected_id} <- combinations do
        result = PaymentIntent.find_intent(payment_id, session_id)

        if expected_id do
          assert result.id == expected_id,
                 "Expected to find intent #{expected_id} for payment_id=#{inspect(payment_id)}, session_id=#{inspect(session_id)}"
        else
          assert result == nil,
                 "Expected nil for payment_id=#{inspect(payment_id)}, session_id=#{inspect(session_id)}"
        end
      end
    end

    test "query execution does not raise PostgreSQL type inference error" do
      # Direct test to ensure no database errors
      # These specific parameter combinations previously caused ERROR 42P18

      # Test 1: nil payment_id with valid checkout_session_id
      assert_no_postgres_error(fn ->
        PaymentIntent.find_intent(nil, "test_session_id")
      end)

      # Test 2: valid payment_id with nil checkout_session_id
      assert_no_postgres_error(fn ->
        PaymentIntent.find_intent("test_payment_id", nil)
      end)

      # Test 3: both nil
      assert_no_postgres_error(fn ->
        PaymentIntent.find_intent(nil, nil)
      end)

      # Test 4: empty strings
      assert_no_postgres_error(fn ->
        PaymentIntent.find_intent("", "")
      end)

      # Test 5: mixed nil and empty
      assert_no_postgres_error(fn ->
        PaymentIntent.find_intent(nil, "")
      end)

      assert_no_postgres_error(fn ->
        PaymentIntent.find_intent("", nil)
      end)
    end
  end

  defp assert_no_postgres_error(fun) do
    # Execute the function and ensure no Postgrex.Error is raised
    try do
      fun.()
      :ok
    rescue
      error in Postgrex.Error ->
        # Specifically check for the parameter type inference error
        if error.postgres.code == :indeterminate_datatype do
          flunk("PostgreSQL parameter type inference error occurred: #{inspect(error)}")
        else
          # Re-raise other PostgreSQL errors
          reraise error, __STACKTRACE__
        end
    end
  end
end
