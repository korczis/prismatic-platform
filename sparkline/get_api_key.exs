#!/usr/bin/env elixir

# Script to extract API key from staging
api_keys = Sparkline.Accounts.list_api_keys()

case api_keys do
  [] ->
    IO.puts("No API keys found. Creating one...")
    {:ok, user} = Sparkline.Accounts.get_user_by_email("admin@viral.expert")

    if user do
      {:ok, api_key} =
        Sparkline.Accounts.create_api_key(user, %{
          name: "Test API Key",
          permissions: ["analyze", "read", "write"]
        })

      IO.puts("Created API key: #{api_key.key}")
    else
      IO.puts("No admin user found")
    end

  keys ->
    key = List.first(keys)
    IO.puts("Found API key: #{key.key}")
end
