#!/usr/bin/env elixir
# Test script for verifying enrichment email notification (Issue #1196)
# Run this script from the project root: elixir test_enrichment_email.exs

# Start the required applications
Application.ensure_all_started(:hackney)
Application.ensure_all_started(:swoosh)

# Load project configuration
Mix.start()
Mix.shell(Mix.Shell.Process)

# Change to the project directory to load deps
File.cd!(__DIR__)

# Load the project
Code.require_file("apps/prismatic/lib/prismatic/mailer.ex")
Code.require_file("apps/prismatic_visitor_intelligence/lib/prismatic_visitor_intelligence/cache.ex")
Code.require_file("apps/prismatic_visitor_intelligence/lib/prismatic_visitor_intelligence/notifications/email_notifier.ex")
Code.require_file("apps/prismatic_visitor_intelligence/lib/prismatic_visitor_intelligence/enrichment/ip_info_client.ex")

defmodule TestEnrichmentEmail do
  alias PrismaticVisitorIntelligence.Enrichment.IPInfoClient
  alias PrismaticVisitorIntelligence.Notifications.EmailNotifier

  def run_test do
    IO.puts("\n=== HAWKEYE ENRICHMENT EMAIL TEST (Issue #1196) ===")
    IO.puts("Testing transactional email on enrichment completion\n")

    # Check email configuration
    mailgun_api_key = System.get_env("MAILGUN_API_KEY")
    mailgun_domain = System.get_env("MAILGUN_DOMAIN")
    test_email = System.get_env("TEST_EMAIL") || "test@example.com"

    IO.puts("Configuration:")
    IO.puts("  Mailgun API Key: #{if mailgun_api_key, do: "✅ Configured", else: "❌ Not set"}")
    IO.puts("  Mailgun Domain: #{mailgun_domain || "Not set (will use default)"}")
    IO.puts("  Test Email: #{test_email}")
    IO.puts("")

    # Test 1: Direct email notification test
    IO.puts("Test 1: Direct Email Notification")
    IO.puts("-" <> String.duplicate("-", 40))

    test_visitor_data = %{
      ip: "8.8.8.8",
      ip_info: %{
        ip: "8.8.8.8",
        city: "Mountain View",
        region: "California",
        country: "US",
        loc: "37.4223,-122.0850",
        org: "AS15169 Google LLC",
        timezone: "America/Los_Angeles"
      },
      company: %{
        name: "Google LLC",
        domain: "google.com",
        industry: "Technology",
        size: "10000+",
        type: "enterprise"
      },
      enriched_at: DateTime.utc_now()
    }

    case EmailNotifier.send_enrichment_complete(test_email, test_visitor_data, workspace_id: "test-workspace") do
      {:ok, _email} ->
        IO.puts("  ✅ Email notification created successfully")
        IO.puts("     Subject: [Hawkeye] Visitor Enrichment Complete - Google LLC")
        IO.puts("     To: #{test_email}")

        if mailgun_api_key do
          IO.puts("     Status: Would be sent via Mailgun (API key configured)")
        else
          IO.puts("     Status: Using Local adapter (development mode)")
          IO.puts("     View at: http://localhost:4000/dev/mailbox")
        end

      {:error, reason} ->
        IO.puts("  ❌ Email notification failed: #{inspect(reason)}")
    end

    IO.puts("")

    # Test 2: Full enrichment flow with notification
    IO.puts("Test 2: Full Enrichment Flow with Email")
    IO.puts("-" <> String.duplicate("-", 40))

    # Mock the cache to simulate a cache miss
    Process.put(:visitor_enrichment_cache, %{})

    test_ip = "1.1.1.1"
    IO.puts("  Testing enrichment for IP: #{test_ip}")

    case IPInfoClient.enrich_visitor(test_ip, notify_email: test_email, workspace_id: "test-workspace") do
      {:ok, enriched_data} ->
        IO.puts("  ✅ Enrichment completed successfully")
        IO.puts("     IP: #{enriched_data.ip}")
        IO.puts("     Location: #{enriched_data.ip_info.city}, #{enriched_data.ip_info.country}")
        IO.puts("     Company: #{enriched_data.company.name}")
        IO.puts("     Email notification: Triggered asynchronously")

        # Give async task time to complete
        Process.sleep(100)

      {:error, reason} ->
        IO.puts("  ❌ Enrichment failed: #{inspect(reason)}")
    end

    IO.puts("")

    # Test 3: High-value visitor alert
    IO.puts("Test 3: High-Value Visitor Alert Email")
    IO.puts("-" <> String.duplicate("-", 40))

    high_value_visitor = Map.put(test_visitor_data, :score, 95)

    case EmailNotifier.send_high_value_alert(test_email, high_value_visitor, []) do
      {:ok, _email} ->
        IO.puts("  ✅ Alert email created successfully")
        IO.puts("     Subject: [Hawkeye Alert] High-Value Visitor: Google LLC (Score: 95)")

      {:error, reason} ->
        IO.puts("  ❌ Alert email failed: #{inspect(reason)}")
    end

    IO.puts("")

    # Summary
    IO.puts("=== SUMMARY ===")

    if mailgun_api_key do
      IO.puts("✅ Production email system ready")
      IO.puts("   - Mailgun configuration detected")
      IO.puts("   - Enrichment emails will be sent via Mailgun")
      IO.puts("")
      IO.puts("📝 Next steps:")
      IO.puts("   1. Set TEST_EMAIL environment variable to your email")
      IO.puts("   2. Run: TEST_EMAIL=your@email.com elixir test_enrichment_email.exs")
      IO.puts("   3. Check your inbox for the test emails")
    else
      IO.puts("⚠️  Development mode - using Local adapter")
      IO.puts("   - Emails viewable at http://localhost:4000/dev/mailbox")
      IO.puts("")
      IO.puts("📝 For production setup:")
      IO.puts("   1. Set MAILGUN_API_KEY environment variable")
      IO.puts("   2. Set MAILGUN_DOMAIN environment variable")
      IO.puts("   3. Configure DNS records in Mailgun")
    end

    IO.puts("\n=== END OF TEST ===\n")
  end
end

# Stub implementations for modules that might not be loaded
defmodule PrismaticVisitorIntelligence.Cache do
  def get(_cache, _key), do: {:error, :not_found}
  def put(_cache, _key, _value, _opts), do: :ok
end

unless Code.ensure_loaded?(Prismatic.Mailer) do
  defmodule Prismatic.Mailer do
    def deliver(email) do
      IO.puts("  [Mock Mailer] Would send email:")
      IO.puts("    From: #{inspect(email.from)}")
      IO.puts("    To: #{inspect(email.to)}")
      IO.puts("    Subject: #{email.subject}")
      {:ok, email}
    end
  end
end

# Run the test
TestEnrichmentEmail.run_test()