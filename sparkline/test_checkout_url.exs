#!/usr/bin/env elixir

# Test script to verify Dodo checkout URL generation
# Run with: elixir test_checkout_url.exs

IO.puts("\n=== Testing Dodo Checkout URL Generation ===\n")

# First, let's check what environment is configured
config = Application.get_env(:sparkline, :dodo, [])
IO.puts("Current config: #{inspect(config)}")
IO.puts("DODO_ENVIRONMENT env var: #{inspect(System.get_env("DODO_ENVIRONMENT"))}")

# Manually test the logic from runtime.exs
dodo_environment =
  case System.get_env("DODO_ENVIRONMENT") do
    "production" ->
      :production

    "sandbox" ->
      :sandbox

    "test" ->
      :test

    nil ->
      # This is what's happening in production without DODO_ENVIRONMENT set
      if Mix.env() == :prod, do: :production, else: :test

    _ ->
      :test
  end

IO.puts("Computed environment: #{inspect(dodo_environment)}")

# Test checkout URL generation
checkout_base =
  case dodo_environment do
    :production -> "https://checkout.dodopayments.com"
    :sandbox -> "https://sandbox.checkout.dodopayments.com"
    :test -> "https://test.checkout.dodopayments.com"
    _ -> "https://test.checkout.dodopayments.com"
  end

IO.puts("Checkout base URL: #{checkout_base}")

# Generate sample checkout URL
session_id = "sess_test123"
product_id = "pdt_0NVgfw3xekACXtEBDfnWf"
checkout_url = "#{checkout_base}/buy/#{product_id}?session=#{session_id}"

IO.puts("\nSample checkout URL: #{checkout_url}")

# Now test with DODO_ENVIRONMENT=test
System.put_env("DODO_ENVIRONMENT", "test")
IO.puts("\n--- After setting DODO_ENVIRONMENT=test ---")

dodo_environment_test =
  case System.get_env("DODO_ENVIRONMENT") do
    "production" -> :production
    "sandbox" -> :sandbox
    "test" -> :test
    nil -> if Mix.env() == :prod, do: :production, else: :test
    _ -> :test
  end

IO.puts("Computed environment: #{inspect(dodo_environment_test)}")

checkout_base_test =
  case dodo_environment_test do
    :production -> "https://checkout.dodopayments.com"
    :sandbox -> "https://sandbox.checkout.dodopayments.com"
    :test -> "https://test.checkout.dodopayments.com"
    _ -> "https://test.checkout.dodopayments.com"
  end

checkout_url_test = "#{checkout_base_test}/buy/#{product_id}?session=#{session_id}"
IO.puts("Sample checkout URL: #{checkout_url_test}")

IO.puts("\n=== Test Complete ===")
