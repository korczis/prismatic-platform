#!/usr/bin/env elixir

Mix.install([
  {:httpoison, "~> 2.0"},
  {:jason, "~> 1.4"}
])

defmodule StripeWebhookTester do
  def test_welcome_credits do
    IO.puts("🔍 Testing Welcome Credits via Stripe Webhook Simulation...")
    IO.puts("====================================================")
    
    # Generate unique email
    timestamp = System.system_time(:second)
    test_email = "webhook_test_#{timestamp}@futuretics.com"
    
    IO.puts("📧 Test email: #{test_email}")
    
    # First, register the user
    IO.puts("\n1️⃣ Registering user...")
    register_url = "https://api.viral.expert/api/v1/auth/register"
    register_payload = %{
      user: %{
        email: test_email,
        password: "Test123!Pass",
        full_name: "Webhook Test User"
      }
    }
    
    case HTTPoison.post(register_url, Jason.encode!(register_payload), [{"Content-Type", "application/json"}]) do
      {:ok, %{status_code: 201, body: body}} ->
        IO.puts("✅ User registered successfully")
        {:ok, data} = Jason.decode(body)
        user_id = get_in(data, ["data", "user", "id"])
        IO.puts("User ID: #{user_id}")
        
        # Simulate a Stripe webhook for checkout.session.completed
        IO.puts("\n2️⃣ Simulating Stripe webhook for welcome credits...")
        simulate_stripe_webhook(test_email, user_id)
        
      {:ok, %{status_code: code, body: body}} ->
        IO.puts("❌ Registration failed: #{code}")
        IO.puts(body)
    end
  end
  
  defp simulate_stripe_webhook(email, user_id) do
    # This simulates a Stripe checkout.session.completed webhook
    webhook_url = "https://api.viral.expert/webhooks/stripe"
    
    # Create a mock Stripe event
    stripe_event = %{
      id: "evt_test_#{System.system_time(:second)}",
      object: "event",
      api_version: "2023-10-16",
      created: System.system_time(:second),
      data: %{
        object: %{
          id: "cs_test_#{System.system_time(:second)}",
          object: "checkout.session",
          amount_total: 0,  # Welcome credits are free
          currency: "usd",
          customer_email: email,
          metadata: %{
            user_id: user_id,
            type: "welcome_credits"
          },
          mode: "payment",
          payment_status: "paid",
          status: "complete"
        }
      },
      type: "checkout.session.completed"
    }
    
    # Stripe signature (mock for testing - staging might not validate)
    headers = [
      {"Content-Type", "application/json"},
      {"Stripe-Signature", "t=#{System.system_time(:second)},v1=test_signature"}
    ]
    
    IO.puts("📤 Sending webhook to: #{webhook_url}")
    
    case HTTPoison.post(webhook_url, Jason.encode!(stripe_event), headers) do
      {:ok, %{status_code: 200, body: body}} ->
        IO.puts("✅ Webhook accepted (200 OK)")
        IO.puts("Response: #{body}")
        
      {:ok, %{status_code: 202, body: body}} ->
        IO.puts("✅ Webhook accepted (202 Accepted)")
        IO.puts("Response: #{body}")
        
      {:ok, %{status_code: code, body: body}} ->
        IO.puts("⚠️  Webhook returned status #{code}")
        IO.puts("Response: #{body}")
        
      {:error, reason} ->
        IO.puts("❌ Webhook request failed: #{inspect(reason)}")
    end
  end
end

StripeWebhookTester.test_welcome_credits()
