#!/usr/bin/env elixir

# Quick test script for billing endpoints
# Run with: mix run test_billing_endpoints.exs

alias Sparkline.{Auth, Workspace, Billing, Repo}

# Setup test data
{:ok, user} =
  Auth.register_user(%{
    "email" => "billing_test_#{System.unique_integer()}@example.com",
    "password" => "Test123!@#",
    "name" => "Test User"
  })

{:ok, workspace} =
  Workspace.create_workspace(user, %{
    name: "Test Workspace"
  })

{:ok, api_key} =
  Workspace.create_api_key(workspace, %{
    name: "Test Key",
    scopes: ["read", "write", "billing"]
  })

IO.puts("Created test data:")
IO.puts("  User: #{user.email}")
IO.puts("  Workspace: #{workspace.id}")
IO.puts("  API Key: #{api_key.key}")

# Test endpoints
base_url = "http://localhost:4000/api/v1"
headers = [{"x-api-key", api_key.key}, {"content-type", "application/json"}]

endpoints = [
  {:get, "/billing/subscription", nil},
  {:get, "/billing/usage", nil},
  {:get, "/billing/usage?start_date=2025-01-01&end_date=2025-01-31", nil},
  {:get, "/billing/quota/analysis", nil},
  {:get, "/billing/plans", nil},
  {:post, "/billing/checkout", Jason.encode!(%{plan_id: "professional"})},
  {:post, "/billing/portal", Jason.encode!(%{return_url: "https://example.com"})}
]

IO.puts("\nTesting endpoints:")

for {method, path, body} <- endpoints do
  url = base_url <> path

  response =
    case method do
      :get ->
        HTTPoison.get!(url, headers)

      :post ->
        HTTPoison.post!(url, body || "{}", headers)
    end

  status_emoji = if response.status_code < 400, do: "✅", else: "❌"

  IO.puts(
    "  #{status_emoji} #{method |> to_string() |> String.upcase()} #{path} => #{response.status_code}"
  )

  if response.status_code >= 400 do
    IO.puts("     Error: #{response.body}")
  end
end

IO.puts("\nDone!")
