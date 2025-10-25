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
alias Prismatic.Accounts.User
alias Prismatic.Repo

# Create admin user
admin_attrs = %{
  email: "admin@prismatic.local",
  password: "AdminPassword123!",
  password_confirmation: "AdminPassword123!",
  name: "Admin User"
}

case Accounts.get_user_by_email(admin_attrs.email) do
  nil ->
    case Accounts.register_user(admin_attrs) do
      {:ok, user} ->
        IO.puts("✅ Admin user created successfully:")
        IO.puts("   Email: #{user.email}")
        IO.puts("   ID: #{user.id}")
        IO.puts("")
        IO.puts("🔐 Login credentials:")
        IO.puts("   Email: admin@prismatic.local")
        IO.puts("   Password: AdminPassword123!")

      {:error, changeset} ->
        IO.puts("❌ Failed to create admin user:")
        IO.inspect(changeset.errors, pretty: true)
    end

  user ->
    IO.puts("ℹ️  Admin user already exists:")
    IO.puts("   Email: #{user.email}")
    IO.puts("   ID: #{user.id}")
    IO.puts("")
    IO.puts("🔐 Use these credentials to log in:")
    IO.puts("   Email: admin@prismatic.local")
    IO.puts("   Password: AdminPassword123!")
end

# Create investigator user for Cheetah app
investigator_attrs = %{
  email: "investigator@prismatic.com",
  password: "investigator@prismatic.com",
  password_confirmation: "investigator@prismatic.com",
  name: "Investigator"
}

case Accounts.get_user_by_email(investigator_attrs.email) do
  nil ->
    case Accounts.register_user(investigator_attrs) do
      {:ok, user} ->
        IO.puts("")
        IO.puts("✅ Investigator user created successfully:")
        IO.puts("   Email: #{user.email}")
        IO.puts("   ID: #{user.id}")
        IO.puts("")
        IO.puts("🔐 Login credentials (for Cheetah app):")
        IO.puts("   Email: investigator@prismatic.com")
        IO.puts("   Password: investigator@prismatic.com")

      {:error, changeset} ->
        IO.puts("")
        IO.puts("❌ Failed to create investigator user:")
        IO.inspect(changeset.errors, pretty: true)
    end

  user ->
    IO.puts("")
    IO.puts("ℹ️  Investigator user already exists:")
    IO.puts("   Email: #{user.email}")
    IO.puts("   ID: #{user.id}")
    IO.puts("")
    IO.puts("🔐 Use these credentials to log in (for Cheetah app):")
    IO.puts("   Email: investigator@prismatic.com")
    IO.puts("   Password: investigator@prismatic.com")
end
