defmodule Hawkeye.Billing.Provider do
  @moduledoc """
  Billing provider behaviour for payment processing abstraction.

  Defines the contract that both Stripe and Dodo providers must implement
  to enable parallel payment processing without business logic duplication.
  """

  @type checkout_params :: %{
          user_id: String.t(),
          workspace_id: String.t(),
          price_id: String.t(),
          customer_email: String.t(),
          success_url: String.t(),
          cancel_url: String.t(),
          metadata: map()
        }

  @type checkout_result :: %{
          checkout_url: String.t(),
          checkout_id: String.t(),
          provider: atom()
        }

  @type webhook_event :: map()

  @doc """
  Creates a checkout session for the given parameters.

  Returns a standardized checkout result regardless of provider.
  """
  @callback create_checkout(checkout_params()) ::
              {:ok, checkout_result()} | {:error, term()}

  @doc """
  Verifies webhook signature according to provider's security requirements.

  ## Parameters
  - payload: Raw webhook payload (binary)
  - signature: Signature header from webhook request
  - secret: Webhook secret for verification
  """
  @callback verify_webhook(payload :: binary(), signature :: String.t(), secret :: String.t()) ::
              {:ok, :verified} | {:error, :invalid_signature | term()}

  @doc """
  Parses provider-specific webhook event into standardized internal format.

  The parsed event must be compatible with existing billing pipeline
  regardless of whether it originated from Stripe or Dodo.
  """
  @callback parse_event(webhook_event()) ::
              {:ok, map()} | {:error, term()}
end
