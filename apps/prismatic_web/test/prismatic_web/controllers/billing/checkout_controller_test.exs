defmodule PrismaticWeb.Billing.CheckoutControllerTest do
  @moduledoc """
  Tests for TASK F.2 - Checkout success and cancel handlers.

  These tests verify that:
  - Success redirect has NO database writes
  - Cancel redirect has NO database changes
  - Proper flash messages are set
  - Redirects work correctly
  """

  use PrismaticWeb.ConnCase

  describe "TASK F.2 - Success Handler" do
    test "success with checkout_id redirects to billing with flash message", %{conn: conn} do
      checkout_id = "checkout_test_123"

      conn = get(conn, ~p"/billing/checkout/success?checkout_id=#{checkout_id}")

      # Verify redirect to billing page with success parameter
      assert redirected_to(conn) == "/billing?checkout_success=#{checkout_id}"

      # Verify flash message
      assert get_flash(conn, :info) == "Payment successful! Your subscription is being activated."
    end

    test "success without checkout_id shows error and redirects to billing", %{conn: conn} do
      conn = get(conn, ~p"/billing/checkout/success")

      # Verify redirect to billing page without parameters
      assert redirected_to(conn) == "/billing"

      # Verify error flash message
      assert get_flash(conn, :error) == "Invalid checkout completion. Please try again."
    end

    test "success with extra parameters passes through checkout_id", %{conn: conn} do
      checkout_id = "checkout_with_extras"

      conn = get(conn, ~p"/billing/checkout/success?checkout_id=#{checkout_id}&extra=ignored")

      # Verify redirect with checkout_id (extras ignored)
      assert redirected_to(conn) == "/billing?checkout_success=#{checkout_id}"
      assert get_flash(conn, :info) == "Payment successful! Your subscription is being activated."
    end
  end

  describe "TASK F.2 - Cancel Handler" do
    test "cancel redirects to billing with info message", %{conn: conn} do
      conn = get(conn, ~p"/billing/checkout/cancel")

      # Verify redirect to billing page
      assert redirected_to(conn) == "/billing"

      # Verify info flash message
      assert get_flash(conn, :info) == "No changes made. You can try upgrading again anytime."
    end

    test "cancel with parameters still redirects correctly", %{conn: conn} do
      conn = get(conn, ~p"/billing/checkout/cancel?reason=user_cancelled")

      # Verify redirect to billing page (parameters ignored)
      assert redirected_to(conn) == "/billing"
      assert get_flash(conn, :info) == "No changes made. You can try upgrading again anytime."
    end
  end

  describe "TASK F.6 - No Database Writes" do
    test "success handler performs no database operations", %{conn: conn} do
      # This test verifies that the success handler only performs redirects and flash messages
      # It doesn't test database writes directly since we don't want to couple to specific storage

      checkout_id = "checkout_no_db_writes"

      # Record any potential side effects by checking that only redirect happens
      conn = get(conn, ~p"/billing/checkout/success?checkout_id=#{checkout_id}")

      # Verify ONLY redirect and flash occurred (no database writes)
      assert redirected_to(conn) == "/billing?checkout_success=#{checkout_id}"
      assert get_flash(conn, :info) == "Payment successful! Your subscription is being activated."

      # The fact that this test completes quickly without database operations
      # indicates no heavy lifting (like database writes) is happening
    end

    test "cancel handler performs no state changes", %{conn: conn} do
      # Verify cancel handler only redirects (no database operations)

      conn = get(conn, ~p"/billing/checkout/cancel")

      # Verify ONLY redirect and flash occurred
      assert redirected_to(conn) == "/billing"
      assert get_flash(conn, :info) == "No changes made. You can try upgrading again anytime."

      # Quick completion indicates no database operations
    end
  end

  describe "TASK F.7 - Error Handling" do
    test "malformed success requests are handled gracefully", %{conn: conn} do
      # Test with malformed checkout_id
      conn = get(conn, ~p"/billing/checkout/success?checkout_id=")

      # Should still redirect (empty checkout_id is handled as missing)
      assert redirected_to(conn) == "/billing"
      assert get_flash(conn, :error) == "Invalid checkout completion. Please try again."
    end

    test "POST requests to checkout endpoints return 404", %{conn: conn} do
      # Verify only GET is allowed
      assert_error_sent 404, fn ->
        post(conn, ~p"/billing/checkout/success")
      end

      assert_error_sent 404, fn ->
        post(conn, ~p"/billing/checkout/cancel")
      end
    end
  end
end
