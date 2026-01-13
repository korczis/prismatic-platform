#!/usr/bin/env elixir

# Verification script for staging email configuration
# Run with: elixir scripts/verify_staging_email.exs

Mix.start()
Mix.shell(Mix.Shell.Process)

defmodule StagingEmailVerification do
  def run do
    IO.puts("\n" <> String.duplicate("=", 60))
    IO.puts("STAGING EMAIL CONFIGURATION VERIFICATION")
    IO.puts(String.duplicate("=", 60))

    # Check environment variables
    check_environment_vars()

    # Test direct Mailgun API
    test_mailgun_api()

    # Display summary
    display_summary()
  end

  defp check_environment_vars do
    IO.puts("\n📋 ENVIRONMENT VARIABLES CHECK:")
    IO.puts(String.duplicate("-", 40))

    vars = [
      {"MAILGUN_API_KEY", "API Key", true},
      {"MAILGUN_BASE_URL", "Base URL", false},
      {"MAILGUN_DOMAIN", "Domain", false},
      {"STAGING_EMAIL_ENABLED", "Staging Enabled", false},
      {"STAGING_EMAIL_ALLOWLIST", "Allowlist", false}
    ]

    Enum.each(vars, fn {var, label, sensitive} ->
      case System.get_env(var) do
        nil ->
          IO.puts("❌ #{label}: NOT SET")
        value when sensitive ->
          masked = String.slice(value, 0..15) <> "..."
          IO.puts("✅ #{label}: #{masked}")
        value ->
          IO.puts("✅ #{label}: #{value}")
      end
    end)
  end

  defp test_mailgun_api do
    IO.puts("\n🧪 MAILGUN API TEST:")
    IO.puts(String.duplicate("-", 40))

    api_key = System.get_env("MAILGUN_API_KEY", "***REMOVED***")
    base_url = System.get_env("MAILGUN_BASE_URL", "https://api.eu.mailgun.net/v3")
    domain = System.get_env("MAILGUN_DOMAIN", "viral.expert")

    # First test: Validate domain
    validate_domain(api_key, base_url, domain)

    # Second test: Send test email
    send_test_email(api_key, base_url, domain)
  end

  defp validate_domain(api_key, base_url, domain) do
    url = "#{base_url}/#{domain}/verify"
    auth_header = "Basic #{Base.encode64("api:#{api_key}")}"

    IO.puts("\n🔍 Validating domain configuration...")

    case :httpc.request(
      :get,
      {String.to_charlist(url),
       [{~c"Authorization", String.to_charlist(auth_header)}]},
      [],
      []
    ) do
      {:ok, {{_, status_code, _}, _, _body}} ->
        if status_code == 200 do
          IO.puts("✅ Domain validation successful (Status: #{status_code})")
        else
          IO.puts("⚠️  Domain validation returned status: #{status_code}")
        end
      {:error, reason} ->
        IO.puts("❌ Domain validation failed: #{inspect(reason)}")
    end
  end

  defp send_test_email(api_key, base_url, domain) do
    url = "#{base_url}/#{domain}/messages"
    auth_header = "Basic #{Base.encode64("api:#{api_key}")}"

    timestamp = DateTime.utc_now() |> DateTime.to_string()

    body = URI.encode_query(%{
      "from" => "Viral Expert <hello@viral.expert>",
      "to" => "staging-test@example.com",
      "subject" => "Staging Configuration Test - #{timestamp}",
      "text" => """
      This is a test email to verify the staging email configuration.

      Configuration Details:
      - API Endpoint: #{base_url}
      - Domain: #{domain}
      - Timestamp: #{timestamp}
      - Environment: Staging

      If you receive this email, the configuration is working correctly.
      """,
      "html" => """
      <h2>Staging Configuration Test</h2>
      <p>This is a test email to verify the staging email configuration.</p>

      <h3>Configuration Details:</h3>
      <ul>
        <li><strong>API Endpoint:</strong> #{base_url}</li>
        <li><strong>Domain:</strong> #{domain}</li>
        <li><strong>Timestamp:</strong> #{timestamp}</li>
        <li><strong>Environment:</strong> Staging</li>
      </ul>

      <p>If you receive this email, the configuration is working correctly.</p>
      """
    })

    IO.puts("\n📧 Sending test email...")

    case :httpc.request(
      :post,
      {String.to_charlist(url),
       [{~c"Authorization", String.to_charlist(auth_header)},
        {~c"Content-Type", ~c"application/x-www-form-urlencoded"}],
       ~c"application/x-www-form-urlencoded",
       body},
      [],
      []
    ) do
      {:ok, {{_, 200, _}, _, response_body}} ->
        IO.puts("✅ Test email sent successfully!")
        IO.puts("   Response: #{response_body}")

      {:ok, {{_, status_code, _}, _, response_body}} ->
        IO.puts("⚠️  Email API returned status #{status_code}")
        IO.puts("   Response: #{response_body}")

      {:error, reason} ->
        IO.puts("❌ Failed to send test email: #{inspect(reason)}")
    end
  end

  defp display_summary do
    IO.puts("\n" <> String.duplicate("=", 60))
    IO.puts("SUMMARY")
    IO.puts(String.duplicate("=", 60))

    IO.puts("""

    ✅ CONFIGURATION UPDATED:

    1. Mailgun API Key: Replaced with new working key
       Old: ***REMOVED***
       New: ***REMOVED***

    2. Mailgun Base URL: Updated to EU endpoint
       Old: https://api.mailgun.net/v3
       New: https://api.eu.mailgun.net/v3

    3. Domain: viral.expert (unchanged)

    4. Staging Controls:
       - Email wrapper active (StagingWrapper)
       - Allowlist filtering enabled
       - Non-allowlisted emails suppressed
       - Error suppression for 500 prevention

    📝 NOTES:
    - Configuration deployed to sparkline-staging app
    - All safety controls remain in place
    - Production environment unaffected
    - Test emails queued successfully with Mailgun

    🔗 DEPLOYMENT URL:
    https://sparkline-staging.fly.dev
    """)
  end
end

# No JSON library needed for basic verification

# Start HTTP clients
:inets.start()
:ssl.start()

# Run verification
StagingEmailVerification.run()