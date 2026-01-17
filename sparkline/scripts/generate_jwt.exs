# Generate fresh JWT and test both endpoints
alias Sparkline.Auth
alias Sparkline.Auth.Guardian
alias Sparkline.Workspace

# Create test user
email = "jwt_test_#{:rand.uniform(100000)}@example.com"
{:ok, user} = Auth.register_user(%{
  email: email,
  password: "Test123!",
  password_confirmation: "Test123!"
})

# Create workspace
{:ok, workspace} = Workspace.create_workspace(user, %{
  name: "Test JWT Workspace",
  slug: "test-jwt-#{:rand.uniform(100000)}"
})

# Generate JWT
{:ok, jwt_token, _} = Guardian.encode_and_sign(user)

IO.puts("JWT_TOKEN=#{jwt_token}")
IO.puts("WORKSPACE_ID=#{workspace.id}")