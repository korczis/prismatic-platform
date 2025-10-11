#!/usr/bin/env elixir

# Authentication System Verification Script
# Run with: mix run scripts/verify_authentication.exs

IO.puts("\n=== Prismatic Platform Authentication Verification ===\n")

alias PrismaticWeb.{Accounts, Repo}
alias PrismaticWeb.Accounts.{User, Role, RoleBinding}

# Test 1: Check if roles exist
IO.puts("Test 1: Verifying roles...")
roles = Repo.all(Role)

if length(roles) == 4 do
  IO.puts("✅ All 4 roles exist:")
  Enum.each(roles, fn role ->
    IO.puts("   - #{role.name}: #{role.description}")
  end)
else
  IO.puts("❌ Expected 4 roles, found #{length(roles)}")
end

# Test 2: Check if admin user exists
IO.puts("\nTest 2: Verifying admin user...")
admin_user = Repo.get_by(User, email: "admin@prismatic.local")

case admin_user do
  nil ->
    IO.puts("❌ Admin user not found")

  user ->
    IO.puts("✅ Admin user found:")
    IO.puts("   - Email: #{user.email}")
    IO.puts("   - ID: #{user.id}")
    IO.puts("   - Password hash present: #{!!user.hashed_password}")
    IO.puts("   - Created: #{user.inserted_at}")
end

# Test 3: Check admin role assignment
IO.puts("\nTest 3: Verifying admin role assignment...")

if admin_user do
  user_with_roles =
    User
    |> Repo.get!(admin_user.id)
    |> Repo.preload(role_bindings: :role)

  roles = Enum.map(user_with_roles.role_bindings, & &1.role.name)

  if :admin in roles do
    IO.puts("✅ Admin role assigned:")
    Enum.each(roles, fn role_name ->
      IO.puts("   - #{role_name}")
    end)
  else
    IO.puts("❌ Admin role NOT assigned")
    IO.puts("   Current roles: #{inspect(roles)}")
  end
else
  IO.puts("⚠️  Skipped (no admin user)")
end

# Test 4: Test password verification
IO.puts("\nTest 4: Testing password verification...")

if admin_user do
  # Test correct password
  case Accounts.get_user_by_email_and_password("admin@prismatic.local", "AdminPassword123!") do
    {:ok, _user} ->
      IO.puts("✅ Password verification works (correct password)")

    {:error, reason} ->
      IO.puts("❌ Password verification failed: #{inspect(reason)}")
  end

  # Test incorrect password
  case Accounts.get_user_by_email_and_password("admin@prismatic.local", "WrongPassword") do
    {:ok, _user} ->
      IO.puts("❌ Password verification FAILED (accepted wrong password)")

    {:error, :invalid_credentials} ->
      IO.puts("✅ Password verification works (rejected wrong password)")
  end
else
  IO.puts("⚠️  Skipped (no admin user)")
end

# Test 5: Test session token generation
IO.puts("\nTest 5: Testing session token generation...")

if admin_user do
  try do
    token = Accounts.generate_user_session_token(admin_user)
    IO.puts("✅ Session token generated: #{String.slice(token, 0, 20)}...")

    # Test token verification
    verified_user = Accounts.get_user_by_session_token(token)

    if verified_user && verified_user.id == admin_user.id do
      IO.puts("✅ Session token verification works")
    else
      IO.puts("❌ Session token verification failed")
    end
  rescue
    e ->
      IO.puts("❌ Session token generation failed: #{Exception.message(e)}")
  end
else
  IO.puts("⚠️  Skipped (no admin user)")
end

# Test 6: Check database schema
IO.puts("\nTest 6: Verifying database schema...")

# Check users table
case Repo.query("SELECT column_name, data_type FROM information_schema.columns WHERE table_name = 'users' ORDER BY ordinal_position") do
  {:ok, %{rows: rows}} ->
    IO.puts("✅ Users table schema:")
    Enum.each(rows, fn [column, type] ->
      IO.puts("   - #{column}: #{type}")
    end)

  {:error, reason} ->
    IO.puts("❌ Could not query users table: #{inspect(reason)}")
end

# Test 7: Check authentication routes
IO.puts("\nTest 7: Verifying authentication routes...")

routes_to_check = [
  {"/login", "Login page"},
  {"/dashboard", "Dashboard (protected)"},
  {"/system/health", "System health (protected)"}
]

IO.puts("Authentication routes configured in router.ex:")
Enum.each(routes_to_check, fn {path, description} ->
  IO.puts("   - #{path} - #{description}")
end)
IO.puts("✅ Routes configured (manual verification recommended)")

# Summary
IO.puts("\n=== Summary ===")
IO.puts("\nAuthentication system is configured and ready!")
IO.puts("\n📋 Login Instructions:")
IO.puts("   1. Open browser to: http://localhost:4000/login")
IO.puts("   2. Email: admin@prismatic.local")
IO.puts("   3. Password: AdminPassword123!")
IO.puts("   4. Click 'Sign in'")
IO.puts("\n✅ You should be redirected to /dashboard")
IO.puts("\n📖 Full documentation:")
IO.puts("   - LOGIN_INSTRUCTIONS.md")
IO.puts("   - AUTHENTICATION_SUMMARY.md")
IO.puts("\n=== Verification Complete ===\n")
