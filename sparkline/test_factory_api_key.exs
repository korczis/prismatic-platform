#!/usr/bin/env elixir

# Test factory API key generation
Mix.install([{:ex_machina, "~> 2.7"}])

Code.require_file("test/support/factory.ex", __DIR__)

api_key = Sparkline.Factory.build(:api_key, workspace_id: Ecto.UUID.generate())

IO.puts("API Key: #{api_key.key}")
IO.puts("Hash: #{api_key.key_hash}")

test_hash = :crypto.hash(:sha256, api_key.key) |> Base.encode16(case: :lower)
IO.puts("Test Hash: #{test_hash}")
IO.puts("Match: #{api_key.key_hash == test_hash}")
