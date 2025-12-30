#!/usr/bin/env elixir

# Test authentication for kunda@kunda.aaa

alias Prismatic.Accounts
alias PrismaticWeb.Accounts, as: WebAccounts

IO.puts("Testing authentication for kunda@kunda.aaa")
IO.puts("=" <> String.duplicate("=", 50))

# First, let's check if the user exists
case Prismatic.Repo.get_by(Prismatic.Accounts.User, email: "kunda@kunda.aaa") do
  nil ->
    IO.puts("❌ User kunda@kunda.aaa NOT FOUND in database!")

  user ->
    IO.puts("✅ User found:")
    IO.puts("   ID: #{user.id}")
    IO.puts("   Email: #{user.email}")
    IO.puts("   Confirmed: #{inspect(user.confirmed_at)}")
    IO.puts("   Has password hash: #{not is_nil(user.hashed_password)}")

    # Test different passwords
    passwords_to_test = ["test123", "Test123!", "password", "123456", "kunda"]

    IO.puts("\nTrying common passwords...")
    Enum.each(passwords_to_test, fn password ->
      result = Prismatic.Accounts.User.valid_password?(user, password)
      if result do
        IO.puts("✅ Password '#{password}' is CORRECT!")
      else
        IO.puts("❌ Password '#{password}' failed")
      end
    end)

    # Test with PrismaticWeb.Accounts (which handles normalization)
    IO.puts("\nTesting via PrismaticWeb.Accounts.get_user_by_email_and_password...")

    Enum.each(passwords_to_test, fn password ->
      case WebAccounts.get_user_by_email_and_password("kunda@kunda.aaa", password) do
        {:ok, _user} ->
          IO.puts("✅ SUCCESS with password: '#{password}'")
        {:error, reason} ->
          IO.puts("❌ Failed with '#{password}': #{inspect(reason)}")
      end
    end)

    # Check if there's account lockout
    IO.puts("\nChecking for account lockout...")
    if WebAccounts.account_locked?(user) do
      IO.puts("⚠️  Account is LOCKED!")
    else
      IO.puts("✅ Account is NOT locked")
    end
end

IO.puts("\n" <> String.duplicate("=", 50))
IO.puts("Test complete.")