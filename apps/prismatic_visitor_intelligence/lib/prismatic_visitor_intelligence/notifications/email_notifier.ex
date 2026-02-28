defmodule PrismaticVisitorIntelligence.Notifications.EmailNotifier do
  @moduledoc """
  Email notification service for Hawkeye visitor intelligence events.

  Sends transactional emails for key events like enrichment completion,
  high-value visitor alerts, and system notifications.
  """

  require Logger
  import Swoosh.Email

  @doc """
  Send enrichment completion notification email.

  Sends a plain-text email when visitor enrichment is completed,
  including a summary of the enriched data.

  ## Parameters
    - to_email: Recipient email address
    - visitor_data: Map containing visitor enrichment data
    - options: Additional options (workspace_id, user_name, etc.)

  ## Returns
    - {:ok, email} on success
    - {:error, reason} on failure (but doesn't break enrichment flow)
  """
  @spec send_enrichment_complete(String.t(), map(), keyword()) :: {:ok, map()} | {:error, term()}
  def send_enrichment_complete(to_email, visitor_data, options \\ []) do
    workspace_id = Keyword.get(options, :workspace_id, "default")
    user_name = Keyword.get(options, :user_name)

    # Extract key information from visitor data
    ip_address = get_in(visitor_data, [:ip_info, :ip]) || Map.get(visitor_data, :ip) || "Unknown IP"
    city = get_in(visitor_data, [:ip_info, :city]) || "Unknown"
    country = get_in(visitor_data, [:ip_info, :country]) || "Unknown"
    company_name = get_in(visitor_data, [:company, :name]) || "Unknown Company"
    company_domain = get_in(visitor_data, [:company, :domain]) || "N/A"
    enrichment_timestamp = Map.get(visitor_data, :enriched_at) || DateTime.utc_now()

    # Format timestamp
    formatted_timestamp = format_timestamp(enrichment_timestamp)

    # Build email body
    email_body = build_enrichment_email_body(%{
      ip_address: ip_address,
      city: city,
      country: country,
      company_name: company_name,
      company_domain: company_domain,
      timestamp: formatted_timestamp,
      workspace_id: workspace_id,
      user_name: user_name
    })

    # Create and send email
    email =
      new()
      |> to({user_name || to_email, to_email})
      |> from({"Hawkeye System", sender_email()})
      |> subject("[Hawkeye] Visitor Enrichment Complete - #{company_name}")
      |> text_body(email_body)

    # Send with graceful error handling
    case deliver_email(email) do
      {:ok, _} = success ->
        Logger.info("Enrichment complete email sent to #{to_email} for visitor #{ip_address}")
        success

      {:error, reason} = error ->
        # Log error but don't fail the enrichment process
        Logger.warning("Failed to send enrichment email to #{to_email}: #{inspect(reason)}")
        error
    end
  rescue
    exception ->
      # Never break enrichment flow due to email issues
      Logger.error("Exception sending enrichment email: #{inspect(exception)}")
      {:error, :email_exception}
  end

  @doc """
  Send high-value visitor alert email.

  Sends immediate notification when a high-value visitor is detected.
  """
  @spec send_high_value_alert(String.t(), map(), keyword()) :: {:ok, map()} | {:error, term()}
  def send_high_value_alert(to_email, visitor_data, options \\ []) do
    company_name = get_in(visitor_data, [:company, :name]) || "Unknown Company"
    score = Map.get(visitor_data, :score) || 0

    email =
      new()
      |> to(to_email)
      |> from({"Hawkeye Alerts", sender_email()})
      |> subject("[Hawkeye Alert] High-Value Visitor: #{company_name} (Score: #{score})")
      |> text_body(build_alert_email_body(visitor_data, options))

    deliver_email(email)
  rescue
    exception ->
      Logger.error("Exception sending alert email: #{inspect(exception)}")
      {:error, :email_exception}
  end

  # Private functions

  defp deliver_email(email) do
    # Use the configured mailer adapter
    Prismatic.Mailer.deliver(email)
  end

  defp sender_email do
    System.get_env("HAWKEYE_SENDER_EMAIL") ||
    "hawkeye@#{System.get_env("MAILGUN_DOMAIN") || "prismatic.app"}"
  end

  defp build_enrichment_email_body(data) do
    """
    Visitor Enrichment Complete
    ============================

    Enrichment Details:
    -------------------
    IP Address: #{data.ip_address}
    Location: #{data.city}, #{data.country}
    Company: #{data.company_name}
    Domain: #{data.company_domain}

    Metadata:
    ---------
    Workspace: #{data.workspace_id}
    #{if data.user_name, do: "User: #{data.user_name}\n", else: ""}Timestamp: #{data.timestamp}

    Actions:
    --------
    View in Dashboard: #{dashboard_url(data.workspace_id)}
    Export Data: #{export_url(data.workspace_id)}

    ---
    This is an automated notification from Hawkeye Visitor Intelligence.
    To manage your notification preferences, visit your account settings.
    """
  end

  defp build_alert_email_body(visitor_data, _options) do
    """
    HIGH-VALUE VISITOR ALERT
    ========================

    A high-value visitor has been detected on your site.

    Visitor Details:
    ---------------
    Company: #{get_in(visitor_data, [:company, :name]) || "Unknown"}
    Score: #{Map.get(visitor_data, :score) || 0}
    Location: #{get_in(visitor_data, [:ip_info, :city])}, #{get_in(visitor_data, [:ip_info, :country])}
    Time: #{format_timestamp(DateTime.utc_now())}

    Take Action:
    -----------
    View visitor details in your dashboard for engagement opportunities.

    ---
    Hawkeye Visitor Intelligence
    """
  end

  defp format_timestamp(%DateTime{} = dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S UTC")
  end

  defp format_timestamp(_), do: "N/A"

  defp dashboard_url(workspace_id) do
    base_url = System.get_env("HAWKEYE_BASE_URL") || "https://prismatic.app"
    "#{base_url}/hawkeye/workspaces/#{workspace_id}/visitors"
  end

  defp export_url(workspace_id) do
    base_url = System.get_env("HAWKEYE_BASE_URL") || "https://prismatic.app"
    "#{base_url}/hawkeye/workspaces/#{workspace_id}/export"
  end
end
