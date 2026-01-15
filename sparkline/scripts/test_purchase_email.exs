#!/usr/bin/env elixir

# Test script for purchase confirmation emails
# Run with: mix run scripts/test_purchase_email.exs

alias Sparkline.Email.PurchaseConfirmation
alias Sparkline.Workspace.Workspace
alias Sparkline.Repo

require Logger

# Test configuration
test_email = System.get_env("TEST_EMAIL") || "test@futuretics.com"
test_workspace_id = System.get_env("TEST_WORKSPACE_ID")

IO.puts("\n🧪 Testing Purchase Confirmation Email System")
IO.puts("=" |> String.duplicate(50))

# Test 1: Direct email send with quick method
IO.puts("\n📧 Test 1: Direct email send")
IO.puts("-" |> String.duplicate(30))

case PurchaseConfirmation.send_purchase_confirmation_quick(
       test_email,
       "Test User",
       "starter",
       6,
       Decimal.new(15),
       "test_payment_123"
     ) do
  {:ok, result} ->
    IO.puts("✅ Email sent successfully!")
    IO.inspect(result, label: "Result")

  {:error, reason} ->
    IO.puts("❌ Failed to send email")
    IO.inspect(reason, label: "Error")
end

# Test 2: Send with workspace lookup (if workspace ID provided)
if test_workspace_id do
  IO.puts("\n📧 Test 2: Email with workspace lookup")
  IO.puts("-" |> String.duplicate(30))

  case PurchaseConfirmation.send_purchase_confirmation(
         test_workspace_id,
         "pro",
         25,
         Decimal.new(30),
         "test_payment_456"
       ) do
    {:ok, result} ->
      IO.puts("✅ Email sent successfully!")
      IO.inspect(result, label: "Result")

    {:error, reason} ->
      IO.puts("❌ Failed to send email")
      IO.inspect(reason, label: "Error")
  end
else
  IO.puts("\n⚠️  Skipping Test 2: No TEST_WORKSPACE_ID provided")
end

# Test 3: Test staging controls
IO.puts("\n🔒 Test 3: Staging controls check")
IO.puts("-" |> String.duplicate(30))

alias Sparkline.Email.StagingWrapper

if StagingWrapper.staging_environment?() do
  IO.puts("📍 Running in STAGING environment")
  IO.puts("   Email enabled: #{StagingWrapper.staging_enabled?()}")

  allowed_domains = StagingWrapper.allowed_domains()
  allowed_emails = StagingWrapper.allowed_emails()

  if length(allowed_domains) > 0 do
    IO.puts("   Allowed domains: #{Enum.join(allowed_domains, ", ")}")
  end

  if length(allowed_emails) > 0 do
    IO.puts("   Allowed emails: #{Enum.join(allowed_emails, ", ")}")
  end

  IO.puts("   Test email allowed?: #{StagingWrapper.email_allowed?(test_email)}")
else
  env = System.get_env("MIX_ENV") || "dev"
  IO.puts("📍 Running in #{String.upcase(env)} environment")
  IO.puts("   Staging controls: NOT ACTIVE")
end

# Test 4: Check Mailgun configuration
IO.puts("\n🔧 Test 4: Mailgun configuration")
IO.puts("-" |> String.duplicate(30))

mailgun_key = System.get_env("MAILGUN_API_KEY")
mailgun_domain = System.get_env("MAILGUN_DOMAIN") || "viral.expert"

if mailgun_key && mailgun_key != "" do
  IO.puts("✅ MAILGUN_API_KEY is configured")
else
  IO.puts("⚠️  MAILGUN_API_KEY is not set")
end

IO.puts("   Domain: #{mailgun_domain}")

IO.puts("\n✨ Testing complete!")
IO.puts("=" |> String.duplicate(50))