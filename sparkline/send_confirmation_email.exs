#!/usr/bin/env elixir

# Script to send confirmation email to user
# Usage: mix run send_confirmation_email.exs

IO.puts("🔄 Sending confirmation email to linh.nguyen@futuretics.com...")

# Get user
user = Sparkline.Auth.get_user_by_email("linh.nguyen@futuretics.com")

if user do
  IO.puts("✅ User found: #{user.email}")

  # Send confirmation email
  result =
    Sparkline.Auth.deliver_user_confirmation_instructions(
      user,
      fn token -> "https://sparkline.fly.dev/api/v1/auth/confirm?token=#{token}" end
    )

  case result do
    {:ok, _} ->
      IO.puts("✅ Confirmation email sent successfully!")
      IO.puts("📧 Check email: #{user.email}")

    {:error, reason} ->
      IO.puts("❌ Failed to send email: #{inspect(reason)}")
  end
else
  IO.puts("❌ User not found!")
end
