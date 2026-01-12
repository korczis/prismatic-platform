#!/usr/bin/env elixir

# Test email sending in production
# Run: fly ssh console --app sparkline
# Then: ./bin/sparkline remote
# In IEx, paste this code:

import Swoosh.Email

# Create test email
email =
  new()
  |> to("linh.nguyen@futuretics.com")
  |> from({"Sparkline Test", "noreply@viral.expert"})
  |> subject("Test Email from Sparkline Production")
  |> text_body("This is a test email to verify Mailgun configuration is working correctly.")
  |> html_body("""
  <h2>Test Email</h2>
  <p>This is a test email from Sparkline production environment.</p>
  <p>If you receive this, Mailgun is configured correctly!</p>
  <p>Sent at: #{DateTime.utc_now() |> to_string()}</p>
  """)

# Send email
case Sparkline.Mailer.deliver(email) do
  {:ok, _result} ->
    IO.puts("✅ Test email sent successfully!")
    IO.puts("Check your inbox (and spam folder)")

  {:error, reason} ->
    IO.puts("❌ Failed to send test email")
    IO.puts("Error: #{inspect(reason)}")
    IO.puts("\nTroubleshooting:")
    IO.puts("1. Check MAILGUN_API_KEY is set")
    IO.puts("2. Check MAILGUN_DOMAIN is 'viral.expert'")
    IO.puts("3. Check MAILGUN_BASE_URL is 'https://api.eu.mailgun.net/v3'")
end

# Check current configuration
IO.puts("\n=== Current Email Configuration ===")
IO.inspect(Application.get_env(:sparkline, Sparkline.Mailer))
IO.puts("==================================\n")
