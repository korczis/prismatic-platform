#!/usr/bin/env elixir

IO.puts("=== Mailgun Whitelist Configuration Audit ===\n")

# Check environment variables
IO.puts("1. Environment Variables:")
IO.puts("   MIX_ENV: #{System.get_env("MIX_ENV", "not set")}")
IO.puts("   ENVIRONMENT: #{System.get_env("ENVIRONMENT", "not set")}")
IO.puts("   STAGING_EMAIL_ENABLED: #{System.get_env("STAGING_EMAIL_ENABLED", "not set")}")

IO.puts(
  "   STAGING_EMAIL_ALLOWLIST_DOMAINS: #{System.get_env("STAGING_EMAIL_ALLOWLIST_DOMAINS", "not set")}"
)

IO.puts("   STAGING_EMAIL_ALLOWLIST: #{System.get_env("STAGING_EMAIL_ALLOWLIST", "not set")}")

IO.puts("\n2. Whitelist Analysis:")
domains = System.get_env("STAGING_EMAIL_ALLOWLIST_DOMAINS", "")

if domains != "" do
  IO.puts("   Allowed domains: #{domains}")
  domain_list = String.split(domains, ",") |> Enum.map(&String.trim/1)

  Enum.each(domain_list, fn domain ->
    IO.puts("     - #{domain}")
  end)
else
  IO.puts("   No domain whitelist configured")
end

emails = System.get_env("STAGING_EMAIL_ALLOWLIST", "")

if emails != "" do
  IO.puts("   Allowed specific emails: #{emails}")
else
  IO.puts("   No specific email whitelist configured")
end

IO.puts("\n3. Current Configuration:")
staging_enabled = System.get_env("STAGING_EMAIL_ENABLED", "false") == "true"

if staging_enabled do
  IO.puts("   ⚠️  STAGING MODE ACTIVE - Whitelist restrictions applied")
  IO.puts("   Only emails to whitelisted domains/addresses will be delivered")
else
  IO.puts("   ✅ PRODUCTION MODE - No whitelist restrictions")
  IO.puts("   All emails will be delivered normally")
end

IO.puts("\n4. Mailgun Configuration:")
IO.puts("   Domain: #{System.get_env("MAILGUN_DOMAIN", "not set")}")
IO.puts("   Base URL: #{System.get_env("MAILGUN_BASE_URL", "https://api.eu.mailgun.net/v3")}")
api_key = System.get_env("MAILGUN_API_KEY", "")

if api_key != "" do
  IO.puts("   API Key: Configured (#{String.length(api_key)} chars)")
else
  IO.puts("   API Key: NOT CONFIGURED")
end
