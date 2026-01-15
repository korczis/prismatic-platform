defmodule Sparkline.Email.PurchaseConfirmation do
  @moduledoc """
  Handles purchase confirmation email notifications.

  Sends thank you emails to users after successful credit package purchases,
  confirming their credits have been added to their account.
  """

  alias Sparkline.Email.StagingWrapper
  alias Sparkline.Billing.Providers.Dodo.ProductMapping
  alias Sparkline.Workspace.Workspace
  alias Sparkline.Repo

  require Logger

  @doc """
  Sends a purchase confirmation email after successful credit application.

  ## Parameters
    - workspace_id: The workspace ID that received credits
    - package_id: The package that was purchased (starter/pro)
    - credits_added: Number of credits added to the account
    - new_balance: The new credit balance after purchase
    - payment_id: The payment ID for reference (optional)

  ## Returns
    - {:ok, result} on successful email delivery
    - {:error, reason} if email could not be sent
  """
  def send_purchase_confirmation(
        workspace_id,
        package_id,
        credits_added,
        new_balance,
        payment_id \\ nil
      ) do
    with {:ok, workspace} <- get_workspace_with_user(workspace_id),
         {:ok, package_details} <- get_package_details(package_id),
         {:ok, email_data} <-
           build_email_data(workspace, package_details, credits_added, new_balance, payment_id) do
      # Log the email send attempt
      Logger.info("[PurchaseConfirmation] Sending purchase confirmation",
        workspace_id: workspace_id,
        package_id: package_id,
        credits_added: credits_added,
        email_to: sanitize_email_log(email_data.to_email)
      )

      # Send the email using staging wrapper for safety
      result =
        StagingWrapper.send_email(
          email_data.to_email,
          email_data.subject,
          email_data.text_body,
          email_data.html_body
        )

      case result do
        {:ok, _} = success ->
          Logger.info("[PurchaseConfirmation] Email sent successfully",
            workspace_id: workspace_id,
            email_to: sanitize_email_log(email_data.to_email)
          )

          success

        error ->
          Logger.error("[PurchaseConfirmation] Failed to send email",
            workspace_id: workspace_id,
            error: inspect(error)
          )

          error
      end
    else
      {:error, reason} = error ->
        Logger.error("[PurchaseConfirmation] Failed to prepare email",
          workspace_id: workspace_id,
          reason: inspect(reason)
        )

        error
    end
  end

  @doc """
  Sends purchase confirmation with minimal data lookup.
  Used directly from webhook processing when workspace data is available.
  """
  def send_purchase_confirmation_quick(
        user_email,
        user_name,
        package_id,
        credits_added,
        new_balance,
        payment_id \\ nil
      ) do
    package_details = get_package_info(package_id)

    email_data = %{
      to_email: user_email,
      to_name: user_name || user_email,
      subject: "Thank you for your Sparkline purchase!",
      text_body:
        build_text_body(
          user_name || "Valued Customer",
          package_details,
          credits_added,
          new_balance,
          payment_id
        ),
      html_body:
        build_html_body(
          user_name || "Valued Customer",
          package_details,
          credits_added,
          new_balance,
          payment_id
        )
    }

    Logger.info("[PurchaseConfirmation] Quick send to #{sanitize_email_log(user_email)}",
      package: package_id,
      credits: credits_added
    )

    StagingWrapper.send_email(
      email_data.to_email,
      email_data.subject,
      email_data.text_body,
      email_data.html_body
    )
  end

  # Private functions

  defp get_workspace_with_user(workspace_id) do
    case Repo.get(Workspace, workspace_id) do
      nil ->
        {:error, :workspace_not_found}

      workspace ->
        # Get user email from workspace metadata or owner
        email =
          workspace.metadata["contact_email"] ||
            workspace.metadata["email"] ||
            workspace.metadata["user_email"]

        if email do
          {:ok, %{workspace: workspace, email: email, name: workspace.name}}
        else
          Logger.warning("[PurchaseConfirmation] No email found for workspace #{workspace_id}")
          {:error, :no_email_configured}
        end
    end
  end

  defp get_package_details(package_id) when is_binary(package_id) do
    case ProductMapping.get_package_details(package_id) do
      nil ->
        # Fallback for unknown packages
        {:ok,
         %{
           name: String.capitalize(package_id) <> " Package",
           price: "N/A",
           description: "Credit package"
         }}

      details ->
        {:ok,
         %{
           name: details.name,
           price: format_price(details.price),
           description: get_package_description(package_id)
         }}
    end
  end

  defp get_package_details(package_id) when is_atom(package_id) do
    get_package_details(Atom.to_string(package_id))
  end

  defp get_package_info(package_id) do
    case ProductMapping.get_package_details(package_id) do
      nil ->
        %{
          name: String.capitalize(to_string(package_id)) <> " Package",
          price: "N/A",
          description: "Credit package"
        }

      details ->
        %{
          name: details.name,
          price: format_price(details.price),
          description: get_package_description(package_id)
        }
    end
  end

  defp get_package_description("starter"), do: "Perfect for getting started with content analysis"
  defp get_package_description("pro"), do: "Ideal for regular content creators and marketers"
  defp get_package_description(_), do: "Content analysis credits"

  defp format_price(price) when is_integer(price), do: "$#{price}"

  defp format_price(price) when is_float(price),
    do: "$#{:erlang.float_to_binary(price, decimals: 2)}"

  defp format_price(%Decimal{} = price), do: "$#{Decimal.to_string(price)}"
  defp format_price(_), do: "N/A"

  defp build_email_data(workspace_data, package_details, credits_added, new_balance, payment_id) do
    user_name = workspace_data.name || "Valued Customer"

    {:ok,
     %{
       to_email: workspace_data.email,
       to_name: user_name,
       subject: "Thank you for your Sparkline purchase!",
       text_body:
         build_text_body(user_name, package_details, credits_added, new_balance, payment_id),
       html_body:
         build_html_body(user_name, package_details, credits_added, new_balance, payment_id)
     }}
  end

  defp build_text_body(user_name, package_details, credits_added, new_balance, payment_id) do
    """
    Hi #{user_name},

    Thank you for your purchase! Your credits have been successfully added to your Sparkline account.

    Purchase Details:
    ----------------
    Package: #{package_details.name}
    Price: #{package_details.price}
    Credits Added: #{credits_added}
    New Balance: #{format_balance(new_balance)} credits
    #{if payment_id, do: "Reference: #{payment_id}", else: ""}

    What's Next?
    -----------
    Your credits are immediately available for use. You can start analyzing content right away!

    Visit your dashboard: https://app.viral.expert/dashboard

    Need Help?
    ----------
    If you have any questions or need assistance, our support team is here to help.
    Email us at: support@viral.expert

    Thank you for choosing Sparkline!

    Best regards,
    The Sparkline Team

    --
    Sparkline - AI-Powered Content Analysis
    https://viral.expert
    """
  end

  defp build_html_body(user_name, package_details, credits_added, new_balance, payment_id) do
    """
    <!DOCTYPE html>
    <html>
    <head>
      <style>
        body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, 'Helvetica Neue', Arial, sans-serif; line-height: 1.6; color: #333; }
        .container { max-width: 600px; margin: 0 auto; padding: 20px; }
        .header { background: linear-gradient(135deg, #667eea 0%, #764ba2 100%); color: white; padding: 30px; border-radius: 8px 8px 0 0; text-align: center; }
        .content { background: white; padding: 30px; border: 1px solid #e1e4e8; border-radius: 0 0 8px 8px; }
        .purchase-box { background: #f6f8fa; border-radius: 6px; padding: 20px; margin: 20px 0; }
        .detail-row { display: flex; justify-content: space-between; padding: 8px 0; border-bottom: 1px solid #e1e4e8; }
        .detail-row:last-child { border-bottom: none; }
        .detail-label { font-weight: 600; color: #586069; }
        .detail-value { color: #24292e; }
        .credits-added { color: #28a745; font-weight: bold; font-size: 1.2em; }
        .balance { color: #667eea; font-weight: bold; font-size: 1.1em; }
        .cta-button { display: inline-block; background: #667eea; color: white !important; padding: 12px 24px; border-radius: 6px; text-decoration: none; font-weight: 600; margin: 20px 0; }
        .footer { margin-top: 30px; padding-top: 20px; border-top: 1px solid #e1e4e8; text-align: center; color: #586069; font-size: 0.9em; }
        .support { background: #f0f6ff; border-left: 4px solid #667eea; padding: 15px; margin: 20px 0; border-radius: 4px; }
      </style>
    </head>
    <body>
      <div class="container">
        <div class="header">
          <h1 style="margin: 0;">Thank You for Your Purchase!</h1>
          <p style="margin: 10px 0 0 0; opacity: 0.9;">Your credits have been successfully added</p>
        </div>

        <div class="content">
          <p>Hi <strong>#{user_name}</strong>,</p>

          <p>We're excited to confirm that your credit purchase has been completed successfully!</p>

          <div class="purchase-box">
            <h3 style="margin-top: 0; color: #24292e;">Purchase Details</h3>

            <div class="detail-row">
              <span class="detail-label">Package:</span>
              <span class="detail-value">#{package_details.name}</span>
            </div>

            <div class="detail-row">
              <span class="detail-label">Price:</span>
              <span class="detail-value">#{package_details.price}</span>
            </div>

            <div class="detail-row">
              <span class="detail-label">Credits Added:</span>
              <span class="detail-value credits-added">+#{credits_added}</span>
            </div>

            <div class="detail-row">
              <span class="detail-label">New Balance:</span>
              <span class="detail-value balance">#{format_balance(new_balance)} credits</span>
            </div>

            #{if payment_id do
      ~s(<div class="detail-row">
                <span class="detail-label">Reference:</span>
                <span class="detail-value" style="font-family: monospace; font-size: 0.9em;">#{payment_id}</span>
              </div>)
    else
      ""
    end}
          </div>

          <h3>What's Next?</h3>
          <p>Your credits are immediately available for use. You can start analyzing content right away!</p>

          <center>
            <a href="https://app.viral.expert/dashboard" class="cta-button">Go to Dashboard</a>
          </center>

          <div class="support">
            <strong>Need Help?</strong><br>
            Our support team is here to assist you. Email us at <a href="mailto:support@viral.expert">support@viral.expert</a>
          </div>

          <div class="footer">
            <p>Thank you for choosing Sparkline!</p>
            <p>
              <strong>Sparkline</strong> - AI-Powered Content Analysis<br>
              <a href="https://viral.expert" style="color: #667eea;">viral.expert</a>
            </p>
          </div>
        </div>
      </div>
    </body>
    </html>
    """
  end

  defp format_balance(%Decimal{} = balance), do: Decimal.to_string(balance)
  defp format_balance(balance) when is_integer(balance), do: Integer.to_string(balance)

  defp format_balance(balance) when is_float(balance),
    do: :erlang.float_to_binary(balance, decimals: 0)

  defp format_balance(balance), do: to_string(balance)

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
