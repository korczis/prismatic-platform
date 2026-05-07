# credo:disable-for-this-file Credo.Check.Warning.IoPutsInProduction
# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# Why: Staging seed mix task — synthetic seed data + stdout progress.
defmodule Mix.Tasks.SeedStaging do
  @moduledoc """
  Seeds the staging database with a test user, workspace, and credits.

  Usage:
    mix seed_staging
  """
  use Mix.Task

  import Ecto.Query
  alias Sparkline.Repo

  @email "linh+3@futuretics.com"
  @password "Sparkline2025!"

  @shortdoc "Seeds staging database with test data"

  @impl Mix.Task
  def run(_args) do
    Mix.Task.run("app.start")

    IO.puts("\n=== Seeding Staging Database ===\n")

    # Check if user exists
    existing_user =
      Repo.one(
        from u in "users",
          where: u.email == ^@email,
          select: %{id: type(u.id, Ecto.UUID), confirmed_at: u.confirmed_at}
      )

    user_id =
      if existing_user do
        IO.puts("✓ User #{@email} already exists (ID: #{existing_user.id})")

        # Confirm if not already confirmed
        if is_nil(existing_user.confirmed_at) do
          Repo.update_all(
            from(u in "users", where: u.id == type(^existing_user.id, :binary_id)),
            set: [confirmed_at: DateTime.utc_now()]
          )

          IO.puts("✓ User confirmed")
        else
          IO.puts("✓ User already confirmed")
        end

        existing_user.id
      else
        # Create user
        {:ok, user} =
          Sparkline.Auth.register_user(%{
            email: @email,
            password: @password,
            password_confirmation: @password
          })

        # Confirm user
        Repo.update_all(
          from(u in "users", where: u.id == type(^user.id, :binary_id)),
          set: [confirmed_at: DateTime.utc_now()]
        )

        IO.puts("✓ Created and confirmed user: #{@email}")
        user.id
      end

    # Check if workspace exists
    existing_workspace =
      Repo.one(
        from w in "workspaces",
          where: w.owner_id == type(^user_id, :binary_id),
          select: %{id: type(w.id, Ecto.UUID), name: w.name}
      )

    workspace =
      if existing_workspace do
        IO.puts(
          "✓ Workspace already exists: #{existing_workspace.name} (#{existing_workspace.id})"
        )

        existing_workspace
      else
        # Create workspace with slug
        workspace_id = Ecto.UUID.generate()
        slug = "staging-#{String.slice(Ecto.UUID.generate(), 0..7)}"

        {1, [result]} =
          Repo.insert_all(
            "workspaces",
            [
              %{
                id: workspace_id,
                name: "Staging Workspace",
                slug: slug,
                owner_id: user_id,
                subscription_status: "trial",
                subscription_plan: "free",
                settings: %{},
                metadata: %{},
                features: [],
                max_users: 5,
                max_analyses_per_month: 100,
                max_api_calls_per_month: 10_000,
                inserted_at: DateTime.utc_now() |> DateTime.truncate(:second),
                updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
              }
            ],
            returning: [:id, :name]
          )

        IO.puts("✓ Created workspace: #{result.name} (#{result.id})")
        %{id: result.id, name: result.name}
      end

    # Add 1000 credits using CreditLedgerRepository
    {:ok, balance} =
      Sparkline.Billing.CreditLedgerRepository.add_credit(
        workspace.id,
        Decimal.new(1000),
        "Staging seed credits",
        %{reference_type: "adjustment"}
      )

    IO.puts("✓ Added 1000 credits")
    IO.puts("✓ Current balance: #{Decimal.to_integer(balance)} credits")
    IO.puts("")
    IO.puts("=== Seeding Complete ===\n")
    IO.puts("LOGIN CREDENTIALS:")
    IO.puts("  Email: #{@email}")
    IO.puts("  Password: #{@password}")
    IO.puts("  Workspace ID: #{workspace.id}")
    IO.puts("  Balance: #{Decimal.to_integer(balance)} credits")
    IO.puts("\nYou can now login at: https://sparkline-staging.fly.dev")
    IO.puts("")
  end
end
