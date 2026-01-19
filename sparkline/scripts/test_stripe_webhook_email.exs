#!/usr/bin/env elixir

# Test script to simulate Stripe webhook with purchase confirmation
# Run with: mix run scripts/test_stripe_webhook_email.exs

require Logger
alias Sparkline.Repo
alias Sparkline.Auth
alias Sparkline.Workspace
alias Sparkline.Billing.PaymentIntent

Logger.info("""
========================================
SIMULATING STRIPE WEBHOOK EMAIL TEST
========================================
""")

# Start the application if not already started
{:ok, _} = Application.ensure_all_started(:sparkline)

# Test configuration
test_email = System.get_env("TEST_EMAIL") || "test@futuretics.com"

Logger.info("Creating test data...")

# Create or find a test user
user = case Repo.get_by(Auth.User, email: test_email) do
  nil ->
    Logger.info("Creating test user: #{test_email}")
    {:ok, user} = Auth.register_user(%{
      email: test_email,
      password: "TestPassword123!",
      password_confirmation: "TestPassword123!"
    })
    user

  existing ->
    Logger.info("Using existing user: #{test_email}")
    existing
end

# Create or find a test workspace
workspace = case Repo.get_by(Workspace.Workspace, user_id: user.id) do
  nil ->
    Logger.info("Creating test workspace")
    {:ok, workspace} = Workspace.create_workspace(user, %{
      name: "Test Workspace #{:rand.uniform(1000)}",
      credits: 1000
    })
    workspace

  existing ->
    Logger.info("Using existing workspace: #{existing.name}")
    existing
end

# Create a test payment intent
payment_id = "pi_test_#{:crypto.strong_rand_bytes(8) |> Base.encode16()}"
package_id = Enum.random(["basic", "pro", "enterprise"])
credits_to_add = case package_id do
  "basic" -> 1000
  "pro" -> 5000
  "enterprise" -> 20000
end

Logger.info("""
Test Setup Complete:
  User: #{user.email}
  Workspace: #{workspace.name}
  Package: #{package_id}
  Credits to add: #{credits_to_add}
  Payment ID: #{payment_id}
""")

# Create payment intent record
{:ok, intent} = PaymentIntent.create(%{
  workspace_id: workspace.id,
  stripe_payment_intent_id: payment_id,
  amount: credits_to_add * 10,  # Assuming 10 cents per credit
  currency: "usd",
  status: "requires_payment_method",
  metadata: %{
    "workspace_id" => to_string(workspace.id),
    "package_id" => package_id,
    "credits" => to_string(credits_to_add)
  }
})

Logger.info("Created payment intent: #{intent.id}")

# Now simulate the email sending that would happen in the webhook
Logger.info("\n========================================")
Logger.info("SENDING PURCHASE CONFIRMATION EMAIL")
Logger.info("========================================\n")

# Get the user's email
user_email = case Workspace.get_workspace_primary_email(workspace.id) do
  {:ok, email} -> email
  _ -> user.email
end

# Calculate new balance
current_balance = workspace.credits || 0
new_balance = current_balance + credits_to_add

# Send the purchase confirmation
result = Sparkline.Email.PurchaseConfirmation.send_purchase_confirmation_quick(
  user_email,
  workspace.name,
  package_id,
  credits_to_add,
  new_balance,
  payment_id
)

Logger.info("Email send result: #{inspect(result)}")

# Check environment and delivery status
if System.get_env("ENVIRONMENT") == "staging" do
  is_allowed = Sparkline.Email.StagingWrapper.email_allowed?(user_email)
  Logger.info("Email allowed in staging?: #{is_allowed}")

  if is_allowed do
    Logger.info("""

    ✅ Email should be delivered!

    Check Mailgun dashboard at:
    https://app.eu.mailgun.com/mg/viral.expert

    Look for email to: #{user_email}
    Subject: Payment Confirmed - #{credits_to_add} Credits Added to #{workspace.name}
    """)
  else
    Logger.warning("""

    ⚠️  Email blocked by staging allowlist!

    To allow this email, set:
    STAGING_EMAIL_ALLOWLIST_DOMAINS=#{String.split(user_email, "@") |> List.last()}

    Or add to individual allowlist:
    STAGING_EMAIL_ALLOWLIST=#{user_email}
    """)
  end
else
  Logger.info("""

  ℹ️  Not in staging environment

  In production, email would be sent via Swoosh/Mailgun
  Current environment: #{System.get_env("MIX_ENV")}
  """)
end

Logger.info("""

========================================
TEST COMPLETE
========================================

Summary:
  - User: #{user_email}
  - Workspace: #{workspace.name}
  - Package: #{package_id}
  - Credits Added: #{credits_to_add}
  - New Balance: #{new_balance}
  - Payment ID: #{payment_id}
  - Email Result: #{inspect(result)}

This simulates what happens when Stripe webhook
processes a successful payment.
""")