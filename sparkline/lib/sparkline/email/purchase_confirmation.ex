defmodule Sparkline.Email.PurchaseConfirmation do
  @moduledoc """
  Email module for purchase confirmation notifications.

  This is a stub module - implementation pending.
  """

  require Logger

  @doc """
  Send a quick purchase confirmation email.

  Currently a stub implementation that logs the intent to send.
  """
  @spec send_purchase_confirmation_quick(
          email :: String.t(),
          workspace_name :: String.t(),
          package_id :: String.t(),
          credits_added :: integer(),
          new_balance :: integer(),
          payment_id :: String.t()
        ) :: :ok
  def send_purchase_confirmation_quick(
        _email,
        _workspace_name,
        _package_id,
        _credits_added,
        _new_balance,
        _payment_id
      ) do
    Logger.debug("[PurchaseConfirmation] Email sending not yet implemented")
    :ok
  end
end
