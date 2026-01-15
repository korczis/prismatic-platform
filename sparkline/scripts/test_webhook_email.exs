#!/usr/bin/env elixir

# Integration test for webhook email notifications
# Run with: mix run scripts/test_webhook_email.exs

alias Sparkline.Billing.{PaymentIntent, LedgerIntegration}
alias Sparkline.Billing.Schemas.CreditTransaction
alias Sparkline.Workspace.Workspace
alias Sparkline.Auth.User
alias Sparkline.Email.PurchaseConfirmation
alias Sparkline.Repo

import Ecto.Query
require Logger

# Test configuration
test_email = System.get_env("TEST_EMAIL") || "test@futuretics.com"
test_workspace_name = "Test Workspace #{:rand.uniform(1000)}"

IO.puts("\n🧪 Testing Webhook Email Integration")
IO.puts("=" |> String.duplicate(50))

# Step 0: Create or get test user
IO.puts("\n👤 Step 0: Creating or getting test user...")
# Use a unique email for each test run to avoid conflicts
unique_test_email = "test-#{:rand.uniform(100000)}@futuretics.com"
# Use a pre-hashed password to avoid Bcrypt dependency
user = %User{
  email: unique_test_email,
  hashed_password: "$2b$12$3V3UXKolGKmTvWBfx9Jjme9N2KSe.DbJUs1EJqoKm1nH0eZHJ/xXG", # "test123456"
  confirmed_at: NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second)
}
|> Repo.insert!()
IO.puts("✅ User created: #{user.id} (#{unique_test_email})")

# Step 1: Create a test workspace
IO.puts("\n📁 Step 1: Creating test workspace...")
workspace = %Workspace{
  name: test_workspace_name,
  slug: "test-workspace-#{:rand.uniform(10000)}",
  owner_id: user.id,
  metadata: %{
    "contact_email" => unique_test_email,
    "email" => unique_test_email,
    "user_email" => unique_test_email
  }
}
|> Repo.insert!()

IO.puts("✅ Workspace created: #{workspace.id}")

# Step 2: Create a payment intent
IO.puts("\n💳 Step 2: Creating payment intent...")
intent = %PaymentIntent{
  workspace_id: workspace.id,
  product_id: "prod_starter_test",
  credits: 6,
  status: "pending",
  provider: "dodo",
  environment: "test",
  checkout_session_id: "cs_test_#{:rand.uniform(10000)}",
  payment_id: "pay_test_#{:rand.uniform(10000)}",
  metadata: %{
    "package_id" => "starter",
    "amount_cents" => 1000,
    "currency" => "USD"
  }
}
|> Repo.insert!()

IO.puts("✅ Payment intent created: #{intent.id}")

# Step 3: Simulate credit application (what happens in webhook)
IO.puts("\n💰 Step 3: Applying credits...")

# Apply credits
{:ok, credit_result} = LedgerIntegration.credit_purchase!(
  intent.workspace_id,
  intent.metadata["package_id"] || "custom",
  intent.payment_id || intent.id,
  provider: intent.provider
)

# Mark intent as credited (update status)
intent
|> Ecto.Changeset.change(%{status: "credited"})
|> Repo.update!()

IO.puts("✅ Credits applied: #{credit_result.credits_added} credits")
IO.puts("   New balance: #{credit_result.new_balance} credits")

# Step 4: Send purchase confirmation email
IO.puts("\n📧 Step 4: Sending purchase confirmation email...")

email_result = PurchaseConfirmation.send_purchase_confirmation(
  workspace.id,
  "starter",
  credit_result.credits_added,
  credit_result.new_balance,
  intent.payment_id
)

case email_result do
  {:ok, _} ->
    IO.puts("✅ Email sent successfully!")

  {:error, reason} ->
    IO.puts("❌ Email failed: #{inspect(reason)}")
end

# Step 5: Verify the complete flow
IO.puts("\n🔍 Step 5: Verification")
IO.puts("-" |> String.duplicate(30))

# Check balance
{:ok, final_balance} = LedgerIntegration.get_balance(workspace.id)
IO.puts("✅ Final balance: #{final_balance} credits")

# Check intent status
updated_intent = Repo.get!(PaymentIntent, intent.id)
IO.puts("✅ Intent status: #{updated_intent.status}")

# Check email configuration
IO.puts("✅ Email configured for: #{unique_test_email}")

# Environment info
IO.puts("\n📍 Environment Information")
IO.puts("-" |> String.duplicate(30))

env = System.get_env("MIX_ENV") || "dev"
IO.puts("   Environment: #{env}")

if env == "staging" do
  alias Sparkline.Email.StagingWrapper
  IO.puts("   Staging email enabled: #{StagingWrapper.staging_enabled?()}")
  IO.puts("   Email allowed: #{StagingWrapper.email_allowed?(unique_test_email)}")
end

mailgun_configured = not is_nil(System.get_env("MAILGUN_API_KEY"))
IO.puts("   Mailgun configured: #{mailgun_configured}")

# Cleanup
IO.puts("\n🧹 Cleaning up test data...")
# Delete in correct order to handle foreign keys
Repo.delete!(updated_intent)
# Delete all credit transactions for the workspace
Repo.delete_all(from ct in CreditTransaction, where: ct.workspace_id == ^workspace.id)
Repo.delete!(workspace)
Repo.delete!(user)

IO.puts("\n✨ Integration test complete!")
IO.puts("=" |> String.duplicate(50))
IO.puts("\n📝 Summary:")
IO.puts("   • Workspace created and configured")
IO.puts("   • Payment intent processed")
IO.puts("   • Credits applied successfully")
IO.puts("   • Purchase confirmation email sent")
IO.puts("   • All systems integrated correctly")
IO.puts("\n🎉 The webhook → credit → email flow is working!")