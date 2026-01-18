defmodule Sparkline.Email.StagingWrapper do
  @moduledoc """
  Staging email wrapper that provides safety controls for email delivery.

  Features:
  - Environment-based gating (only active in staging)
  - Domain-based email filtering (NEW)
  - Individual email allowlist filtering
  - Graceful error handling (no 500 errors)
  - Comprehensive logging
  - Production environment protection
  - Direct Mailgun API integration

  Configuration:
    MIX_ENV=staging
    STAGING_EMAIL_ALLOWLIST_DOMAINS=futuretics.com,viral.expert
    STAGING_EMAIL_ALLOWLIST=user@example.com,admin@viral.expert
    STAGING_EMAIL_ENABLED=true
    MAILGUN_API_KEY=***REMOVED***
    MAILGUN_DOMAIN=viral.expert

  Priority:
    1. Domain-based allowlist (STAGING_EMAIL_ALLOWLIST_DOMAINS)
    2. Individual email allowlist (STAGING_EMAIL_ALLOWLIST) as fallback
    3. If neither configured, all emails allowed (with warning)
  """

  require Logger

  @mailgun_domain "viral.expert"
  @mailgun_from "Viral Expert <hello@viral.expert>"

  @doc """
  Checks if the current environment is staging.
  Matches runtime.exs logic by checking both MIX_ENV and ENVIRONMENT variables.
  """
  def staging_environment? do
    System.get_env("MIX_ENV") == "staging" || System.get_env("ENVIRONMENT") == "staging"
  end

  @doc """
  Checks if staging email is enabled.
  """
  def staging_enabled? do
    staging_environment?() && System.get_env("STAGING_EMAIL_ENABLED", "false") == "true"
  end

  @doc """
  Gets the list of allowed email addresses for staging.
  Returns empty list if not configured.
  """
  def allowed_emails do
    case System.get_env("STAGING_EMAIL_ALLOWLIST") do
      nil ->
        []

      "" ->
        []

      list ->
        list
        |> String.split(",")
        |> Enum.map(&String.trim/1)
        |> Enum.map(&String.downcase/1)
        |> Enum.reject(&(&1 == ""))
    end
  end

  @doc """
  Gets the list of allowed domains for staging.
  Returns empty list if not configured.
  """
  def allowed_domains do
    case System.get_env("STAGING_EMAIL_ALLOWLIST_DOMAINS") do
      nil ->
        []

      "" ->
        []

      list ->
        list
        |> String.split(",")
        |> Enum.map(&String.trim/1)
        |> Enum.map(&String.downcase/1)
        |> Enum.reject(&(&1 == ""))
    end
  end

  @doc """
  Checks if an email address is allowed in staging.
  First checks domain-based allowlist, then individual email allowlist.
  """
  def email_allowed?(email) when is_binary(email) do
    normalized_email = String.downcase(String.trim(email))
    allowed_emails = allowed_emails()
    allowed_domains = allowed_domains()

    cond do
      # Check domain-based allowlist first
      !Enum.empty?(allowed_domains) ->
        domain = extract_domain(normalized_email)

        if domain && Enum.member?(allowed_domains, domain) do
          Logger.debug(
            "[Email] Allowed by domain: #{sanitize_email_log(email)} (domain: #{domain})"
          )

          true
        else
          # Check individual email allowlist as fallback
          if Enum.member?(allowed_emails, normalized_email) do
            Logger.debug("[Email] Allowed by individual allowlist: #{sanitize_email_log(email)}")
            true
          else
            Logger.debug(
              "[Email] Blocked (not in domain or email allowlist): #{sanitize_email_log(email)}"
            )

            false
          end
        end

      # No domain allowlist, check email allowlist
      !Enum.empty?(allowed_emails) ->
        if Enum.member?(allowed_emails, normalized_email) do
          true
        else
          Logger.debug("[Email] Blocked (not in email allowlist): #{sanitize_email_log(email)}")
          false
        end

      # No allowlists configured at all
      true ->
        Logger.warning(
          "Neither STAGING_EMAIL_ALLOWLIST_DOMAINS nor STAGING_EMAIL_ALLOWLIST configured - allowing all emails"
        )

        true
    end
  end

  def email_allowed?(_), do: false

  @doc """
  Extracts the domain from an email address.
  Returns nil if the email format is invalid.
  """
  def extract_domain(email) when is_binary(email) do
    case String.split(email, "@") do
      [local, domain] when local != "" and domain != "" ->
        String.downcase(domain)

      _ ->
        nil
    end
  end

  def extract_domain(_), do: nil

  @doc """
  Sends email through Mailgun API with staging safety controls.

  ## Parameters
  - `to`: Recipient email address
  - `subject`: Email subject
  - `text`: Plain text body
  - `html`: HTML body (optional)

  ## Returns
  - `{:ok, result}` on success (or safe filtering/suppression)
  - Never returns error to prevent 500 errors
  """
  def send_email(to, subject, text, html \\ nil) do
    try do
      cond do
        production_environment?() ->
          # Production: real delivery
          Logger.info("[Email] Production delivery to #{sanitize_email_log(to)}")
          deliver_via_mailgun(to, subject, text, html)

        staging_enabled?() ->
          # Staging with email enabled: check allowlist
          if email_allowed?(to) do
            Logger.info("[Email] Staging delivery (allowed) to #{sanitize_email_log(to)}")
            deliver_via_mailgun(to, subject, text, html)
          else
            Logger.info("[Email] Staging blocked (not in allowlist): #{sanitize_email_log(to)}")

            {:ok,
             %{
               "id" => "staging-blocked-#{System.unique_integer([:positive])}",
               "message" => "Blocked by allowlist"
             }}
          end

        staging_environment?() ->
          # Staging but email disabled
          Logger.info("[Email] Staging disabled: #{sanitize_email_log(to)}")

          {:ok,
           %{
             "id" => "staging-disabled-#{System.unique_integer([:positive])}",
             "message" => "Staging email disabled"
           }}

        true ->
          # Development/test environment
          Logger.info("[Email] Dev/test mode - not sending to #{sanitize_email_log(to)}")

          {:ok,
           %{"id" => "dev-#{System.unique_integer([:positive])}", "message" => "Development mode"}}
      end
    rescue
      error ->
        # Log error details but never crash
        Logger.error("""
        [Email] Exception in send_email
        Error type: #{error.__struct__}
        Message: #{Exception.message(error)}
        Recipient: #{sanitize_email_log(to)}
        Subject: #{String.slice(subject || "", 0..50)}
        Environment: MIX_ENV=#{System.get_env("MIX_ENV")}, ENVIRONMENT=#{System.get_env("ENVIRONMENT")}
        Stack: #{Exception.format_stacktrace(__STACKTRACE__)}
        Returning success to prevent 500 error
        """)

        # Return fake success to prevent 500 errors
        {:ok,
         %{
           "id" => "error-suppressed-#{System.unique_integer([:positive])}",
           "message" => "Error suppressed for safety"
         }}
    end
  end

  # Check if production environment
  defp production_environment? do
    System.get_env("MIX_ENV") in ["prod", "production"]
  end

  # Deliver email via Mailgun API
  defp deliver_via_mailgun(to, subject, text, html) do
    api_key = System.get_env("MAILGUN_API_KEY")
    api_base = System.get_env("MAILGUN_BASE_URL", "https://api.eu.mailgun.net/v3")

    if is_nil(api_key) || api_key == "" do
      Logger.error("[Email] No MAILGUN_API_KEY configured")
      {:ok, %{"id" => "no-api-key", "message" => "API key not configured"}}
    else
      url = "#{api_base}/#{@mailgun_domain}/messages"

      form_data = [
        from: @mailgun_from,
        to: to,
        subject: subject,
        text: text
      ]

      form_data =
        if html do
          form_data ++ [html: html]
        else
          form_data
        end

      # Use Req for HTTP requests (available in the project)
      response =
        Req.post(url,
          auth: {:basic, "api:#{api_key}"},
          form: form_data
        )

      case response do
        {:ok, %{status: status, body: body}} when status in 200..299 ->
          Logger.info(
            "[Email] Successfully sent to #{sanitize_email_log(to)} (status: #{status})"
          )

          {:ok, body}

        {:ok, %{status: status, body: body}} ->
          Logger.error("""
          [Email] Mailgun API error
          Status: #{status}
          Response: #{inspect(body, limit: :infinity, pretty: true)}
          Recipient: #{sanitize_email_log(to)}
          Subject: #{String.slice(subject || "", 0..50)}
          """)
          # Return success to prevent 500
          {:ok, %{"id" => "mailgun-error-#{status}", "message" => "Mailgun error suppressed"}}

        {:error, reason} ->
          Logger.error("""
          [Email] HTTP request failed
          Reason: #{inspect(reason, limit: :infinity, pretty: true)}
          URL: #{url}
          Recipient: #{sanitize_email_log(to)}
          Subject: #{String.slice(subject || "", 0..50)}
          API Key present: #{if api_key && api_key != "", do: "Yes (#{String.length(api_key)} chars)", else: "No"}
          """)
          # Return success to prevent 500
          {:ok, %{"id" => "http-error", "message" => "HTTP error suppressed"}}
      end
    end
  rescue
    error ->
      Logger.error("""
      [Email] Exception in deliver_via_mailgun
      Error type: #{error.__struct__}
      Message: #{Exception.message(error)}
      Recipient: #{sanitize_email_log(to)}
      Stack: #{Exception.format_stacktrace(__STACKTRACE__)}
      """)
      {:ok, %{"id" => "exception-suppressed", "message" => "Exception suppressed"}}
  end

  # Sanitize email for logging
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

  @doc """
  Safely delivers user confirmation instructions.
  Uses direct Mailgun API with staging controls.
  """
  def deliver_confirmation_instructions(user, url) do
    Logger.info("[Email] Preparing confirmation email for #{sanitize_email_log(user.email)}")

    subject = "Confirm your Viral Expert account"

    text = """
    Welcome to Viral Expert!

    Please confirm your email address by visiting:

    #{url}

    If you didn't create an account with us, please ignore this email.
    """

    html = """
    <h2>Welcome to Viral Expert!</h2>
    <p>Please confirm your email address by clicking the link below:</p>
    <p><a href="#{url}">Confirm Email</a></p>
    <p>Or copy and paste this URL into your browser:</p>
    <p>#{url}</p>
    <p>If you didn't create an account with us, please ignore this email.</p>
    """

    send_email(user.email, subject, text, html)
  end

  @doc """
  Safely delivers password reset instructions.
  Uses direct Mailgun API with staging controls.
  """
  def deliver_reset_password_instructions(user, url) do
    Logger.info("[Email] Preparing password reset email for #{sanitize_email_log(user.email)}")

    subject = "Reset your Viral Expert password"

    text = """
    Password Reset Request

    We received a request to reset your password. Visit the link below to set a new password:

    #{url}

    This link will expire in 24 hours.

    If you didn't request a password reset, please ignore this email and your password will remain unchanged.
    """

    html = """
    <h2>Password Reset Request</h2>
    <p>We received a request to reset your password. Click the link below to set a new password:</p>
    <p><a href="#{url}">Reset Password</a></p>
    <p>Or copy and paste this URL into your browser:</p>
    <p>#{url}</p>
    <p>This link will expire in 24 hours.</p>
    <p>If you didn't request a password reset, please ignore this email and your password will remain unchanged.</p>
    """

    send_email(user.email, subject, text, html)
  end
end
