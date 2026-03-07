#!/usr/bin/env elixir

# Test script to create and verify HAWKEYE user login

Mix.install([
  {:phoenix, "~> 1.7"},
  {:ecto_sql, "~> 3.10"},
  {:bcrypt_elixir, "~> 3.0"}
])

alias PrismaticWeb.Accounts
alias PrismaticWeb.Accounts.User
alias Prismatic.Repo

IO.puts("\n🏹 ARCHER SUPREME - HAWKEYE Authentication Test\n")

# Test user credentials
email = "kunda@kunda.aaa"
password = "testpassword123"

IO.puts("Testing with credentials:")
IO.puts("  Email: #{email}")
IO.puts("  Password: #{password}")
IO.puts("")

# First, check if user exists in database
IO.puts("1. Checking if user exists...")
user = Repo.get_by(User, email: email)

if user do
  IO.puts("✅ User found in database")
  IO.puts("   ID: #{user.id}")
  IO.puts("   Confirmed: #{not is_nil(user.confirmed_at)}")
  IO.puts("   Has password: #{not is_nil(user.hashed_password)}")
else
  IO.puts("❌ User not found - creating...")

  # Create user
  attrs = %{
    "email" => email,
    "password" => password,
    "password_confirmation" => password
  }

  case Accounts.register_user(attrs) do
    {:ok, new_user} ->
      IO.puts("✅ User created successfully")

      # Confirm user
      confirmed_user =
        new_user
        |> User.confirm_changeset()
        |> Repo.update!()

      IO.puts("✅ User confirmed")
      user = confirmed_user

    {:error, changeset} ->
      IO.puts("❌ Failed to create user:")
      Enum.each(changeset.errors, fn {field, {msg, _}} ->
        IO.puts("   - #{field}: #{msg}")
      end)
      System.halt(1)
  end
end

IO.puts("\n2. Testing authentication...")

# Test authentication
case Accounts.authenticate_user(email, password) do
  {:ok, authenticated_user} ->
    IO.puts("✅ Authentication SUCCESSFUL!")
    IO.puts("   User ID: #{authenticated_user.id}")
    IO.puts("   Email: #{authenticated_user.email}")
    IO.puts("\n🎯 User should now be able to log in at: http://localhost:4001/users/log_in")

  {:error, :invalid_credentials} ->
    IO.puts("❌ Authentication FAILED: Invalid credentials")
    IO.puts("\n   Debugging info:")
    IO.puts("   - User exists: #{not is_nil(user)}")
    IO.puts("   - User confirmed: #{not is_nil(user.confirmed_at)}")
    IO.puts("   - Has password hash: #{not is_nil(user.hashed_password)}")

    # Try to verify password directly
    if user && user.hashed_password do
      valid = Bcrypt.verify_pass(password, user.hashed_password)
      IO.puts("   - Direct password verification: #{if valid, do: "✅ VALID", else: "❌ INVALID"}")

      if not valid do
        IO.puts("\n   Attempting to reset password...")
        changeset = User.password_changeset(user, %{
          "password" => password,
          "password_confirmation" => password
        })

        case Repo.update(changeset) do
          {:ok, _} ->
            IO.puts("   ✅ Password reset successfully")
            IO.puts("   Testing authentication again...")

            case Accounts.authenticate_user(email, password) do
              {:ok, _} ->
                IO.puts("   ✅ Authentication now works!")
                IO.puts("\n🎯 User should now be able to log in at: http://localhost:4001/users/log_in")
              {:error, _} ->
                IO.puts("   ❌ Still failing after password reset")
            end

          {:error, _} ->
            IO.puts("   ❌ Failed to reset password")
        end
      end
    end

  {:error, :account_locked} ->
    IO.puts("❌ Authentication FAILED: Account is locked")
    IO.puts("   Too many failed login attempts")

  {:error, reason} ->
    IO.puts("❌ Authentication FAILED: #{inspect(reason)}")
end

IO.puts("\n" <> String.duplicate("=", 60))