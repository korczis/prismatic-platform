# Reset password for kunda@kunda.aaa

alias Prismatic.Repo
alias Prismatic.Accounts.User

# Get the user
user = Repo.get_by(User, email: "kunda@kunda.aaa")

if user do
  # Create a changeset with new password
  changeset = User.password_changeset(user, %{
    password: "test123",
    password_confirmation: "test123"
  })

  case Repo.update(changeset) do
    {:ok, updated_user} ->
      IO.puts("✅ Password updated successfully for kunda@kunda.aaa")
      IO.puts("   New password: test123")

    {:error, changeset} ->
      IO.puts("❌ Failed to update password:")
      IO.inspect(changeset.errors)
  end
else
  IO.puts("❌ User kunda@kunda.aaa not found!")
end