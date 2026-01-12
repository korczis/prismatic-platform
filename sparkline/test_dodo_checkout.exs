#!/usr/bin/env elixir

# Test script to verify Dodo checkout URL fix
# Run with: elixir test_dodo_checkout.exs

Mix.install([
  {:jason, "~> 1.4"}
])

# Load the application modules
Code.require_file("lib/sparkline/billing/providers/dodo_client.ex")

defmodule TestDodoCheckout do
  def run do
    IO.puts("\n🔍 Testing Dodo Checkout URL Fix\n")
    IO.puts("=" |> String.duplicate(60))

    # Create a mock workspace
    workspace = %{
      id: "ws_test123",
      name: "Test Workspace",
      metadata: %{
        "contact_email" => "test@example.com",
        "email" => "test@example.com"
      }
    }

    # Create package details
    package_details = %{
      product_id: "prod_starter_500",
      # $9.99
      price: 999,
      currency: "USD",
      credits: 500
    }

    # URLs for redirect
    success_url = "https://app.sparkline.ai/billing/success"
    cancel_url = "https://app.sparkline.ai/billing/cancel"

    # Set test environment (this will trigger simulated response)
    Application.put_env(:sparkline, :dodo, environment: :test, api_key: nil)

    IO.puts("\n📦 Test Input:")
    IO.puts("  Workspace ID: #{workspace.id}")
    IO.puts("  Product ID: #{package_details.product_id}")
    IO.puts("  Price: $#{package_details.price / 100}")
    IO.puts("  Credits: #{package_details.credits}")

    # Create checkout session
    case Sparkline.Billing.Providers.DodoClient.create_checkout_session(
           workspace,
           package_details,
           success_url,
           cancel_url
         ) do
      {:ok, response} ->
        IO.puts("\n✅ SUCCESS! Checkout session created\n")
        IO.puts("📋 Response JSON:")
        IO.puts("=" |> String.duplicate(60))

        # Pretty print the JSON response
        response
        |> Jason.encode!(pretty: true)
        |> IO.puts()

        IO.puts(("\n" <> "=") |> String.duplicate(60))

        # Highlight the fixed URL
        checkout_url = response["checkout_url"]
        IO.puts("\n🎯 CHECKOUT URL (FIXED):")
        IO.puts("   #{checkout_url}")

        # Verify the hostname is correct
        if String.contains?(checkout_url, "test.checkout.dodopayments.com") do
          IO.puts("\n✅ VERIFIED: Hostname is CORRECT!")
          IO.puts("   ✓ Uses: test.checkout.dodopayments.com")
          IO.puts("   ✗ NOT:  test-checkout.dodopayments.com (old bug)")
        else
          IO.puts("\n❌ ERROR: Hostname might be incorrect!")
          IO.puts("   Expected: test.checkout.dodopayments.com")
        end

      {:error, reason} ->
        IO.puts("\n❌ ERROR: Failed to create checkout session")
        IO.inspect(reason, label: "Reason")
    end

    IO.puts(("\n" <> "=") |> String.duplicate(60))
    IO.puts("\n✨ Test complete!\n")
  end
end

# Run the test
TestDodoCheckout.run()
