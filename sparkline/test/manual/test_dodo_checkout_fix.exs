# Manual test to verify Dodo checkout URL fix
# Run from iex with: c "test/manual/test_dodo_checkout_fix.exs"

defmodule TestDodoCheckoutFix do
  @moduledoc """
  Manual test to verify the Dodo checkout hostname fix.

  OLD BUG: test-checkout.dodopayments.com (incorrect)
  FIXED:   test.checkout.dodopayments.com (correct)
  """

  alias Sparkline.Billing.Providers.DodoClient

  def test_checkout_url do
    IO.puts("\n" <> String.duplicate("=", 70))
    IO.puts("🔍 TESTING DODO CHECKOUT URL FIX")
    IO.puts(String.duplicate("=", 70))

    # Create mock data
    workspace = %{
      id: "ws_test_#{:rand.uniform(1000)}",
      name: "Test Workspace",
      metadata: %{
        "contact_email" => "test@example.com"
      }
    }

    package_details = %{
      product_id: "prod_starter_500",
      # $9.99
      price: 999,
      currency: "USD",
      credits: 500
    }

    success_url = "https://app.sparkline.ai/billing/success"
    cancel_url = "https://app.sparkline.ai/billing/cancel"

    IO.puts("\n📦 Test Configuration:")
    IO.puts("  • Workspace: #{workspace.name} (#{workspace.id})")
    IO.puts("  • Product: #{package_details.product_id}")
    IO.puts("  • Amount: $#{package_details.price / 100} for #{package_details.credits} credits")

    # Ensure test environment
    Application.put_env(:sparkline, :dodo, environment: :test)

    IO.puts("\n🚀 Creating checkout session...")

    case DodoClient.create_checkout_session(
           workspace,
           package_details,
           success_url,
           cancel_url
         ) do
      {:ok, response} ->
        IO.puts("\n✅ SUCCESS! Checkout session created")
        IO.puts("\n📋 Full Response JSON:")
        IO.puts(String.duplicate("-", 70))

        # Pretty print JSON
        response
        |> Jason.encode!(pretty: true)
        |> IO.puts()

        IO.puts(String.duplicate("-", 70))

        # Extract and verify the checkout URL
        checkout_url = response["checkout_url"] || response["url"]

        IO.puts("\n🎯 CHECKOUT URL VERIFICATION:")
        IO.puts("   URL: #{checkout_url}")

        cond do
          String.contains?(checkout_url, "test.checkout.dodopayments.com") ->
            IO.puts("\n   ✅ VERIFIED: Hostname is CORRECT!")
            IO.puts("      • Uses correct format: test.checkout.dodopayments.com")
            IO.puts("      • Bug fixed: No longer using test-checkout.dodopayments.com")
            IO.puts("\n   🎉 FIX CONFIRMED: The hostname bug has been resolved!")

          String.contains?(checkout_url, "test-checkout.dodopayments.com") ->
            IO.puts("\n   ❌ ERROR: OLD BUG STILL PRESENT!")
            IO.puts("      • Still using: test-checkout.dodopayments.com")
            IO.puts("      • Should be: test.checkout.dodopayments.com")

          true ->
            IO.puts("\n   ⚠️  WARNING: Unexpected URL format")
            IO.puts("      • Expected domain: test.checkout.dodopayments.com")
        end

        # Show the exact URL components
        uri = URI.parse(checkout_url)
        IO.puts("\n📊 URL Components:")
        IO.puts("   • Scheme: #{uri.scheme}")
        IO.puts("   • Host: #{uri.host}")
        IO.puts("   • Path: #{uri.path}")
        IO.puts("   • Query: #{uri.query || "(none)"}")

      {:error, reason} ->
        IO.puts("\n❌ ERROR: Failed to create checkout session")
        IO.inspect(reason, label: "Error details")
    end

    IO.puts("\n" <> String.duplicate("=", 70))
    IO.puts("✨ Test complete!")
    IO.puts(String.duplicate("=", 70) <> "\n")
  end

  def verify_environment_urls do
    IO.puts("\n" <> String.duplicate("=", 70))
    IO.puts("🔧 VERIFYING ALL ENVIRONMENT URLs")
    IO.puts(String.duplicate("=", 70))

    environments = [:test, :sandbox, :production]

    for env <- environments do
      checkout_url = DodoClient.get_checkout_base_url(env)

      IO.puts("\n#{String.upcase(to_string(env))} Environment:")
      IO.puts("  Checkout URL: #{checkout_url}")

      # Verify format
      case env do
        :test ->
          if checkout_url == "https://test.checkout.dodopayments.com" do
            IO.puts("  ✅ Correct format (test.checkout not test-checkout)")
          else
            IO.puts("  ❌ Incorrect! Should be: https://test.checkout.dodopayments.com")
          end

        :sandbox ->
          if checkout_url == "https://sandbox.checkout.dodopayments.com" do
            IO.puts("  ✅ Correct format")
          else
            IO.puts("  ❌ Incorrect! Should be: https://sandbox.checkout.dodopayments.com")
          end

        :production ->
          if checkout_url == "https://checkout.dodopayments.com" do
            IO.puts("  ✅ Correct format")
          else
            IO.puts("  ❌ Incorrect! Should be: https://checkout.dodopayments.com")
          end
      end
    end

    IO.puts("\n" <> String.duplicate("=", 70) <> "\n")
  end
end

# If running directly in iex, uncomment these:
# TestDodoCheckoutFix.verify_environment_urls()
# TestDodoCheckoutFix.test_checkout_url()
