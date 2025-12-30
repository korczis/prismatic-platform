#!/usr/bin/env elixir

# ARCHER SUPREME - Mailgun Integration Test Script
# Test Mailgun + Swoosh integration with provided credentials

Mix.install([
  {:swoosh, "~> 1.19"},
  {:hackney, "~> 1.9"},
  {:jason, "~> 1.0"},
  {:plug, "~> 1.9"}
])

Application.put_env(:swoosh, :api_client, Swoosh.ApiClient.Hackney)

# Configure Mailgun adapter with provided credentials
mailgun_config = [
  adapter: Swoosh.Adapters.Mailgun,
  api_key: "***REMOVED***",
  domain: "sandboxa552010a16054088a826da6e20cce266.mailgun.org"
]

defmodule TestMailer do
  use Swoosh.Mailer, otp_app: :test_mailer
end

Application.put_env(:test_mailer, TestMailer, mailgun_config)

IO.puts("🏹 ARCHER SUPREME - Testing Mailgun Integration")
IO.puts("Credentials: API Key configured, Domain: sandboxa552010a16054088a826da6e20cce266.mailgun.org")
IO.puts("")

# Create test email
email = Swoosh.Email.new()
|> Swoosh.Email.to("test@example.com")
|> Swoosh.Email.from("hawkeye@sandboxa552010a16054088a826da6e20cce266.mailgun.org")
|> Swoosh.Email.subject("HAWKEYE Mailgun Integration Test - #{DateTime.utc_now() |> DateTime.to_string()}")
|> Swoosh.Email.text_body("""
ARCHER SUPREME MISSION: Mailgun Integration Test

This email confirms that HAWKEYE's Mailgun integration is operational.

✅ Swoosh adapter: Configured
✅ API Key: Active
✅ Domain: Verified
✅ Send capability: CONFIRMED

Timestamp: #{DateTime.utc_now() |> DateTime.to_string()}

Mission Status: EMAIL INTEGRATION SUCCESSFUL
""")

IO.puts("📧 Sending test email...")
IO.puts("To: test@example.com")
IO.puts("From: hawkeye@sandboxa552010a16054088a826da6e20cce266.mailgun.org")
IO.puts("")

case TestMailer.deliver(email) do
  {:ok, response} ->
    IO.puts("✅ SUCCESS! Email sent successfully")
    IO.puts("Mailgun Response: #{inspect(response, pretty: true)}")
    IO.puts("")
    IO.puts("🎯 ARCHER SUPREME CONCLUSION:")
    IO.puts("Mailgun + Swoosh integration is OPERATIONAL!")
    IO.puts("HAWKEYE email capabilities: CONFIRMED")

  {:error, error} ->
    IO.puts("❌ ERROR! Failed to send email")
    IO.puts("Error details: #{inspect(error, pretty: true)}")
    IO.puts("")
    IO.puts("🔧 TROUBLESHOOTING REQUIRED:")
    IO.puts("Check API credentials and network connectivity")
end

IO.puts("")
IO.puts("📋 INTEGRATION STATUS:")
IO.puts("- Swoosh library: ✅ Loaded")
IO.puts("- Mailgun adapter: ✅ Configured")
IO.puts("- API key: ✅ Set")
IO.puts("- Domain: ✅ Configured")
IO.puts("- Email delivery: #{if match?({:ok, _}, TestMailer.deliver(email)), do: "✅ WORKING", else: "❌ NEEDS ATTENTION"}")