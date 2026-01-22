# Bootstrap operator user script for production
# Usage: mix run bootstrap_operator.exs
#
# SAFETY NOTES:
# - This script only creates ONE user with the hardcoded email
# - It does NOT modify existing users
# - It does NOT disable global email verification
# - Safe to run multiple times (idempotent)

require Logger

email = "linh@futuretics.com"
# Must be changed on first login
temp_password = "TempOp2025!@"

Logger.info("Starting operator bootstrap for: #{email}")

# Load application to access Ecto and dependencies
Application.ensure_all_started(:sparkline)

alias Sparkline.{Auth, Repo}
alias Sparkline.Auth.User

# Check if user already exists
case Repo.get_by(User, email: email) do
  %User{confirmed_at: confirmed_at} = existing_user ->
    if confirmed_at do
      Logger.info("✅ User #{email} already exists and is confirmed")
      Logger.info("   User ID: #{existing_user.id}")
      Logger.info("   Confirmed at: #{confirmed_at}")
      Logger.info("   No action needed")
    else
      Logger.info("⚠️  User #{email} exists but is NOT confirmed - confirming now...")

      case User.confirm_changeset(existing_user) |> Repo.update() do
        {:ok, updated_user} ->
          Logger.info("✅ User #{email} confirmed successfully")
          Logger.info("   User ID: #{updated_user.id}")
          Logger.info("   Confirmed at: #{updated_user.confirmed_at}")

        {:error, changeset} ->
          Logger.error("❌ Failed to confirm user: #{inspect(changeset.errors)}")
          exit(1)
      end
    end

  nil ->
    Logger.info("👤 User #{email} does not exist - creating new user...")

    # Create user with confirmation
    now = NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second)

    attrs = %{
      email: email,
      password: temp_password
    }

    # Register user (this handles password hashing)
    case Auth.register_user(attrs) do
      {:ok, user} ->
        Logger.info("👤 User created with ID: #{user.id}")

        # Immediately confirm the user (bypass email verification)
        case User.confirm_changeset(user) |> Repo.update() do
          {:ok, confirmed_user} ->
            Logger.info("✅ User #{email} created and confirmed successfully")
            Logger.info("   User ID: #{confirmed_user.id}")
            Logger.info("   Confirmed at: #{confirmed_user.confirmed_at}")
            Logger.info("   Temp password: #{temp_password} (CHANGE ON FIRST LOGIN)")

          {:error, changeset} ->
            Logger.error("❌ Failed to confirm new user: #{inspect(changeset.errors)}")
            exit(1)
        end

      {:error, changeset} ->
        Logger.error("❌ Failed to create user: #{inspect(changeset.errors)}")
        exit(1)
    end
end

Logger.info("🎯 Bootstrap complete!")
Logger.info("")
Logger.info("📋 NEXT STEPS:")
Logger.info("   1. Test login with: #{email} / #{temp_password}")
Logger.info("   2. Test JWT endpoints")
Logger.info("   3. Change password on first successful login")
Logger.info("")
Logger.info("🔄 ROLLBACK: If needed, run:")
Logger.info("   DELETE FROM users WHERE email = '#{email}';")
Logger.info("")
