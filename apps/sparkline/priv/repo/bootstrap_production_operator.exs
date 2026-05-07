# Production Bootstrap Script - Single Operator Account
# Purpose: Bootstrap ONE verified operator account in production for payment testing
# Usage: fly ssh console -C "/app/bin/sparkline eval 'Code.eval_file(\"priv/repo/bootstrap_production_operator.exs\")'"
#
# SECURITY: This is a ONE-TIME bootstrap for production launch only
# Delete this file after successful operator creation

alias Sparkline.Auth
alias Sparkline.Auth.ApiKey
alias Sparkline.Auth.User
alias Sparkline.Repo
alias Sparkline.Workspace.Workspace
import Ecto.Query

# Production operator credentials
operator_email = System.get_env("OPERATOR_EMAIL") || "operator@sparkline.ai"
operator_password = System.get_env("OPERATOR_PASSWORD") || raise "OPERATOR_PASSWORD env var required!"

IO.puts("🚨 PRODUCTION BOOTSTRAP - SINGLE OPERATOR ACCOUNT")
IO.puts("=" |> String.duplicate(60))
IO.puts("Email: #{operator_email}")
IO.puts("")

# Check if operator already exists
case Repo.one(from u in User, where: u.email == ^operator_email) do
  nil ->
    IO.puts("Creating operator account...")

    # Create the operator with confirmed_at set (bypassing email verification)
    operator =
      %User{}
      |> User.registration_changeset(%{
        email: operator_email,
        password: operator_password
      })
      |> Ecto.Changeset.put_change(
        :confirmed_at,
        NaiveDateTime.truncate(NaiveDateTime.utc_now(), :second)
      )
      |> Repo.insert!()

    IO.puts("✅ Operator created and VERIFIED (bypassed email)")
    IO.puts("   ID: #{operator.id}")
    IO.puts("   Email: #{operator.email}")
    IO.puts("   Confirmed: #{operator.confirmed_at}")

    # Create a default workspace for the operator
    workspace_slug = "operator-workspace"
    workspace =
      case Repo.one(from w in Workspace, where: w.slug == ^workspace_slug) do
        nil ->
          IO.puts("\nCreating operator workspace...")
          ws =
            %Workspace{}
            |> Workspace.changeset(%{
              name: "Operator Workspace",
              slug: workspace_slug,
              owner_id: operator.id,
              subscription_plan: "premium",
              subscription_status: "active"
            })
            |> Repo.insert!()

          IO.puts("✅ Workspace created: #{ws.name} (#{ws.id})")
          ws

        existing ->
          IO.puts("ℹ️  Workspace already exists: #{existing.name}")
          existing
      end

    # Create an API key for testing
    case Auth.create_api_key(workspace.id, %{
      name: "Operator Test Key",
      description: "Production operator testing key",
      rate_limit_per_minute: 1000,
      rate_limit_per_hour: 10_000
    }) do
      {:ok, api_key, raw_key} ->
        IO.puts("\n✅ API Key created:")
        IO.puts("   Raw Key: #{raw_key}")
        IO.puts("   Prefix: #{api_key.key_prefix}")

        # Save to file for retrieval
        File.write!("/tmp/operator_api_key.txt", raw_key)
        IO.puts("\n   Saved to: /tmp/operator_api_key.txt")

      {:error, changeset} ->
        IO.puts("\n⚠️  Failed to create API key:")
        IO.inspect(changeset.errors)
    end

    IO.puts("\n" <> "=" |> String.duplicate(60))
    IO.puts("🎉 OPERATOR BOOTSTRAP COMPLETE!")
    IO.puts("\nLogin credentials:")
    IO.puts("  Email: #{operator_email}")
    IO.puts("  Password: [PROVIDED VIA ENV]")
    IO.puts("\n⚠️  IMPORTANT: Delete this script after use!")

  existing ->
    IO.puts("⚠️  Operator already exists!")
    IO.puts("   ID: #{existing.id}")
    IO.puts("   Email: #{existing.email}")
    IO.puts("   Confirmed: #{existing.confirmed_at || "NOT CONFIRMED"}")

    if existing.confirmed_at == nil do
      IO.puts("\n🔧 Fixing: Setting confirmed_at...")

      existing
      |> User.confirm_changeset()
      |> Repo.update!()

      IO.puts("✅ Account now CONFIRMED!")
    else
      IO.puts("✅ Account already CONFIRMED")
    end

    IO.puts("\n✅ Operator ready for login!")
end

IO.puts("\n🔐 TEST LOGIN COMMAND:")
IO.puts("curl -X POST https://sparkline.fly.dev/api/v1/auth/login \\")
IO.puts("  -H 'Content-Type: application/json' \\")
IO.puts("  -d '{\"email\": \"#{operator_email}\", \"password\": \"[YOUR_PASSWORD]\"}'")
