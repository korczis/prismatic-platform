defmodule Mix.Tasks.Hawkeye.SeedSmokeUser do
  @moduledoc """
  Creates or resets a test user for smoke testing.

  This task is idempotent and will delete any existing smoke test user
  before creating a fresh one.

  Credentials:
  - Email: smoke@hawkeye.test
  - Password: SmokeTest123!

  The user is created with confirmed email status.

  ## Usage

      mix hawkeye.seed_smoke_user

  ## Environment

  This task is intended for development and test environments only.
  Do not run in production.
  """

  use Mix.Task

  alias PrismaticHawkeye.Repo
  alias PrismaticHawkeye.Accounts.User

  @shortdoc "Creates a test user for smoke testing (idempotent)"

  @smoke_email "smoke@hawkeye.test"
  @smoke_password "SmokeTest123!"

  @impl Mix.Task
  @spec run(list()) :: term()
  @doc """
  Executes run.

    iex> Mix.Tasks.Hawkeye.SeedSmokeUser.run(arg_1)
    result

    iex> Mix.Tasks.Hawkeye.SeedSmokeUser.run(arg_2)
    result

    iex> Mix.Tasks.Hawkeye.SeedSmokeUser.run(arg_3)
    result
  """
  def run(_args) do
    # Start the application
    Mix.Task.run("app.start")

    IO.puts("🚬 Seeding smoke test user...")

    # Delete existing smoke user if present
    case Repo.get_by(User, email: @smoke_email) do
      nil ->
        IO.puts("  → No existing smoke user found")

      existing_user ->
        case Repo.delete(existing_user) do
          {:ok, _} ->
            IO.puts("  → Deleted existing smoke user")
          {:error, reason} ->
            IO.puts("  ⚠ Failed to delete existing user: #{inspect(reason)}")
            exit(:normal)
        end
    end

    # Create fresh smoke test user
    attrs = %{
      email: @smoke_email,
      password: @smoke_password
    }

    changeset = User.registration_changeset(%User{}, attrs)

    case Repo.insert(changeset) do
      {:ok, user} ->
        # Confirm the user immediately
        user
        |> User.confirm_changeset()
        |> Repo.update!()

        IO.puts("  ✓ Created smoke test user")
        IO.puts("")
        IO.puts("Smoke Test Credentials:")
        IO.puts("  Email:    #{@smoke_email}")
        IO.puts("  Password: #{@smoke_password}")
        IO.puts("")
        IO.puts("✅ Smoke test user ready!")

      {:error, changeset} ->
        IO.puts("  ✗ Failed to create smoke test user")
        IO.puts("  Errors: #{inspect(changeset.errors)}")
        exit(:normal)
    end
  end
end