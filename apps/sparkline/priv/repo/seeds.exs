# Script for populating the database. You can run it as:
#
#     mix run priv/repo/seeds.exs
#
# This script is IDEMPOTENT - safe to run multiple times.
# Order: User -> Workspace (with owner_id) -> API Key

alias Sparkline.Auth
alias Sparkline.Auth.ApiKey
alias Sparkline.Auth.User
alias Sparkline.Repo
alias Sparkline.Workspace.Workspace
import Ecto.Query

# Stable constants for deterministic seeding
test_user_email = "seed@sparkline.test"
# Development-only seed fixture; override via env, never hardcode a production secret.
test_user_password = System.get_env("SPARKLINE_SEED_PASSWORD") || "SeedPassword123!"
test_workspace_slug = "test-workspace"
test_workspace_name = "Test Workspace"
test_api_key_name = "Test API Key"

IO.puts("🌱 Sparkline Seeds - Idempotent Database Seeding")
IO.puts("=" |> String.duplicate(50))

# Step 1: Ensure test user exists (find or create)
user =
  case Repo.one(from u in User, where: u.email == ^test_user_email) do
    nil ->
      IO.puts("Creating seed user: #{test_user_email}")

      %User{}
      |> User.registration_changeset(%{
        email: test_user_email,
        password: test_user_password
      })
      |> Ecto.Changeset.put_change(
        :confirmed_at,
        NaiveDateTime.truncate(NaiveDateTime.utc_now(), :second)
      )
      |> Repo.insert!()

    existing ->
      IO.puts("User already exists: #{existing.email} (id: #{existing.id})")
      existing
  end

IO.puts("✓ User ID: #{user.id}")

# Step 2: Ensure workspace exists (find or create with owner_id)
workspace =
  case Repo.one(from w in Workspace, where: w.slug == ^test_workspace_slug) do
    nil ->
      IO.puts("Creating workspace: #{test_workspace_name} (slug: #{test_workspace_slug})")

      %Workspace{}
      |> Workspace.changeset(%{
        name: test_workspace_name,
        slug: test_workspace_slug,
        owner_id: user.id,
        subscription_plan: "basic",
        subscription_status: "trial"
      })
      |> Repo.insert!()

    existing ->
      IO.puts("Workspace already exists: #{existing.name} (id: #{existing.id})")
      existing
  end

IO.puts("✓ Workspace ID: #{workspace.id}")

# Step 3: Ensure API key exists for this workspace (find or create)
api_key_result =
  case Repo.one(
         from k in ApiKey,
           where: k.workspace_id == ^workspace.id and k.name == ^test_api_key_name
       ) do
    nil ->
      IO.puts("Creating API key: #{test_api_key_name}")

      case Auth.create_api_key(workspace.id, %{
             name: test_api_key_name,
             description: "Default test key for development",
             rate_limit_per_minute: 100,
             rate_limit_per_hour: 1000
           }) do
        {:ok, api_key, raw_key} ->
          {:created, api_key, raw_key}

        {:error, changeset} ->
          {:error, changeset}
      end

    existing ->
      IO.puts("API key already exists: #{existing.name} (prefix: #{existing.key_prefix})")
      {:exists, existing, nil}
  end

# Step 4: Report results
case api_key_result do
  {:created, api_key, raw_key} ->
    IO.puts("")
    IO.puts("✓ Test API Key created successfully!")
    IO.puts("  Key: #{raw_key}")
    IO.puts("  Prefix: #{api_key.key_prefix}")
    IO.puts("")
    IO.puts("Add this to your environment or test script:")
    IO.puts("  export SPARKLINE_API_KEY=\"#{raw_key}\"")

    # Also write to a file for convenience
    File.write!(".test_api_key", raw_key)
    IO.puts("")
    IO.puts("API key also saved to .test_api_key file")

  {:exists, api_key, _nil} ->
    IO.puts("")
    IO.puts("✓ API key already exists (prefix: #{api_key.key_prefix})")
    IO.puts("  Note: Raw key only available at creation time.")
    IO.puts("  To regenerate, delete the key and re-run seeds.")

  {:error, changeset} ->
    IO.puts("")
    IO.puts("⚠ Failed to create API key (non-fatal):")
    IO.inspect(changeset.errors, label: "Errors")
end

IO.puts("")
IO.puts("=" |> String.duplicate(50))
IO.puts("✓ Seeding complete!")
IO.puts("  User Email: #{user.email}")
IO.puts("  User ID: #{user.id}")
IO.puts("  Workspace ID: #{workspace.id}")
IO.puts("  Workspace Slug: #{workspace.slug}")
