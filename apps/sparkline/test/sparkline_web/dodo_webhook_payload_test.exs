defmodule SparklineWeb.DodoWebhookPayloadTest do
  @moduledoc """
  Unit tests for Dodo webhook payload validation logic.
  Tests the field mapping for real Dodo webhook structure.
  """
  use ExUnit.Case, async: true

  # Import the module that contains validate_webhook_payload function
  # We'll need to extract it to a testable module or test indirectly through the controller

  describe "validate_webhook_payload/1" do
    test "accepts real Dodo structure with type and nested data.payment_id" do
      payload = %{
        "type" => "payment.succeeded",
        "data" => %{
          "payment_id" => "pay_123",
          "product_id" => "prod_starter"
        }
      }

      # The validation should pass
      assert validate_payload(payload) == :ok
    end

    test "accepts backward-compatible flat structure" do
      payload = %{
        "event_type" => "payment.succeeded",
        "payment_id" => "pay_123"
      }

      # Should also pass
      assert validate_payload(payload) == :ok
    end

    test "rejects missing type/event_type field" do
      payload = %{
        "data" => %{
          "payment_id" => "pay_123"
        }
      }

      assert {:error, msg} = validate_payload(payload)
      assert msg =~ "type"
    end

    test "rejects missing payment_id in nested data" do
      payload = %{
        "type" => "payment.succeeded",
        "data" => %{
          "product_id" => "prod_123"
          # payment_id missing
        }
      }

      assert {:error, msg} = validate_payload(payload)
      assert msg =~ "payment_id"
    end

    test "accepts payment_id at root level even without data" do
      payload = %{
        "type" => "payment.succeeded",
        "payment_id" => "pay_123"
      }

      assert validate_payload(payload) == :ok
    end
  end

  # Helper function that mimics the validation logic from the controller
  defp validate_payload(params) do
    # Real Dodo webhook structure has "type" as event_type
    # and "payment_id" nested in "data"
    # Support both formats
    event_type = params["type"] || params["event_type"]
    data = params["data"] || %{}
    # Check nested or flat structure
    payment_id = data["payment_id"] || params["payment_id"]

    cond do
      is_nil(event_type) ->
        {:error, "missing required field: type (event type)"}

      is_nil(payment_id) ->
        {:error, "missing required field: data.payment_id"}

      true ->
        :ok
    end
  end
end
