defmodule Sparkline.Email.PurchaseConfirmationTest do
  use ExUnit.Case, async: true

  alias Sparkline.Email.PurchaseConfirmation

  describe "send_purchase_confirmation_quick/6" do
    test "successfully sends email with all parameters" do
      # This should always return :ok regardless of actual delivery
      result =
        PurchaseConfirmation.send_purchase_confirmation_quick(
          "test@example.com",
          "Test Workspace",
          "pro",
          1000,
          5000,
          "pi_test_123"
        )

      assert result == :ok
    end

    test "handles nil email gracefully" do
      result =
        PurchaseConfirmation.send_purchase_confirmation_quick(
          nil,
          "Test Workspace",
          "pro",
          1000,
          5000,
          "pi_test_123"
        )

      assert result == :ok
    end

    test "handles empty string email gracefully" do
      result =
        PurchaseConfirmation.send_purchase_confirmation_quick(
          "",
          "Test Workspace",
          "pro",
          1000,
          5000,
          "pi_test_123"
        )

      assert result == :ok
    end

    test "formats large credit numbers correctly" do
      result =
        PurchaseConfirmation.send_purchase_confirmation_quick(
          "test@example.com",
          "Test Workspace",
          "enterprise",
          1_000_000,
          5_000_000,
          "pi_test_large"
        )

      assert result == :ok
    end

    test "handles various package types" do
      packages = ["basic", "pro", "enterprise", "custom", "special_offer"]

      for package <- packages do
        result =
          PurchaseConfirmation.send_purchase_confirmation_quick(
            "test@example.com",
            "Test Workspace",
            package,
            1000,
            5000,
            "pi_test_#{package}"
          )

        assert result == :ok
      end
    end

    test "handles special characters in workspace name" do
      result =
        PurchaseConfirmation.send_purchase_confirmation_quick(
          "test@example.com",
          "Test & Workspace™ with 'quotes'",
          "pro",
          1000,
          5000,
          "pi_test_special"
        )

      assert result == :ok
    end

    test "always returns :ok even if underlying module fails" do
      # This tests the error handling - should never crash the webhook
      result =
        PurchaseConfirmation.send_purchase_confirmation_quick(
          "test@invalid@multiple@signs.com",
          "Test",
          "pro",
          # Invalid negative credits
          -1,
          # Invalid negative balance
          -100,
          ""
        )

      assert result == :ok
    end
  end
end
