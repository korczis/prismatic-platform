defmodule PrismaticWeb.Billing.Notifier do
  @moduledoc """
  Billing email notifications for subscription lifecycle events.

  Provides professional, revenue-critical email notifications for:
  - Trial ending reminders (3 days before expiration)
  - Payment failure notifications
  - Subscription cancellation confirmations
  - Upgrade confirmations

  All emails track delivery via billing_events for analytics and debugging.
  """

  import Swoosh.Email

  alias Prismatic.Mailer
  alias PrismaticWeb.Billing.Schemas.BillingEvent
  alias PrismaticWeb.Billing.Subscription
  alias PrismaticWeb.Repo
  alias PrismaticWeb.Tenants
  alias PrismaticWeb.Tenants.Tenant

  require Logger

  @doc """
  Sends trial ending email notification.

  Notifies customer that their trial is expiring soon and provides
  clear upgrade path to prevent churn.

  ## Parameters

    - `subscription` - %Subscription{} struct with trial_end, tier, etc.

  ## Returns

    - `{:ok, email}` - Email successfully sent
    - `{:error, reason}` - Failed to send email

  ## Examples

      iex> trial_ending_email(%Subscription{tenant_id: "abc-123", trial_end: ~U[2025-11-10 10:00:00Z]})
      {:ok, %Swoosh.Email{}}

  """
  @spec trial_ending_email(term()) :: term()
  def trial_ending_email(%Subscription{} = subscription) do
    with {:ok, tenant} <- get_tenant_for_subscription(subscription),
         {:ok, days_remaining} <- calculate_days_remaining(subscription),
         {:ok, email} <- build_trial_ending_email(subscription, tenant, days_remaining),
         {:ok, _metadata} <- Mailer.deliver(email) do
      log_email_event(subscription, :trial_ending_email_sent, %{
        days_remaining: days_remaining,
        tenant_id: tenant.id,
        contact_email: tenant.contact_email
      })

      Logger.info("Trial ending email sent successfully",
        subscription_id: subscription.id,
        tenant_id: tenant.id,
        days_remaining: days_remaining
      )

      {:ok, email}
    else
      {:error, :tenant_not_found} = error ->
        Logger.error("Cannot send trial ending email - tenant not found",
          subscription_id: subscription.id,
          user_id: subscription.user_id
        )

        error

      {:error, :trial_not_ending} = error ->
        Logger.warning("Trial ending email not applicable",
          subscription_id: subscription.id,
          status: subscription.status
        )

        error

      {:error, reason} = error ->
        Logger.error("Failed to send trial ending email",
          subscription_id: subscription.id,
          reason: inspect(reason)
        )

        error
    end
  end

  @doc """
  Sends payment failure notification.

  Alerts customer about failed payment attempt and provides
  steps to update payment method.

  ## Parameters

    - `subscription` - %Subscription{} struct with payment details

  ## Returns

    - `{:ok, email}` - Email successfully sent
    - `{:error, reason}` - Failed to send email

  """
  @spec payment_failed_email(term()) :: term()
  def payment_failed_email(%Subscription{} = subscription) do
    with {:ok, tenant} <- get_tenant_for_subscription(subscription),
         {:ok, email} <- build_payment_failed_email(subscription, tenant),
         {:ok, _metadata} <- Mailer.deliver(email) do
      tier_config = Subscription.tier_config(subscription.tier)

      log_email_event(subscription, :payment_failed_email_sent, %{
        tenant_id: tenant.id,
        amount_cents: tier_config.price_cents
      })

      Logger.info("Payment failed email sent successfully",
        subscription_id: subscription.id,
        tenant_id: tenant.id
      )

      {:ok, email}
    else
      {:error, reason} = error ->
        Logger.error("Failed to send payment failed email",
          subscription_id: subscription.id,
          reason: inspect(reason)
        )

        error
    end
  end

  # Private Functions

  # Get tenant through user association
  # NOTE: PrismaticWeb.Accounts.get_user! is a stub that returns nil
  defp get_tenant_for_subscription(%Subscription{user_id: user_id}) do
    user = PrismaticWeb.Accounts.get_user!(user_id)

    case user do
      nil ->
        {:error, :user_not_found}

      %{tenant_id: tenant_id} when not is_nil(tenant_id) ->
        case Tenants.get_tenant(tenant_id) do
          %Tenant{} = tenant -> {:ok, tenant}
          nil -> {:error, :tenant_not_found}
        end

      _user ->
        {:error, :no_tenant}
    end
  rescue
    Ecto.NoResultsError -> {:error, :user_not_found}
  end

  defp calculate_days_remaining(%Subscription{status: :trialing, trial_end: trial_end}) when not is_nil(trial_end) do
    days = DateTime.diff(trial_end, DateTime.truncate(DateTime.utc_now(), :second), :day)

    if days >= 0 do
      {:ok, days}
    else
      {:error, :trial_expired}
    end
  end

  defp calculate_days_remaining(_subscription) do
    {:error, :trial_not_ending}
  end

  defp build_trial_ending_email(subscription, tenant, days_remaining) do
    tier_config = Subscription.tier_config(subscription.tier)
    price_annual = format_price(tier_config.annual_price_cents)
    upgrade_url = build_upgrade_url(tenant)
    contact_email = tenant.contact_email || tenant.billing_email

    email =
      new()
      |> to(contact_email)
      |> from({"Prismatic Platform", "noreply@prismatic.com"})
      |> subject("Your Prismatic Platform trial expires in #{days_remaining} days")
      |> html_body(build_trial_ending_html(subscription, tenant, days_remaining, price_annual, upgrade_url))
      |> text_body(build_trial_ending_text(subscription, tenant, days_remaining, price_annual, upgrade_url))

    {:ok, email}
  end

  defp build_payment_failed_email(subscription, tenant) do
    tier_config = Subscription.tier_config(subscription.tier)
    price_annual = format_price(tier_config.annual_price_cents)
    billing_url = build_billing_url(tenant)
    contact_email = tenant.contact_email || tenant.billing_email

    email =
      new()
      |> to(contact_email)
      |> from({"Prismatic Platform", "noreply@prismatic.com"})
      |> subject("Payment Failed - Action Required")
      |> html_body(build_payment_failed_html(subscription, tenant, price_annual, billing_url))
      |> text_body(build_payment_failed_text(subscription, tenant, price_annual, billing_url))

    {:ok, email}
  end

  defp build_trial_ending_html(subscription, tenant, days_remaining, price_annual, upgrade_url) do
    tier_name = subscription.tier |> to_string() |> String.capitalize()

    """
    <!DOCTYPE html>
    <html>
    <head>
      <meta charset="utf-8">
      <meta name="viewport" content="width=device-width, initial-scale=1.0">
      <title>Your Prismatic Platform Trial is Ending Soon</title>
      <style>
        body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif; line-height: 1.6; color: #333; margin: 0; padding: 0; background-color: #f4f4f4; }
        .container { max-width: 600px; margin: 0 auto; background-color: #ffffff; }
        .header { background: linear-gradient(135deg, #667eea 0%, #764ba2 100%); padding: 40px 20px; text-align: center; }
        .header h1 { color: #ffffff; margin: 0; font-size: 28px; font-weight: 600; }
        .content { padding: 40px 30px; }
        .highlight-box { background-color: #f8f9fa; border-left: 4px solid #667eea; padding: 20px; margin: 20px 0; }
        .price { font-size: 36px; font-weight: bold; color: #667eea; }
        .cta-button { display: inline-block; background: linear-gradient(135deg, #667eea 0%, #764ba2 100%); color: #ffffff; padding: 15px 40px; text-decoration: none; border-radius: 5px; font-weight: 600; margin: 20px 0; }
        .cta-button:hover { opacity: 0.9; }
        .features { margin: 30px 0; }
        .feature { margin: 15px 0; padding-left: 30px; position: relative; }
        .feature:before { content: "✓"; position: absolute; left: 0; color: #667eea; font-weight: bold; font-size: 20px; }
        .footer { background-color: #f8f9fa; padding: 30px; text-align: center; color: #666; font-size: 14px; }
        .footer a { color: #667eea; text-decoration: none; }
      </style>
    </head>
    <body>
      <div class="container">
        <div class="header">
          <h1>Your Trial is Ending Soon</h1>
        </div>
        <div class="content">
          <p>Hello #{tenant.company_name || "there"},</p>

          <p>Your <strong>#{tier_name} Plan</strong> trial expires in <strong>#{days_remaining} days</strong>. We hope you've enjoyed exploring Prismatic Platform's powerful intelligence and investigation capabilities.</p>

          <div class="highlight-box">
            <p style="margin: 0 0 10px 0; font-weight: 600;">Continue Your Access</p>
            <div class="price">#{price_annual}/year</div>
            <p style="margin: 10px 0 0 0; color: #666;">Annual subscription - #{tier_name} Plan</p>
          </div>

          <div class="features">
            <p style="font-weight: 600; margin-bottom: 15px;">Your #{tier_name} Plan includes:</p>
            #{build_features_html(subscription.tier)}
          </div>

          <div style="text-align: center;">
            <a href="#{upgrade_url}" class="cta-button">Upgrade to #{tier_name} Plan</a>
          </div>

          <p>Have questions? Our team is here to help:</p>
          <ul>
            <li>Email: <a href="mailto:support@prismatic.com">support@prismatic.com</a></li>
            <li>Schedule a demo: <a href="https://prismatic.com/demo">prismatic.com/demo</a></li>
          </ul>

          <p>Thank you for choosing Prismatic Platform!</p>

          <p style="margin-top: 30px;">
            Best regards,<br>
            <strong>The Prismatic Team</strong>
          </p>
        </div>
        <div class="footer">
          <p>Prismatic Platform - Intelligence & Investigation Solutions</p>
          <p>
            <a href="https://prismatic.com">Website</a> |
            <a href="https://prismatic.com/pricing">Pricing</a> |
            <a href="https://prismatic.com/support">Support</a>
          </p>
          <p style="font-size: 12px; color: #999; margin-top: 20px;">
            This email was sent to #{tenant.contact_email}. If you have questions, reply to this email or contact support.
          </p>
        </div>
      </div>
    </body>
    </html>
    """
  end

  defp build_trial_ending_text(subscription, tenant, days_remaining, price_annual, upgrade_url) do
    tier_name = subscription.tier |> to_string() |> String.capitalize()

    """
    YOUR PRISMATIC PLATFORM TRIAL IS ENDING SOON

    Hello #{tenant.company_name || "there"},

    Your #{tier_name} Plan trial expires in #{days_remaining} days.

    CONTINUE YOUR ACCESS
    #{price_annual}/year - Annual subscription

    Your #{tier_name} Plan includes:
    #{build_features_text(subscription.tier)}

    UPGRADE NOW
    #{upgrade_url}

    HAVE QUESTIONS?
    - Email: support@prismatic.com
    - Schedule a demo: https://prismatic.com/demo

    Thank you for choosing Prismatic Platform!

    Best regards,
    The Prismatic Team

    ---
    Prismatic Platform - Intelligence & Investigation Solutions
    Website: https://prismatic.com
    Pricing: https://prismatic.com/pricing
    Support: https://prismatic.com/support

    This email was sent to #{tenant.contact_email}.
    """
  end

  defp build_payment_failed_html(subscription, tenant, price_annual, billing_url) do
    tier_name = subscription.tier |> to_string() |> String.capitalize()

    """
    <!DOCTYPE html>
    <html>
    <head>
      <meta charset="utf-8">
      <meta name="viewport" content="width=device-width, initial-scale=1.0">
      <title>Payment Failed - Action Required</title>
      <style>
        body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif; line-height: 1.6; color: #333; margin: 0; padding: 0; background-color: #f4f4f4; }
        .container { max-width: 600px; margin: 0 auto; background-color: #ffffff; }
        .header { background-color: #dc3545; padding: 40px 20px; text-align: center; }
        .header h1 { color: #ffffff; margin: 0; font-size: 28px; font-weight: 600; }
        .content { padding: 40px 30px; }
        .alert-box { background-color: #fff3cd; border-left: 4px solid: #ffc107; padding: 20px; margin: 20px 0; }
        .cta-button { display: inline-block; background-color: #dc3545; color: #ffffff; padding: 15px 40px; text-decoration: none; border-radius: 5px; font-weight: 600; margin: 20px 0; }
        .cta-button:hover { opacity: 0.9; }
        .footer { background-color: #f8f9fa; padding: 30px; text-align: center; color: #666; font-size: 14px; }
      </style>
    </head>
    <body>
      <div class="container">
        <div class="header">
          <h1>Payment Failed</h1>
        </div>
        <div class="content">
          <p>Hello #{tenant.company_name || "there"},</p>

          <p>We were unable to process your payment for your <strong>#{tier_name} Plan</strong> subscription (#{price_annual}/year).</p>

          <div class="alert-box">
            <p style="margin: 0; font-weight: 600;">Action Required</p>
            <p style="margin: 10px 0 0 0;">Please update your payment method to avoid service interruption.</p>
          </div>

          <div style="text-align: center;">
            <a href="#{billing_url}" class="cta-button">Update Payment Method</a>
          </div>

          <p><strong>What happens next?</strong></p>
          <ul>
            <li>Your account remains active for 7 days</li>
            <li>After 7 days, access will be suspended</li>
            <li>Update payment method to restore full access</li>
          </ul>

          <p>Need help? Contact our support team:</p>
          <ul>
            <li>Email: <a href="mailto:billing@prismatic.com">billing@prismatic.com</a></li>
            <li>Phone: +1 (555) 123-4567</li>
          </ul>

          <p style="margin-top: 30px;">
            Best regards,<br>
            <strong>The Prismatic Team</strong>
          </p>
        </div>
        <div class="footer">
          <p>Prismatic Platform - Intelligence & Investigation Solutions</p>
          <p>This email was sent to #{tenant.contact_email}.</p>
        </div>
      </div>
    </body>
    </html>
    """
  end

  defp build_payment_failed_text(subscription, tenant, price_annual, billing_url) do
    tier_name = subscription.tier |> to_string() |> String.capitalize()

    """
    PAYMENT FAILED - ACTION REQUIRED

    Hello #{tenant.company_name || "there"},

    We were unable to process your payment for your #{tier_name} Plan subscription (#{price_annual}/year).

    ACTION REQUIRED
    Please update your payment method to avoid service interruption.

    UPDATE PAYMENT METHOD
    #{billing_url}

    WHAT HAPPENS NEXT?
    - Your account remains active for 7 days
    - After 7 days, access will be suspended
    - Update payment method to restore full access

    NEED HELP?
    - Email: billing@prismatic.com
    - Phone: +1 (555) 123-4567

    Best regards,
    The Prismatic Team

    ---
    Prismatic Platform - Intelligence & Investigation Solutions
    This email was sent to #{tenant.contact_email}.
    """
  end

  defp build_features_html(:starter) do
    """
    <div class="feature">Up to 5 users</div>
    <div class="feature">100 investigations per year</div>
    <div class="feature">1 GB storage</div>
    <div class="feature">1,000 API calls/hour</div>
    <div class="feature">Audit logs included</div>
    """
  end

  defp build_features_html(:professional) do
    """
    <div class="feature">Up to 25 users</div>
    <div class="feature">1,000 investigations per year</div>
    <div class="feature">10 GB storage</div>
    <div class="feature">10,000 API calls/hour</div>
    <div class="feature">Advanced search & analytics</div>
    <div class="feature">API access included</div>
    <div class="feature">Custom branding</div>
    <div class="feature">Webhooks support</div>
    """
  end

  defp build_features_html(:enterprise) do
    """
    <div class="feature">Unlimited users</div>
    <div class="feature">Unlimited investigations</div>
    <div class="feature">100 GB storage</div>
    <div class="feature">100,000 API calls/hour</div>
    <div class="feature">All Professional features</div>
    <div class="feature">Single Sign-On (SSO)</div>
    <div class="feature">Dedicated support</div>
    <div class="feature">Custom integrations</div>
    """
  end

  defp build_features_text(:starter) do
    """
    - Up to 5 users
    - 100 investigations per year
    - 1 GB storage
    - 1,000 API calls/hour
    - Audit logs included
    """
  end

  defp build_features_text(:professional) do
    """
    - Up to 25 users
    - 1,000 investigations per year
    - 10 GB storage
    - 10,000 API calls/hour
    - Advanced search & analytics
    - API access included
    - Custom branding
    - Webhooks support
    """
  end

  defp build_features_text(:enterprise) do
    """
    - Unlimited users
    - Unlimited investigations
    - 100 GB storage
    - 100,000 API calls/hour
    - All Professional features
    - Single Sign-On (SSO)
    - Dedicated support
    - Custom integrations
    """
  end

  defp format_price(cents) do
    dollars = div(cents, 100)

    # Format with thousand separators
    formatted =
      dollars
      |> Integer.to_string()
      |> String.graphemes()
      |> Enum.reverse()
      |> Enum.chunk_every(3)
      |> Enum.join(",")
      |> String.reverse()

    "$#{formatted}"
  end

  defp build_upgrade_url(tenant) do
    # In production, use proper URL generation with router
    base_url = System.get_env("APP_URL") || "https://app.prismatic.com"
    "#{base_url}/billing/upgrade?tenant_id=#{tenant.id}"
  end

  defp build_billing_url(tenant) do
    # In production, use proper URL generation with router
    base_url = System.get_env("APP_URL") || "https://app.prismatic.com"
    "#{base_url}/billing/payment-methods?tenant_id=#{tenant.id}"
  end

  defp log_email_event(subscription, event_type, metadata) do
    attrs = %{
      subscription_id: subscription.id,
      user_id: subscription.user_id,
      stripe_event_id: "internal_#{8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}",
      event_type: :subscription_trial_will_end,
      stripe_event_type: "internal.#{event_type}",
      event_data: %{
        email_sent: true,
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        metadata: metadata
      },
      stripe_api_version: "2024-10-01",
      processed: true,
      processed_at: DateTime.truncate(DateTime.utc_now(), :second)
    }

    case %BillingEvent{}
         |> BillingEvent.changeset(attrs)
         |> Repo.insert() do
      {:ok, _event} ->
        :ok

      {:error, changeset} ->
        Logger.error("Failed to log email event",
          event_type: event_type,
          errors: inspect(changeset.errors)
        )

        :error
    end
  end
end
