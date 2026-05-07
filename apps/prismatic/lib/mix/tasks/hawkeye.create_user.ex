defmodule Mix.Tasks.Hawkeye.CreateUser do
  @moduledoc """
  Creates and confirms a user for HAWKEYE authentication testing.

  ## Usage

      mix hawkeye.create_user <email> <password>

  ## Examples

      mix hawkeye.create_user kunda@kunda.aaa testpassword123

  This will create a user with the specified email and password,
  and automatically confirm their account for immediate login.
  """
  @shortdoc "Creates and confirms a HAWKEYE user"

  use Mix.Task

  # Suppress undefined module warnings - these modules are in prismatic_web umbrella app
  @compile {:no_warn_undefined, [PrismaticWeb.Accounts, PrismaticWeb.Accounts.User]}

  alias Prismatic.Repo
  alias PrismaticWeb.Accounts
  alias PrismaticWeb.Accounts.User

  require Logger

  @impl Mix.Task
  def run([email, password]) do
    Mix.Task.run("app.start")

    IO.puts("\n🏹 ARCHER SUPREME - HAWKEYE User Creation Mission")
    IO.puts("=" <> String.duplicate("=", 60))

    # Check if user already exists
    case Accounts.get_user_by_email(email) do
      nil ->
        IO.puts("📝 Creating new user: #{email}")
        create_and_confirm_user(email, password)

      existing_user ->
        IO.puts("⚠️  User already exists: #{email}")
        IO.puts("   ID: #{existing_user.id}")
        IO.puts("   Confirmed: #{not is_nil(existing_user.confirmed_at)}")

        if is_nil(existing_user.confirmed_at) do
          IO.puts("\n🔄 Confirming existing user...")
          confirm_existing_user(existing_user)
        else
          IO.puts("\n✅ User is already confirmed and ready to login")
        end

        # Optionally reset password
        IO.puts("\n🔐 Resetting password to: #{password}")
        reset_password(existing_user, password)
    end

    IO.puts("\n🎯 Mission Complete!")
    IO.puts("   User: #{email}")
    IO.puts("   Password: #{password}")
    IO.puts("   URL: http://localhost:4001/users/log_in")
    IO.puts("=" <> String.duplicate("=", 60))
  end

  def run(_) do
    IO.puts("""
    Usage: mix hawkeye.create_user <email> <password>

    Example:
      mix hawkeye.create_user kunda@kunda.aaa testpassword123
    """)
  end

  defp create_and_confirm_user(email, password) do
    attrs = %{
      "email" => email,
      "password" => password,
      "password_confirmation" => password
    }

    case Accounts.register_user(attrs) do
      {:ok, user} ->
        IO.puts("✅ User created successfully")

        # Immediately confirm the user
        confirmed_user =
          user
          |> User.confirm_changeset()
          |> Repo.update!()

        IO.puts("✅ User confirmed successfully")
        IO.puts("   Confirmed at: #{confirmed_user.confirmed_at}")

        {:ok, confirmed_user}

      {:error, changeset} ->
        IO.puts("❌ Failed to create user:")

        Enum.each(changeset.errors, fn {field, {msg, _}} ->
          IO.puts("   - #{field}: #{msg}")
        end)

        {:error, changeset}
    end
  end

  defp confirm_existing_user(user) do
    confirmed_user =
      user
      |> User.confirm_changeset()
      |> Repo.update!()

    IO.puts("✅ User confirmed successfully")
    IO.puts("   Confirmed at: #{confirmed_user.confirmed_at}")

    {:ok, confirmed_user}
  end

  defp reset_password(user, password) do
    attrs = %{
      "password" => password,
      "password_confirmation" => password
    }

    changeset = User.password_changeset(user, attrs)

    case Repo.update(changeset) do
      {:ok, updated_user} ->
        IO.puts("✅ Password reset successfully")
        {:ok, updated_user}

      {:error, changeset} ->
        IO.puts("❌ Failed to reset password:")

        Enum.each(changeset.errors, fn {field, {msg, _}} ->
          IO.puts("   - #{field}: #{msg}")
        end)

        {:error, changeset}
    end
  end
end
