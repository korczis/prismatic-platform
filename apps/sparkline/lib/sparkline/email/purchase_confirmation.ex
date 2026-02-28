defmodule Sparkline.Email.PurchaseConfirmation do
  @moduledoc """
  Email module for purchase confirmation notifications.

  Sends purchase confirmation emails through the appropriate delivery module
  based on the environment (StagingWrapper for staging, Mailer for production).
  """

  require Logger

  @doc """
  Send a purchase confirmation email.

  Delivers an email confirmation for successful credit purchases including:
  - Workspace name
  - Package details
  - Credits added
  - New balance
  - Payment reference

  ## Parameters
  - `email` - Recipient email address
  - `workspace_name` - Name of the workspace
  - `package_id` - Package identifier
  - `credits_added` - Number of credits purchased
  - `new_balance` - New total credit balance
  - `payment_id` - Stripe payment intent ID for reference

  ## Returns
  - `:ok` - Email sent successfully or safely suppressed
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
        email,
        workspace_name,
        package_id,
        credits_added,
        new_balance,
        payment_id
      ) do
    Logger.info(
      "[PurchaseConfirmation] Sending confirmation email",
      email: sanitize_email_log(email),
      workspace: workspace_name,
      credits: credits_added
    )

    # Use environment-appropriate email module
    email_module = email_delivery_module()

    # Delegate to the appropriate module's purchase confirmation method
    case email_module.deliver_purchase_confirmation(
           email,
           workspace_name,
           package_id,
           credits_added,
           new_balance,
           payment_id
         ) do
      {:ok, _result} ->
        Logger.info("[PurchaseConfirmation] Email sent successfully")
        :ok

      {:error, reason} ->
        # Log error but return :ok to prevent webhook failures
        Logger.error(
          "[PurchaseConfirmation] Failed to send email: #{inspect(reason)}",
          email: sanitize_email_log(email)
        )

        :ok
    end
  rescue
    error ->
      # Log error but never crash - this is called from webhook handlers
      Logger.error("""
      [PurchaseConfirmation] Exception while sending email
      Error: #{inspect(error)}
      Email: #{sanitize_email_log(email)}
      Workspace: #{workspace_name}
      Stack: #{Exception.format_stacktrace(__STACKTRACE__)}
      """)

      :ok
  end

  # Determine which email module to use based on environment
  defp email_delivery_module do
    # Use staging wrapper if configured (check both MIX_ENV and ENVIRONMENT)
    if System.get_env("MIX_ENV") == "staging" || System.get_env("ENVIRONMENT") == "staging" do
      Sparkline.Email.StagingWrapper
    else
      Sparkline.Mailer
    end
  end

  # Sanitize email for logging (same as StagingWrapper)
  defp sanitize_email_log(email) when is_binary(email) do
    case String.split(email, "@") do
      [local, domain] when byte_size(local) > 3 ->
        masked = String.slice(local, 0, 2) <> "***"
        "#{masked}@#{domain}"

      _ ->
        "***@***"
    end
  end

  defp sanitize_email_log(_), do: "***@***"
end
