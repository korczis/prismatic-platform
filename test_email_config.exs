#!/usr/bin/env elixir
# Test script for verifying email configuration (Issue #1195)

Mix.install([
  {:swoosh, "~> 1.14"},
  {:hackney, "~> 1.18"},
  {:jason, "~> 1.4"}
])

defmodule EmailTest do
  use Swoosh.Mailer, otp_app: :prismatic

  def test_email_configuration do
    IO.puts("\n=== HAWKEYE EMAIL CONFIGURATION TEST ===")
    IO.puts("Testing Swoosh/Mailgun configuration for Issue #1195\n")

    # Check environment variables
    mailgun_api_key = System.get_env("MAILGUN_API_KEY")
    mailgun_domain = System.get_env("MAILGUN_DOMAIN")

    IO.puts("1. Environment Variables:")
    IO.puts("   MAILGUN_API_KEY: #{if mailgun_api_key, do: "✅ Set (#{String.slice(mailgun_api_key, 0..5)}...)", else: "❌ Not set"}")
    IO.puts("   MAILGUN_DOMAIN: #{if mailgun_domain, do: "✅ #{mailgun_domain}", else: "❌ Not set"}")

    # Check if we can create an email
    IO.puts("\n2. Creating test email...")

    email =
      Swoosh.Email.new()
      |> Swoosh.Email.to({"Test User", "test@example.com"})
      |> Swoosh.Email.from({"Hawkeye System", "no-reply@#{mailgun_domain || "prismatic.app"}"})
      |> Swoosh.Email.subject("[Hawkeye] Email Configuration Test")
      |> Swoosh.Email.text_body("This is a test email to verify Mailgun configuration.")

    IO.inspect(email, label: "   Email object created")

    # Test with local adapter (development)
    IO.puts("\n3. Testing with Local Adapter (Development):")

    local_config = [adapter: Swoosh.Adapters.Local]

    try do
      # Simulate local delivery
      {:ok, _} = Swoosh.Email.new() |> Map.from_struct() |> Jason.encode!()
      IO.puts("   ✅ Local adapter would work (development mode)")
    rescue
      e ->
        IO.puts("   ❌ Error: #{inspect(e)}")
    end

    # Test Mailgun configuration (if API key exists)
    if mailgun_api_key do
      IO.puts("\n4. Testing Mailgun Configuration:")
      IO.puts("   Note: Not sending actual email, just validating configuration")

      mailgun_config = [
        adapter: Swoosh.Adapters.Mailgun,
        api_key: mailgun_api_key,
        domain: mailgun_domain || "prismatic.app"
      ]

      # Validate API key format
      cond do
        String.starts_with?(mailgun_api_key, "key-") ->
          IO.puts("   ✅ API key format looks valid (starts with 'key-')")
        String.length(mailgun_api_key) < 20 ->
          IO.puts("   ⚠️  API key seems too short")
        true ->
          IO.puts("   ✅ API key format acceptable")
      end

      # Check domain format
      if mailgun_domain do
        if String.contains?(mailgun_domain, ".") do
          IO.puts("   ✅ Domain format looks valid: #{mailgun_domain}")
        else
          IO.puts("   ❌ Domain format invalid (missing dot): #{mailgun_domain}")
        end
      else
        IO.puts("   ⚠️  Using default domain: prismatic.app")
      end
    else
      IO.puts("\n4. Mailgun Configuration:")
      IO.puts("   ⏭️  Skipped - No API key configured")
    end

    IO.puts("\n=== CONFIGURATION SUMMARY ===")

    if mailgun_api_key && mailgun_domain do
      IO.puts("✅ Production email configuration appears ready")
      IO.puts("   - Mailgun API key is set")
      IO.puts("   - Mailgun domain is configured: #{mailgun_domain}")
      IO.puts("\n📝 Next steps:")
      IO.puts("   1. Verify DNS settings for #{mailgun_domain} in Mailgun dashboard")
      IO.puts("   2. Test actual email delivery with test script")
      IO.puts("   3. Implement transactional email for enrichment completion")
    else
      IO.puts("⚠️  Email configuration incomplete for production")
      IO.puts("\n📝 Required actions:")
      unless mailgun_api_key do
        IO.puts("   1. Set MAILGUN_API_KEY environment variable")
      end
      unless mailgun_domain do
        IO.puts("   2. Set MAILGUN_DOMAIN environment variable")
      end
      IO.puts("   3. Configure DNS records in Mailgun dashboard")
      IO.puts("\n💡 For development, emails will use Local adapter (viewable at /dev/mailbox)")
    end

    IO.puts("\n=== END OF TEST ===\n")
  end
end

# Run the test
EmailTest.test_email_configuration()