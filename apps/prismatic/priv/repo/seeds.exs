# Script for populating the database. You can run it as:
#
#     mix run priv/repo/seeds.exs
#
# Inside the script, you can read and write to any of your
# repositories directly:
#
#     Prismatic.Repo.insert!(%Prismatic.SomeSchema{})
#
# We recommend using the bang functions (`insert!`, `update!`
# and so on) as they will fail if something goes wrong.

alias Prismatic.Accounts
alias Prismatic.Repo

# Create admin user if it doesn't exist
admin_email = "investigator@prismatic.com"

case Accounts.get_user_by_email(admin_email) do
  nil ->
    {:ok, admin_user} =
      Accounts.register_user(%{
        email: admin_email,
        password: "Investigator123!",
        name: "Investigator",
        role: "admin",
        terms_accepted: true
      })

    # Confirm the admin user immediately
    admin_user
    |> Prismatic.Accounts.User.confirm_changeset()
    |> Repo.update!()

    IO.puts("✅ Created admin user: #{admin_email}")

  user ->
    IO.puts("ℹ️  Admin user already exists: #{user.email}")
end

# Create test user
test_email = "user@prismatic.com"

case Accounts.get_user_by_email(test_email) do
  nil ->
    {:ok, test_user} =
      Accounts.register_user(%{
        email: test_email,
        password: "User123!",
        name: "Test User",
        role: "user",
        terms_accepted: true
      })

    # Confirm the test user immediately
    test_user
    |> Prismatic.Accounts.User.confirm_changeset()
    |> Repo.update!()

    IO.puts("✅ Created test user: #{test_email}")

  user ->
    IO.puts("ℹ️  Test user already exists: #{user.email}")
end

IO.puts("🌱 Database seeding completed!")
