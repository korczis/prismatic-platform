#!/usr/bin/env elixir

# Test script for purchase confirmation email implementation
# Run with: mix run scripts/test_purchase_email_implementation.exs

require Logger

Logger.info("""
========================================
TESTING PURCHASE CONFIRMATION EMAIL
========================================
""")

# Test parameters
test_email = System.get_env("TEST_EMAIL") || "test@futuretics.com"
workspace_name = "Test Workspace"
package_id = "pro"
credits_added = 5000
new_balance = 7500
payment_id = "pi_test_#{:crypto.strong_rand_bytes(8) |> Base.encode16()}"

Logger.info("""
Test Parameters:
  Email: #{test_email}
  Workspace: #{workspace_name}
  Package: #{package_id}
  Credits: #{credits_added}
  Balance: #{new_balance}
  Payment ID: #{payment_id}
""")

# Test the main entry point
Logger.info("Testing PurchaseConfirmation.send_purchase_confirmation_quick/6...")

result = Sparkline.Email.PurchaseConfirmation.send_purchase_confirmation_quick(
  test_email,
  workspace_name,
  package_id,
  credits_added,
  new_balance,
  payment_id
)

Logger.info("Result: #{inspect(result)}")

# Test direct StagingWrapper if in staging
if System.get_env("MIX_ENV") == "staging" || System.get_env("ENVIRONMENT") == "staging" do
  Logger.info("\nTesting direct StagingWrapper.deliver_purchase_confirmation/6...")

  wrapper_result = Sparkline.Email.StagingWrapper.deliver_purchase_confirmation(
    test_email,
    workspace_name,
    package_id,
    credits_added,
    new_balance,
    payment_id
  )

  Logger.info("StagingWrapper Result: #{inspect(wrapper_result)}")

  # Check email allowlist status
  Logger.info("\nEmail Allowlist Status:")
  Logger.info("  Allowed domains: #{inspect(Sparkline.Email.StagingWrapper.allowed_domains())}")
  Logger.info("  Allowed emails: #{inspect(Sparkline.Email.StagingWrapper.allowed_emails())}")
  Logger.info("  Test email allowed?: #{Sparkline.Email.StagingWrapper.email_allowed?(test_email)}")
else
  Logger.info("\nNot in staging environment, would use Sparkline.Mailer in production")
end

Logger.info("""

========================================
TEST COMPLETE
========================================

Next steps:
1. Check Mailgun logs at: https://app.eu.mailgun.com/mg/viral.expert
2. Verify email delivery to: #{test_email}
3. Test with actual Stripe webhook in staging
""")