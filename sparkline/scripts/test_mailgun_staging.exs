#!/usr/bin/env elixir

# Test script to verify Mailgun configuration in staging
# Run with: elixir scripts/test_mailgun_staging.exs

Mix.start()
Mix.shell(Mix.Shell.Process)

defmodule MailgunTest do
  def test_configuration do
    # Set staging environment
    System.put_env("ENVIRONMENT", "staging")
    System.put_env("MAILGUN_API_KEY", "***REMOVED***")
    System.put_env("MAILGUN_BASE_URL", "https://api.eu.mailgun.net/v3")
    System.put_env("MAILGUN_DOMAIN", "viral.expert")
    System.put_env("STAGING_EMAIL_ENABLED", "true")
    System.put_env("STAGING_EMAIL_ALLOWLIST", "test@example.com")

    IO.puts("Testing Mailgun configuration for staging...")
    IO.puts("=========================================")
    IO.puts("API Key: #{String.slice(System.get_env("MAILGUN_API_KEY"), 0..20)}...")
    IO.puts("Base URL: #{System.get_env("MAILGUN_BASE_URL")}")
    IO.puts("Domain: #{System.get_env("MAILGUN_DOMAIN")}")
    IO.puts("")

    # Test direct API call
    api_key = System.get_env("MAILGUN_API_KEY")
    base_url = System.get_env("MAILGUN_BASE_URL")
    domain = System.get_env("MAILGUN_DOMAIN")

    url = "#{base_url}/#{domain}/messages"

    auth_header = "Basic #{Base.encode64("api:#{api_key}")}"

    body = URI.encode_query(%{
      "from" => "Viral Expert <hello@viral.expert>",
      "to" => "test@example.com",
      "subject" => "Staging Test - Configuration Verified",
      "text" => "This is a test email from staging environment. Configuration successful!"
    })

    IO.puts("Testing API endpoint: #{url}")
    IO.puts("")

    case :httpc.request(
      :post,
      {String.to_charlist(url),
       [{'Authorization', String.to_charlist(auth_header)},
        {'Content-Type', 'application/x-www-form-urlencoded'}],
       'application/x-www-form-urlencoded',
       body},
      [],
      []
    ) do
      {:ok, {{_, status_code, _}, _headers, response_body}} ->
        IO.puts("Response Status: #{status_code}")
        IO.puts("Response: #{response_body}")

        if status_code == 200 do
          IO.puts("\n✅ SUCCESS: Email configuration is working!")
          IO.puts("The new API key and EU endpoint are properly configured.")
        else
          IO.puts("\n⚠️  WARNING: Unexpected status code, but API is responding")
        end

      {:error, reason} ->
        IO.puts("❌ ERROR: #{inspect(reason)}")
        IO.puts("Failed to connect to Mailgun API")
    end
  end
end

# Start inets for HTTP client
:inets.start()
:ssl.start()

MailgunTest.test_configuration()