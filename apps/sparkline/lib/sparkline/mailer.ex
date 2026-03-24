# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule Sparkline.Mailer do
  @moduledoc """
  Email delivery module for Sparkline transactional emails.
  """
  use Swoosh.Mailer, otp_app: :sparkline

  import Swoosh.Email

  @doc """
  Deliver confirmation instructions to user.
  """
  def deliver_confirmation_instructions(user, url) do
    email =
      new()
      |> to({user.email, user.email})
      |> from({"Viral Expert", "noreply@viral.expert"})
      |> subject("Confirm your Viral Expert account")
      |> html_body("""
      <h2>Welcome to Viral Expert!</h2>
      <p>Please confirm your email address by clicking the link below:</p>
      <p><a href="#{url}">Confirm Email</a></p>
      <p>Or copy and paste this URL into your browser:</p>
      <p>#{url}</p>
      <p>If you didn't create an account with us, please ignore this email.</p>
      """)
      |> text_body("""
      Welcome to Viral Expert!

      Please confirm your email address by visiting:

      #{url}

      If you didn't create an account with us, please ignore this email.
      """)

    deliver(email)
  end

  @doc """
  Deliver reset password instructions to user.
  """
  def deliver_reset_password_instructions(user, url) do
    email =
      new()
      |> to({user.email, user.email})
      |> from({"Viral Expert", "noreply@viral.expert"})
      |> subject("Reset your Viral Expert password")
      |> html_body("""
      <h2>Password Reset Request</h2>
      <p>We received a request to reset your password. Click the link below to set a new password:</p>
      <p><a href="#{url}">Reset Password</a></p>
      <p>Or copy and paste this URL into your browser:</p>
      <p>#{url}</p>
      <p>This link will expire in 24 hours.</p>
      <p>If you didn't request a password reset, please ignore this email and your password will remain unchanged.</p>
      """)
      |> text_body("""
      Password Reset Request

      We received a request to reset your password. Visit the link below to set a new password:

      #{url}

      This link will expire in 24 hours.

      If you didn't request a password reset, please ignore this email and your password will remain unchanged.
      """)

    deliver(email)
  end

  @doc """
  Deliver purchase confirmation email.
  """
  def deliver_purchase_confirmation(
        email,
        workspace_name,
        package_id,
        credits_added,
        new_balance,
        payment_id
      ) do
    # Format the timestamp
    timestamp = DateTime.utc_now() |> DateTime.to_string()

    # Format package display name
    package_display =
      case package_id do
        "basic" -> "Basic Package"
        "pro" -> "Professional Package"
        "enterprise" -> "Enterprise Package"
        other -> String.capitalize(other) <> " Package"
      end

    # Format numbers with thousand separators
    credits_formatted = format_number(credits_added)
    balance_formatted = format_number(new_balance)

    email_message =
      new()
      |> to({email, email})
      |> from({"Viral Expert", "noreply@viral.expert"})
      |> subject("Payment Confirmed - #{credits_formatted} Credits Added to #{workspace_name}")
      |> html_body("""
      <!DOCTYPE html>
      <html>
      <head>
        <style>
          body { font-family: Arial, sans-serif; line-height: 1.6; color: #333; }
          .container { max-width: 600px; margin: 0 auto; padding: 20px; }
          .header { background: linear-gradient(135deg, #667eea 0%, #764ba2 100%); color: white; padding: 30px; border-radius: 10px 10px 0 0; text-align: center; }
          .content { background: white; padding: 30px; border: 1px solid #e1e1e1; border-radius: 0 0 10px 10px; }
          .transaction-box { background: #f8f9fa; border: 1px solid #dee2e6; border-radius: 8px; padding: 20px; margin: 20px 0; }
          .transaction-row { display: flex; justify-content: space-between; padding: 10px 0; border-bottom: 1px solid #dee2e6; }
          .transaction-row:last-child { border-bottom: none; }
          .label { font-weight: bold; color: #495057; }
          .value { color: #212529; text-align: right; }
          .highlight { color: #28a745; font-size: 1.2em; font-weight: bold; }
          .button { display: inline-block; background: #667eea; color: white; padding: 12px 30px; text-decoration: none; border-radius: 5px; margin: 20px 0; }
          .footer { text-align: center; color: #6c757d; font-size: 0.9em; margin-top: 30px; padding-top: 20px; border-top: 1px solid #dee2e6; }
          .reference { background: #fff3cd; border: 1px solid #ffc107; border-radius: 5px; padding: 10px; margin: 20px 0; font-size: 0.9em; }
        </style>
      </head>
      <body>
        <div class="container">
          <div class="header">
            <h1 style="margin: 0;">Payment Confirmed! ✓</h1>
            <p style="margin: 10px 0 0 0; opacity: 0.9;">Thank you for your purchase</p>
          </div>
          <div class="content">
            <p>Hi there,</p>
            <p>Your payment has been successfully processed and your credits are now available.</p>

            <div class="transaction-box">
              <h3 style="margin: 0 0 15px 0; color: #495057;">Transaction Details</h3>
              <div class="transaction-row">
                <span class="label">Workspace:</span>
                <span class="value">#{workspace_name}</span>
              </div>
              <div class="transaction-row">
                <span class="label">Package:</span>
                <span class="value">#{package_display}</span>
              </div>
              <div class="transaction-row">
                <span class="label">Credits Purchased:</span>
                <span class="value highlight">+#{credits_formatted}</span>
              </div>
              <div class="transaction-row">
                <span class="label">New Balance:</span>
                <span class="value" style="font-weight: bold;">#{balance_formatted} credits</span>
              </div>
              <div class="transaction-row">
                <span class="label">Date:</span>
                <span class="value">#{timestamp}</span>
              </div>
            </div>

            <div class="reference">
              <strong>Payment Reference:</strong> #{payment_id}<br>
              <small>Keep this reference for your records</small>
            </div>

            <h3>What's Next?</h3>
            <p>Your credits are available immediately! You can now:</p>
            <ul>
              <li>Generate viral content predictions</li>
              <li>Analyze engagement metrics</li>
              <li>Access advanced AI features</li>
            </ul>

            <div style="text-align: center;">
              <a href="https://viral.expert" class="button">Go to Dashboard</a>
            </div>

            <div class="footer">
              <p>If you have any questions about this transaction, please contact our support team<br>
              and reference your Payment ID: <strong>#{payment_id}</strong></p>
              <p>Thank you for choosing Viral Expert!</p>
              <p style="margin-top: 20px;">
                <strong>Viral Expert</strong><br>
                <a href="https://viral.expert" style="color: #667eea;">viral.expert</a>
              </p>
            </div>
          </div>
        </div>
      </body>
      </html>
      """)
      |> text_body("""
      Payment Confirmation

      Your payment has been successfully processed.

      ========================================
      TRANSACTION DETAILS
      ========================================
      Workspace: #{workspace_name}
      Package: #{package_display}
      Credits Purchased: #{credits_formatted}
      New Balance: #{balance_formatted} credits
      Payment ID: #{payment_id}
      Date: #{timestamp}
      ========================================

      Your credits are available immediately and can be used to:
      - Generate viral content predictions
      - Analyze engagement metrics
      - Access advanced AI features

      Need help getting started? Visit:
      https://viral.expert

      If you have any questions about this transaction, please contact our support team
      and reference Payment ID: #{payment_id}

      Thank you for choosing Viral Expert!

      Best regards,
      The Viral Expert Team
      """)

    deliver(email_message)
  end

  # Helper function to format numbers with thousand separators
  defp format_number(number) when is_integer(number) do
    number
    |> Integer.to_string()
    |> String.graphemes()
    |> Enum.reverse()
    |> Enum.chunk_every(3)
    |> Enum.join(",")
    |> String.reverse()
  end

  defp format_number(number), do: to_string(number)
end
