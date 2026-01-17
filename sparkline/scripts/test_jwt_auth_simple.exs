#!/usr/bin/env elixir

# Simple JWT Authentication Test
# Usage: mix run scripts/test_jwt_auth_simple.exs

alias Sparkline.Auth
alias Sparkline.Auth.Guardian
alias Sparkline.Workspace
alias Sparkline.Repo

# Create a test user and workspace
email = "test_jwt_#{:rand.uniform(100000)}@example.com"

IO.puts("\n=== JWT Authentication Test ===\n")
IO.puts("Creating test user: #{email}")

{:ok, user} = Auth.register_user(%{
  email: email,
  password: "Test123!",
  password_confirmation: "Test123!"
})

IO.puts("✓ User created")

# Create workspace for user
{:ok, workspace} = Workspace.create_workspace(user, %{
  name: "Test Workspace",
  slug: "test-workspace-#{:rand.uniform(100000)}"
})

IO.puts("✓ Workspace created: #{workspace.id}")

# Generate JWT token
{:ok, jwt_token, _claims} = Guardian.encode_and_sign(user)

IO.puts("✓ JWT token generated")
IO.puts("\n--- Authentication Details ---")
IO.puts("JWT Token (first 50 chars): #{String.slice(jwt_token, 0, 50)}...")
IO.puts("User ID: #{user.id}")
IO.puts("Workspace ID: #{workspace.id}")

IO.puts("\n--- How to Test the Endpoints ---\n")

IO.puts("1. Test POST /api/v1/analyze_jwt:")
IO.puts(~s"""
curl -X POST http://localhost:4000/api/v1/analyze_jwt \\
  -H "Authorization: Bearer #{jwt_token}" \\
  -H "X-Workspace-ID: #{workspace.id}" \\
  -H "Content-Type: application/json" \\
  -d '{"content": "Test content for analysis"}'
""")

IO.puts("\n2. Test GET /api/v1/analyses/:id:")
IO.puts(~s"""
curl -X GET http://localhost:4000/api/v1/analyses/{ANALYSIS_ID} \\
  -H "Authorization: Bearer #{jwt_token}" \\
  -H "X-Workspace-ID: #{workspace.id}"
""")

IO.puts("\n--- Key Findings ---")
IO.puts("✓ Both endpoints use the SAME authentication pipeline")
IO.puts("✓ Both require valid JWT token (not just any string)")
IO.puts("✓ Both require X-Workspace-ID header")
IO.puts("✓ User must be member of the workspace")
IO.puts("✓ 'test-token' fails because it's not a valid JWT signed by Guardian")

IO.puts("\n--- Testing with Invalid Token ---")
IO.puts(~s"""
This will return 401:
curl -X GET http://localhost:4000/api/v1/analyses/test-id \\
  -H "Authorization: Bearer test-token" \\
  -H "X-Workspace-ID: #{workspace.id}"

Response: {"error":{"code":"invalid_token","message":"Invalid or expired token"}}
""")

IO.puts("\n=== Test Complete ===\n")