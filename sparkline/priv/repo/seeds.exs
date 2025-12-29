# Script for populating the database. You can run it as:
#
#     mix run priv/repo/seeds.exs
#
# Inside the script, you can read and write to any of your
# repositories directly:
#
#     Sparkline.Repo.insert!(%Sparkline.SomeSchema{})
#
# We recommend using the bang functions (`insert!`, `update!`
# and so on) as they will fail if something goes wrong.

alias Sparkline.{Repo, Auth}

# Create a test workspace (normally would be created via user signup)
test_workspace_id = Ecto.UUID.generate()

IO.puts("Creating test workspace: #{test_workspace_id}")

# Create a test API key
case Auth.create_api_key(test_workspace_id, %{
  name: "Test API Key",
  description: "Default test key for development",
  rate_limit_per_minute: 100,
  rate_limit_per_hour: 1000
}) do
  {:ok, _api_key, raw_key} ->
    IO.puts("\nTest API Key created successfully!")
    IO.puts("API Key: #{raw_key}")
    IO.puts("\nAdd this to your environment or test script:")
    IO.puts("export SPARKLINE_API_KEY=\"#{raw_key}\"")

    # Also write to a file for convenience
    File.write!(".test_api_key", raw_key)
    IO.puts("\nAPI key also saved to .test_api_key file")

  {:error, changeset} ->
    IO.puts("Failed to create API key:")
    IO.inspect(changeset)
end

IO.puts("\nSeeding complete!")
